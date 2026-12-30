require "rails_helper"
require_relative "../support/game_uploads"

RSpec.describe "Forged host headers", type: :request do
  def claiming(host)
    { "X-Forwarded-Host" => host, "Forwarded" => "host=#{host}" }
  end

  it "cannot switch a request between the API host and the games host", :aggregate_failures do
    publish_game!(create_admin)

    get "/api/v1/games", headers: claiming("games.example.com")
    expect(response).to have_http_status(:ok)
    get "/game/uploader/moon-hopper/index.html", headers: claiming("games.example.com")
    expect(response).to have_http_status(:not_found)

    on_games_host do
      get "/game/uploader/moon-hopper/index.html", headers: claiming("www.example.com")
      expect(response).to have_http_status(:ok)
      get "/api/v1/games", headers: claiming("www.example.com")
      expect(response).to have_http_status(:not_found)
    end
  end

  it "cannot start a login on the games host" do
    on_games_host do
      post "/api/v1/auth/github", headers: { "Sec-Fetch-Site" => "same-site", **claiming("www.example.com") }
      expect(response.location).not_to include("github.com")
    end
  end
end
