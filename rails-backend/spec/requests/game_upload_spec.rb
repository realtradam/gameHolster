require "rails_helper"
require_relative "../support/game_uploads"

RSpec.describe "Game upload", type: :request do
  let!(:user) { create_user }

  describe "authentication" do
    it "refuses an upload with an unknown session cookie" do
      expect { upload_game(headers: session_headers("unknown")) }.not_to change(Game, :count)

      expect(response).to have_http_status(:unauthorized)
    end

    it "refuses an upload without a session cookie when a user has no digest" do
      create_user(user_name: "never_logged_in", access_token_digest: nil)

      expect { upload_game(headers: {}) }.not_to change(Game, :count)

      expect(response).to have_http_status(:unauthorized)
    end

    it "refuses an upload with an empty session cookie when a user has an empty digest" do
      create_user(user_name: "empty_digest", access_token_digest: "")

      expect { upload_game(headers: session_headers("")) }.not_to change(Game, :count)

      expect(request.cookies).to include("session" => "")
      expect(response).to have_http_status(:unauthorized)
    end
  end

  it "creates a game for the logged-in user with a slug made from the title" do
    create_user(user_name: "someone_else")

    expect { upload_game(headers: owner_headers(user), title: "Moon Hopper: Part 2!") }.to change(Game, :count).by(1)

    expect(response).to have_http_status(:created)
    expect(response.parsed_body).to include(
      "title" => "Moon Hopper: Part 2!",
      "titleSlug" => "moon-hopper-part-2",
      "user_id" => user.id
    )
  end

  it "saves a draft when the status is missing" do
    expect(upload_game!(user)).to include("status" => "draft")
  end

  it "links known platform tags and ignores unknown ones" do
    Tag.create!(tag_type: "platform", name: "Web")
    Tag.create!(tag_type: "platform", name: "Linux")
    Tag.create!(tag_type: "genre", name: "Puzzle")

    publish_game!(user, platform_tag: %w[Web Unknown Puzzle])
    get "/api/v1/games/uploader/moon-hopper"

    expect(response.parsed_body["tags"]).to contain_exactly(include("tag_type" => "platform", "name" => "Web"))
  end

  it "makes every file in the zip available, even when folders contain files with the same name" do
    files = {
      "data.txt" => "root",
      "assets/data.txt" => "nested",
      "assets/sounds/effects/data.txt" => "deeply nested"
    }
    publish_game!(user, files: { "assets/" => "", **files })

    served = files.keys.to_h do |name|
      get "/game/uploader/moon-hopper/#{name}"
      expect(response).to have_http_status(:ok)
      [name, response.body]
    end

    expect(served).to eq(files)
  end

  it "explains the problem and saves nothing when the uploaded file is not a zip" do
    expect do
      upload_game(headers: owner_headers(user), zip: "this is not a zip archive")
    end.not_to change(Game, :count)

    expect(response).to have_http_status(422)
    expect(response.parsed_body).to eq("zip" => ["is not a valid zip file"])
  end

  it "explains the problem and saves nothing when the zip is missing" do
    expect do
      post "/api/v1/games", params: { game: { title: "Moon Hopper" } }, headers: owner_headers(user)
    end.not_to change(Game, :count)

    expect(response).to have_http_status(422)
    expect(response.parsed_body).to eq("zip" => ["is missing"])
  end
end
