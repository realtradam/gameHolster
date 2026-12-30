require "rails_helper"
require_relative "../support/game_uploads"

RSpec.describe "Upload token", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let!(:admin) { create_admin }

  it "lets the admin upload a game without the login cookie", :aggregate_failures do
    post "/api/v1/upload_token", headers: login_headers(admin.session_token)

    expect(response).to have_http_status(:created)
    expect(response.parsed_body["url"]).to eq("http://www.example.com/api/v1/games")

    expect { upload_game(headers: upload_token_headers(response.parsed_body["token"])) }.to change(admin.games, :count).by(1)
    expect(response).to have_http_status(:created)
  end

  it "is given only to the admin", :aggregate_failures do
    post "/api/v1/upload_token"
    expect(response).to have_http_status(:unauthorized)

    post "/api/v1/upload_token", headers: login_headers(create_user(user_name: "visitor").session_token)
    expect(response).to have_http_status(:forbidden)
    expect(response.parsed_body).not_to include("token")
  end

  it "is needed for every upload and ends after an hour or at sign-out", :aggregate_failures do
    signed_out = admin.generate_token_for(:upload)
    admin.regenerate_session_token
    expired = travel_to(61.minutes.ago) { admin.generate_token_for(:upload) }
    not_admin = create_user(user_name: "visitor").generate_token_for(:upload)

    refused = [expired, signed_out, not_admin, "invented"].map { |token| upload_token_headers(token) }
    [login_headers(admin.session_token), *refused].each do |headers|
      expect { upload_game(headers: headers) }.not_to change { everything_stored }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  it "works only on the upload address" do
    host! "api.example.com"

    expect { upload_game(headers: owner_headers(admin)) }.not_to change { everything_stored }

    expect(response).to have_http_status(:not_found)
  end
end
