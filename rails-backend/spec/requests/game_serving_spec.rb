require "rails_helper"
require_relative "../support/game_uploads"

RSpec.describe "Game serving", type: :request do
  let!(:user) { create_admin }

  def get_game_file(path, headers: {})
    on_games_host { get "/game/uploader/moon-hopper/#{path}", headers: headers }
  end

  def expect_games_without_session_token(path)
    expect(response).to have_http_status(:ok), path
    expect(response.body).to include("moon-hopper"), path
    expect(response.body).not_to include(user.session_token), path
  end

  it "does not serve game files on the API host" do
    publish_game!(user)

    get "/game/uploader/moon-hopper/index.html"

    expect(response).to have_http_status(:not_found)
  end

  it "answers API requests on the games host with 404 and saves nothing", :aggregate_failures do
    games_host = Rails.configuration.x.games_host

    [games_host, games_host.upcase].each do |host|
      on_games_host(host) { get "/api/v1/auth/data", headers: owner_headers(user) }
      expect(response).to have_http_status(:not_found), host

      expect do
        on_games_host(host) { upload_game(headers: owner_headers(user)) }
      end.not_to change { [Game.count, ActiveStorage::Blob.count] }
      expect(response).to have_http_status(:not_found), host
    end
  end

  describe "game files" do
    it "serves html from the root and from a nested folder with its exact content" do
      files = {
        "index.html" => "<!doctype html><p>Café 月</p>",
        "pages/help/about.html" => "<p>Über uns</p>"
      }
      publish_game!(user, files: files)

      files.each do |path, content|
        get_game_file(path)

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/html")
        expect(response.charset).to eq("utf-8")
        expect(response.body.b).to eq(content.b)
      end
    end

    it "serves javascript, including names with several dots" do
      files = { "game.js" => "let score = 1 < 2;", "a.min.js" => "let a='é';" }
      publish_game!(user, files: files)

      files.each do |path, content|
        get_game_file(path)

        expect(response).to have_http_status(:ok)
        expect(response.media_type).to eq("text/javascript")
        expect(response.body.b).to eq(content.b)
      end
    end

    {
      "game.js.gz" => "text/javascript",
      "game.wasm.gz" => "application/wasm",
      "game.data.gz" => "application/octet-stream",
      "game.wasm.br" => "application/wasm"
    }.each do |path, media_type|
      it "serves #{path} still compressed, as #{media_type}" do
        compressed = ActiveSupport::Gzip.compress("contents of #{path}")
        publish_game!(user, files: { path => compressed })

        get_game_file(path)

        expect(response).to have_http_status(:ok)
        expect(response.headers["Content-Encoding"]).to eq(path.end_with?(".br") ? "br" : "gzip")
        expect(response.media_type).to eq(media_type)
        expect(response.body.b).to eq(compressed.b)
      end
    end

    it "serves binary files with their exact bytes" do
      content = "\x00asm\x01\x00\x00\x00\xFF\xFE\x80".b
      publish_game!(user, files: { "game.wasm" => content })

      get_game_file("game.wasm")

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/wasm")
      expect(response.body.b).to eq(content)
    end

    it "does not serve another game's files through ../", :aggregate_failures do
      publish_game!(user)
      draft = upload_game!(user, title: "Secret Draft")

      get_game_file("..%2F#{draft["id"]}%2Findex.html")

      expect(response).to have_http_status(:not_found)
      expect(response.body).to be_empty
    end

    it "answers a repeated request with a 304 that caches treat like the 200", :aggregate_failures do
      publish_game!(user)
      get_game_file("index.html")
      cache_control = response.headers["Cache-Control"]
      expect(cache_control.split(", ")).to contain_exactly("public", "max-age=300")

      get_game_file("index.html", headers: { "If-Modified-Since" => response.headers["Last-Modified"] })

      expect(response).to have_http_status(:not_modified)
      expect(response.headers["Cache-Control"]).to eq(cache_control)
      expect(response.headers).not_to include("Set-Cookie")
    end

    it "lets every kind of game file be framed" do
      paths = %w[index.html game.js game.wasm.gz style.css]
      publish_game!(user, files: paths.to_h { |path| [path, "content"] })

      paths.each do |path|
        get_game_file(path)

        expect(response).to have_http_status(:ok)
        expect(response.headers).not_to include("X-Frame-Options")
      end
    end
  end

  describe "images" do
    def get_image(file, **options)
      get "/api/v1/games_img/uploader/moon-hopper/#{file}", **options
    end

    it "serves each type as AVIF and WebP, which a CDN may keep", :aggregate_failures do
      sizes = { "card" => [10, 14], "char" => [20, 10], "title" => [30, 10] }
      publish_game!(user, images: sizes.to_h { |type, size| [:"#{type}_img", gradient(*size).pngsave_buffer] })

      sizes.keys.product(%w[avif webp]).each do |type, format|
        get_image("#{type}.#{format}", headers: owner_headers(user))
        expect(response.media_type).to eq("image/#{format}")
        expect(decode(response.body).size).to eq(sizes[type])
        expect(response.headers).to include("Cache-Control" => "max-age=300, public")
        expect(response.headers).not_to include("Set-Cookie")

        get_image("#{type}.#{format}", headers: { **owner_headers(user), "If-None-Match" => response.headers["ETag"] })
        expect(response).to have_http_status(:not_modified)
        expect(response.headers).to include("Cache-Control" => "max-age=300, public")
        expect(response.headers).not_to include("Set-Cookie")
      end
    end

    it "shrinks a large image to 1000 pixels and keeps it transparent", :aggregate_failures do
      opaque_right_half = Vips::Image.xyz(1500, 1200)[0] >= 750
      publish_game!(user, images: { card_img: gradient(1500, 1200).bandjoin(opaque_right_half).pngsave_buffer })

      { "card.avif" => "heifload_buffer", "card.webp" => "webpload_buffer" }.each do |file, loader|
        get_image(file)
        image = decode(response.body)

        expect(image.get("vips-loader")).to eq(loader)
        expect(image.size).to eq([1000, 800])
        expect([image.getpoint(100, 400).last, image.getpoint(900, 400).last]).to eq([0, 255])
      end
    end

    it "keeps every pixel of pixel art, as WebP only", :aggregate_failures do
      sprite = gradient(1200, 1100)
      publish_game!(user, img_rendering: "pixelated", images: { card_img: sprite.pngsave_buffer })

      get_image("card.webp")
      expect((decode(response.body) - sprite).abs.max).to eq(0)
      get_image("card.avif")
      expect(response).to have_http_status(:not_found)
    end

    it "answers with an empty 404 when there is no such image", :aggregate_failures do
      publish_game!(user, images: { card_img: gradient.pngsave_buffer })

      %w[
        uploader/moon-hopper/char.webp
        uploader/moon-hopper/unknown.webp
        uploader/moon-hopper/card.png
        nobody/moon-hopper/card.webp
      ].each do |path|
        get "/api/v1/games_img/#{path}"

        expect(response).to have_http_status(:not_found), path
        expect(response.body).to be_empty, path
      end
    end
  end

  it "answers requests for an unknown user's games with 404", :aggregate_failures do
    publish_game!(user)

    %w[
      /api/v1/games/nobody
      /api/v1/games/nobody/moon-hopper
    ].each do |path|
      get path

      expect(response).to have_http_status(:not_found), path
    end
  end

  it "never shows a user's session token to visitors", :aggregate_failures do
    publish_game!(user)

    %w[
      /api/v1/games
      /api/v1/games/uploader
      /api/v1/games/uploader/moon-hopper
    ].each do |path|
      get path, headers: { "Cookie" => "" }
      expect_games_without_session_token(path)
    end

    %w[
      /game/nobody/unknown/index.html
      /game/uploader/unknown/index.html
    ].each do |path|
      on_games_host { get path, headers: { "Cookie" => "" } }
      expect(response).to have_http_status(:not_found), path
      expect(response.body).to be_empty, path
    end
  end

  describe "JSON" do
    let(:expected_game) do
      {
        "title" => "Moon Hopper",
        "titleSlug" => "moon-hopper",
        "description" => "Hop across the moon",
        "github_link" => "https://github.com/uploader/moon-hopper",
        "img_rendering" => "pixelated",
        "status" => "published",
        "tags" => [include("tag_type" => "platform", "name" => "Web")]
      }
    end
    let!(:game_id) do
      Tag.create!(tag_type: "platform", name: "Web")
      publish_game!(
        user,
        description: "Hop across the moon",
        github_link: "https://github.com/uploader/moon-hopper",
        img_rendering: "pixelated",
        platform_tag: ["Web"]
      )["id"]
    end

    it "lists all games with the fields the frontends use" do
      get "/api/v1/games"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to contain_exactly(
        include("id" => game_id, "user" => { "id" => user.id, "user_name" => "uploader" }, **expected_game)
      )
    end

    it "lists a user's games with the fields the frontends use" do
      create_user(user_name: "someone_else").games.create!(title: "Other Game", status: :published)

      get "/api/v1/games/uploader"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to contain_exactly(include("id" => game_id, **expected_game))
    end

    it "returns game details with the fields the frontends use" do
      get "/api/v1/games/uploader/moon-hopper"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("id" => game_id, **expected_game)
    end

    %w[/api/v1/games /api/v1/games/uploader].each do |path|
      it "orders #{path} newest first" do
        publish_game!(user, title: "Second")
        publish_game!(user, title: "Third")

        get path

        expect(response.parsed_body.pluck("title")).to eq(["Third", "Second", "Moon Hopper"])
      end
    end
  end
end
