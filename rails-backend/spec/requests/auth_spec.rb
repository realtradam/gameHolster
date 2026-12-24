require "rails_helper"
require_relative "../support/game_uploads"

RSpec.describe "Authentication", type: :request do
  it "tells the logged-in user only their id and user name" do
    user = create_user
    user.update!(user_data: { name: "Real Name", email: "private@example.com" })

    get "/api/v1/auth/data", headers: owner_headers(user)

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq("id" => user.id, "user_name" => "uploader")
  end

  it "does not recognise an unknown or empty session cookie, even when a user has an empty digest", :aggregate_failures do
    create_user(access_token_digest: "")

    ["unknown", ""].each do |session|
      get "/api/v1/auth/data", headers: session_headers(session)

      expect(request.cookies).to include("session" => session)
      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).to eq("info" => "Not logged in")
    end
  end

  it "logs in with a cookie that JavaScript cannot read and that is only sent over https" do
    token_response = Net::HTTPOK.new("1.1", "200", "OK")
    allow(token_response).to receive(:body).and_return({ access_token: "github-token" }.to_json)
    allow(Net::HTTP).to receive(:post).and_return(token_response)
    allow(Net::HTTP).to receive(:get).and_return({ id: 42, login: "octocat" }.to_json)

    https!
    get "/api/v1/auth/callback", params: { code: "code" }

    session_cookie = Array(response.headers["Set-Cookie"]).flat_map(&:lines).grep(/\Asession=/).sole
    expect(session_cookie.downcase.strip.split("; ")).to include("httponly", "secure", "samesite=lax")

    get "/api/v1/auth/data"
    expect(response.parsed_body).to include("user_name" => "octocat")
  end
end
