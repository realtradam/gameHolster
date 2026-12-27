require "rails_helper"
require_relative "../support/game_uploads"

RSpec.describe "Draft visibility", type: :request do
  let!(:owner) { create_user }

  def expect_only_published_game_listed(path)
    expect(response).to have_http_status(:ok), path
    expect(response.parsed_body.pluck("id")).to eq([published["id"]]), path
  end

  shared_examples "keeps drafts hidden" do
    before do
      upload_game!(owner, title: "Secret Draft", status: "0", images: { card_img: gradient.pngsave_buffer })
    end

    let!(:published) { publish_game!(owner, title: "Public Game") }

    it "shows only the published game wherever games are listed", :aggregate_failures do
      %w[
        /api/v1/games
        /api/v1/games/uploader
      ].each do |path|
        get path, headers: request_headers
        expect_only_published_game_listed(path)
      end

      %w[
        /game/nobody/secret-draft/index.html
        /game/uploader/unknown/index.html
        /game/uploader/secret-draft/index.html
      ].each do |path|
        on_games_host { get path, headers: request_headers }
        expect(response).to have_http_status(:not_found), path
        expect(response.body).to be_empty, path
      end
    end

    it "answers requests for a draft's details and images like ones for an unknown game", :aggregate_failures do
      %w[secret-draft unknown].each do |slug|
        ["/api/v1/games/uploader/#{slug}", "/api/v1/games_img/uploader/#{slug}/card.webp"].each do |path|
          get path, headers: request_headers

          expect(response).to have_http_status(:not_found), path
        end
      end
    end
  end

  context "without a session cookie" do
    let(:request_headers) { {} }

    include_examples "keeps drafts hidden"
  end

  context "with the owner's session cookie" do
    let(:request_headers) { owner_headers(owner) }

    include_examples "keeps drafts hidden"
  end
end
