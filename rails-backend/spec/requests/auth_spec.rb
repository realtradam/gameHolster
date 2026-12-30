require "rails_helper"
require_relative "../support/game_uploads"

RSpec.describe "Authentication", type: :request do
  before do
    https!
    OmniAuth.config.test_mode = true
    github_answers(uid: "1001", nickname: "octocat")
  end

  after do
    OmniAuth.config.test_mode = false
    OmniAuth.config.mock_auth.delete(:github)
  end

  def github_answers(uid:, nickname:)
    OmniAuth.config.mock_auth[:github] =
      OmniAuth::AuthHash.new(provider: "github", uid: uid, info: { nickname: nickname })
  end

  def start_login(browser = self, sec_fetch_site: "same-site")
    browser.post "/api/v1/auth/github", headers: { "Sec-Fetch-Site" => sec_fetch_site }
  end

  def sign_in(browser = self)
    start_login(browser)
    browser.follow_redirect!
  end

  def new_browser
    open_session.tap(&:https!)
  end

  def login_cookies
    Array(response.headers["Set-Cookie"]).flat_map(&:lines).grep(/\Alogin=/)
  end

  def expect_no_login(reason)
    expect(response).to redirect_to("https://site.example.com/?login_error=#{reason}#studio")
    expect(login_cookies).to be_empty
  end

  it "does not recognise an unencrypted, unknown or empty login cookie", :aggregate_failures do
    unencrypted = { "Cookie" => "login=#{create_user.session_token}" }

    [unencrypted, login_headers("unknown"), login_headers("")].each do |headers|
      get "/api/v1/auth/data", headers: headers

      expect(request.cookies).to include("login")
      expect(response).to have_http_status(:unauthorized)
    end
  end

  it "signs the admin in with a protected cookie and returns to the studio", :aggregate_failures do
    sign_in

    expect(response).to redirect_to("https://site.example.com/#studio")
    expect(login_cookies.sole.downcase.strip.split("; ")).to include("httponly", "secure", "samesite=lax")
    get "/api/v1/auth/data"
    expect(response.parsed_body).to eq("id" => User.sole.id, "user_name" => "octocat", "admin" => true)
  end

  it "uses the same user in every browser and signs out all of them at once", :aggregate_failures do
    browsers = [new_browser, new_browser]
    browsers.each { |browser| sign_in(browser) }
    browsers.each do |browser|
      browser.get "/api/v1/auth/data"
      expect(browser.response.parsed_body).to include("id" => User.sole.id)
    end

    browsers.first.delete "/api/v1/auth/logout"

    expect(browsers.first.response).to have_http_status(:no_content)
    browsers.each do |browser|
      browser.get "/api/v1/auth/data"
      expect(browser.response).to have_http_status(:unauthorized)
    end
  end

  it "lets other GitHub accounts in only while login is open, and never as admin", :aggregate_failures do
    github_answers(uid: "2002", nickname: "visitor")

    expect { sign_in }.not_to change(User, :count)
    expect_no_login("closed")

    allow(Rails.configuration.x).to receive(:login_open).and_return(true)
    sign_in
    expect(login_cookies).to be_one
    expect(User.sole).to have_attributes(user_name: "visitor", admin?: false)
  end

  it "fails without storing an account when another user already has the name", :aggregate_failures do
    create_user(user_name: "octocat")

    expect { sign_in }.not_to change(User, :count)

    expect_no_login("failed")
  end

  context "without OmniAuth's test mode" do
    before { OmniAuth.config.test_mode = false }

    it "refuses a callback with an invented state before asking GitHub", :aggregate_failures do
      expect_any_instance_of(OAuth2::Client).not_to receive(:request)
      start_login

      get "/api/v1/auth/github/callback", params: { code: "code", state: "invented" }
      follow_redirect!

      expect_no_login("failed")
    end

    it "starts a login only from the site and never on the games host", :aggregate_failures do
      start_login
      expect(response.location).to start_with("https://github.com/login/oauth/authorize?")

      start_login(sec_fetch_site: "cross-site")
      follow_redirect!
      expect_no_login("failed")

      on_games_host do
        start_login
        expect(response.location).not_to include("github.com")
      end
    end
  end
end
