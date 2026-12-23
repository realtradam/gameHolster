require "rails_helper"
require_relative "../support/game_uploads"

RSpec.describe "Draft visibility", type: :request do
  let!(:owner) { create_user }
  let(:draft_image) { "\x89PNG draft".b }
  let(:published_image) { "\x89PNG published".b }

  def upload_draft(title: "Secret Draft")
    upload_game!(owner, title: title, status: "0", files: { "index.html" => "draft page" }, images: { card_img: draft_image })
  end

  def upload_published(title: "Public Game")
    publish_game!(owner, title: title, files: { "index.html" => "public page" }, images: { card_img: published_image })
  end

  def listed_ids
    response.parsed_body.pluck("id")
  end

  # Each read path looks up games on its own, so every one of them is checked.
  shared_examples "keeps drafts hidden" do
    before { upload_draft }

    let!(:published) { upload_published }

    it "shows only the published game wherever games are listed", :aggregate_failures do
      %w[
        /api/v1/games
        /api/v1/games/uploader
        /game/nobody/secret-draft/index.html
        /game/uploader/unknown/index.html
        /game/uploader/secret-draft/index.html
      ].each do |path|
        get path, headers: request_headers

        expect(response).to have_http_status(:ok), path
        expect(listed_ids).to eq([published["id"]]), path
      end
    end

    it "answers requests for a draft's details and images like ones for an unknown game", :aggregate_failures do
      %w[secret-draft unknown].each do |slug|
        ["/api/v1/games/uploader/#{slug}", "/api/v1/games_img/uploader/#{slug}?type=card"].each do |path|
          get path, headers: request_headers

          expect(response).to have_http_status(:not_found), path
        end
      end
    end
  end

  it "serves the published game when a draft shares its slug", :aggregate_failures do
    upload_draft(title: "Shared Title")
    published = upload_published(title: "Shared Title")

    get "/api/v1/games/uploader/shared-title"
    expect(response.parsed_body).to include("id" => published["id"])

    get "/api/v1/games_img/uploader/shared-title", params: { type: "card" }
    expect(response.body.b).to eq(published_image)

    get "/game/uploader/shared-title/index.html"
    expect(response.body).to eq("public page")
  end

  context "without a session cookie" do
    let(:request_headers) { {} }

    include_examples "keeps drafts hidden"
  end

  context "with the owner's session cookie" do
    let(:request_headers) { owner_headers(owner) }

    include_examples "keeps drafts hidden"

    it "is recognised as the owner" do
      get "/api/v1/auth/data", headers: request_headers

      expect(response.parsed_body).to include("id" => owner.id)
    end
  end
end
