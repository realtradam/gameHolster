require "rails_helper"
require_relative "../support/game_uploads"

RSpec.describe "Game upload", type: :request do
  let!(:user) { create_user }

  it "refuses an upload without a session cookie when a user has no digest" do
    create_user(user_name: "never_logged_in", access_token_digest: nil)

    expect { upload_game(headers: {}) }.not_to change(Game, :count)

    expect(response).to have_http_status(:unauthorized)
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

  it "keeps letters of other alphabets in the address and serves the game there", :aggregate_failures do
    game = publish_game!(user, title: "Café 月のゲーム", images: { card_img: gradient.pngsave_buffer })

    expect(game["titleSlug"]).to eq("cafe-月のゲーム")

    slug = ERB::Util.url_encode(game["titleSlug"])
    get "/api/v1/games/uploader/#{slug}"
    expect(response.parsed_body).to include("id" => game["id"])

    get "/api/v1/games_img/uploader/#{slug}/card.webp"
    expect(response).to have_http_status(:ok)

    on_games_host { get "/game/uploader/#{slug}/index.html" }
    expect(response.body).to eq("<h1>Game</h1>")
  end

  it "refuses a second game with the same address, but only for the same user" do
    upload_game!(user, title: "Moon Hopper")

    expect do
      upload_game(headers: owner_headers(user), title: "moon-hopper!")
    end.not_to change { [Game.count, ActiveStorage::Blob.count] }

    expect(response).to have_http_status(422)
    expect(response.parsed_body).to eq("title" => ["is too similar to one of your other games"])

    upload_game!(create_user(user_name: "someone_else"), title: "Moon Hopper")
  end

  it "explains the problem and saves nothing when the title is missing, too long or only symbols", :aggregate_failures do
    {
      {} => "can't be blank",
      { title: "a" * 201 } => "is too long (maximum is 200 characters)",
      { title: "!!!" } => "needs at least one letter or digit"
    }.each do |title, message|
      zip = uploaded_file(build_zip(GameUploads::DEFAULT_FILES), "game.zip", "application/zip")

      expect do
        post "/api/v1/games", params: { game: { zip: zip, **title } }, headers: owner_headers(user)
      end.not_to change { [Game.count, ActiveStorage::Blob.count] }

      expect(response).to have_http_status(422)
      expect(response.parsed_body).to eq("title" => [message])
    end
  end

  it "answers a request without game data with 400, or 401 when not logged in", :aggregate_failures do
    [{}, { game: "" }, { game: "text" }].each do |params|
      post "/api/v1/games", params: params, headers: owner_headers(user)
      expect(response).to have_http_status(:bad_request)

      post "/api/v1/games", params: params, headers: { "Cookie" => "" }
      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).to eq("info" => "Not logged in")
    end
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
      on_games_host { get "/game/uploader/moon-hopper/#{name}" }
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

  it "leaves nothing behind when a zip is damaged halfway or lists more files than it has", :aggregate_failures do
    zip = build_zip("index.html" => "<h1>Game</h1>", "game.data" => "level " * 100).b
    damaged_file = zip.dup.tap { |copy| copy[copy.index("PK\x01\x02") - 8, 4] = "\xFF".b * 4 }
    damaged_list = zip.dup.tap { |copy| copy[copy.rindex("PK\x01\x02"), 4] = "gone" }

    [damaged_file, damaged_list].each do |damaged_zip|
      expect do
        upload_game(headers: owner_headers(user), zip: damaged_zip, images: { card_img: gradient.pngsave_buffer })
      end.not_to change { everything_stored }

      expect(response).to have_http_status(422)
      expect(response.parsed_body).to eq("zip" => ["is not a valid zip file"])
    end
  end

  it "refuses zips with entries that point outside the game or are links", :aggregate_failures do
    symlink = build_zip("index.html" => "<h1>Game</h1>", "link" => "/etc/passwd").b
    symlink.setbyte(symlink.rindex("PK\x01\x02") + 41, 0xA1)
    outside = ["../../evil.txt", "#{Rails.root}/tmp/storage/evil.txt"].map do |name|
      build_zip("index.html" => "<h1>Game</h1>", name.tr("/", "|") => "evil").b.gsub("|", "/")
    end

    [symlink, *outside].each do |unsafe_zip|
      expect do
        upload_game(headers: owner_headers(user), zip: unsafe_zip)
      end.not_to change { everything_stored }

      expect(response).to have_http_status(422)
      expect(response.parsed_body).to eq("zip" => ["contains an unsafe file name"])
    end
  end

  it "leaves nothing behind when the last file made from an image can't be stored" do
    stored_files = 0
    allow(ActiveStorage::Blob.service).to receive(:upload).and_wrap_original do |upload, *arguments, **options|
      raise IOError, "disk is broken" if (stored_files += 1) == 3

      upload.call(*arguments, **options)
    end

    expect do
      expect do
        upload_game(headers: owner_headers(user), images: { card_img: gradient.pngsave_buffer })
      end.to raise_error(IOError)
    end.not_to change { everything_stored }
  end

  it "removes temporary folders that are more than a day old", :aggregate_failures do
    old, recent = { "upload-old" => 25.hours.ago.to_time, "upload-recent" => 23.hours.ago.to_time }.map do |name, time|
      Rails.configuration.x.game_files_root.join(name).tap do |folder|
        folder.mkpath
        folder.utime(time, time)
      end
    end

    upload_game!(user)

    expect(old).not_to exist
    expect(recent).to exist
  end

  it "explains the problem and saves nothing when the zip is missing" do
    expect do
      post "/api/v1/games", params: { game: { title: "Moon Hopper" } }, headers: owner_headers(user)
    end.not_to change(Game, :count)

    expect(response).to have_http_status(422)
    expect(response.parsed_body).to eq("zip" => ["is missing"])
  end

  it "refuses artwork that is not an uploaded file, but treats an empty field as no artwork", :aggregate_failures do
    zip = uploaded_file(build_zip(GameUploads::DEFAULT_FILES), "game.zip", "application/zip")
    game = { title: "Moon Hopper", zip: zip, char_img: "" }

    [
      { card_img: "text", title_img: " " },
      { card_img: ["text"], title_img: { file: "text" } }
    ].each do |artwork|
      expect do
        post "/api/v1/games", params: { game: { **game, **artwork } }, headers: owner_headers(user)
      end.not_to change { [Game.count, ActiveStorage::Blob.count] }

      expect(response).to have_http_status(422)
      expect(response.parsed_body).to eq(
        "card_img" => ["is not an uploaded file"], "title_img" => ["is not an uploaded file"]
      )
      zip.rewind
    end

    post "/api/v1/games", params: { game: game }, headers: owner_headers(user)
    expect(response).to have_http_status(:created)
  end

  it "names every image it can't read and saves nothing", :aggregate_failures do
    cut_off_png = gradient(300, 200).pngsave_buffer.byteslice(0, 1000)

    expect do
      upload_game(headers: owner_headers(user), images: { card_img: "text", char_img: cut_off_png })
    end.not_to change { everything_stored }

    expect(response).to have_http_status(422)
    expect(response.parsed_body).to eq("card_img" => [Artwork::UNREADABLE], "char_img" => [Artwork::UNREADABLE])
  end

  it "refuses null characters in text fields and ignores a platform tag that contains one", :aggregate_failures do
    text_fields = %w[title description github_link img_rendering]

    expect do
      upload_game(headers: owner_headers(user), **text_fields.to_h { |field| [field.to_sym, "\0"] })
    end.not_to change { [Game.count, ActiveStorage::Blob.count] }

    expect(response).to have_http_status(422)
    expect(response.parsed_body).to eq(text_fields.to_h { |field| [field, ["can't contain null characters"]] })

    upload_game!(user, platform_tag: ["Web\0"])
  end

  it "does not publish a zip that lies on the server when its path is sent instead of a file" do
    Tempfile.create(["server", ".zip"], binmode: true) do |server_zip|
      server_zip.write(build_zip(GameUploads::DEFAULT_FILES))
      server_zip.flush

      expect do
        post "/api/v1/games", params: { game: { title: "Moon Hopper", zip: server_zip.path } }, headers: owner_headers(user)
      end.not_to change { [Game.count, ActiveStorage::Blob.count] }
    end

    expect(response).to have_http_status(422)
    expect(response.parsed_body).to eq("zip" => ["is missing"])
  end
end
