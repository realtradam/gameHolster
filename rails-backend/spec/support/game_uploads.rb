require "active_job/test_helper"
require "zip"

module GameUploads
  DEFAULT_FILES = { "index.html" => "<h1>Game</h1>" }.freeze

  def self.storage_root
    root = Pathname(ActiveStorage::Blob.service.root).realpath
    expected = Rails.root.realpath.join("tmp/storage")
    raise "Refusing to use #{root} as test storage" unless Rails.env.test? && root == expected

    root
  end

  def self.clear_storage
    storage_root.children.each do |child|
      child.rmtree unless child.basename.to_s == ".keep"
    end
  end

  def everything_stored
    files = GameUploads.storage_root.glob("**/*").select(&:file?)
    [Game.count, ActiveStorage::Blob.count, ActiveStorage::Attachment.count,
     files, Rails.configuration.x.game_files_root.glob("*")]
  end

  def create_user(user_name: "uploader", identifier: SecureRandom.uuid)
    User.create!(provider: "github", identifier: identifier, user_name: user_name)
  end

  def create_admin
    create_user(identifier: Rails.configuration.x.admin.delete_prefix("github:"))
  end

  def login_headers(session_token)
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.encrypted[:login] = session_token
    { "Cookie" => "login=#{Rack::Utils.escape(cookie_jar[:login])}" }
  end

  def upload_token_headers(token)
    { "Authorization" => "Bearer #{token}" }
  end

  def owner_headers(user)
    { **login_headers(user.session_token), **upload_token_headers(user.generate_token_for(:upload)) }
  end

  def on_games_host(games_host = Rails.configuration.x.games_host)
    previous_host = integration_session.host
    host! games_host
    yield
  ensure
    host! previous_host
  end

  def build_zip(files)
    Zip::OutputStream.write_buffer do |zip|
      files.each do |name, content|
        zip.put_next_entry(name)
        zip.write(content) unless name.end_with?("/")
      end
    end.string
  end

  def gradient(width = 10, height = 14)
    (Vips::Image.xyz(width, height) % 256).bandjoin(100).cast(:uchar).copy(interpretation: :srgb)
  end

  def decode(image_content)
    Vips::Image.new_from_buffer(image_content, "")
  end

  def uploaded_file(content, filename, content_type)
    Rack::Test::UploadedFile.new(StringIO.new(content), content_type, true, original_filename: filename)
  end

  def upload_game(headers:, files: DEFAULT_FILES, zip: build_zip(files), images: {}, **attributes)
    image_files = images.to_h { |name, content| [name, uploaded_file(content, "#{name}.png", "image/png")] }
    game = { title: "Moon Hopper", **attributes, **image_files, zip: uploaded_file(zip, "game.zip", "application/zip") }
    post "/api/v1/games", params: { game: game }, headers: headers
  end

  def upload_game!(user, **options)
    upload_game(headers: owner_headers(user), **options)
    expect(response).to have_http_status(:created)
    response.parsed_body
  end

  def publish_game!(user, **options)
    upload_game!(user, status: "1", **options)
  end
end

RSpec.configure do |config|
  config.include ActiveJob::TestHelper, type: :request
  config.include GameUploads, type: :request
  config.before(:suite) { GameUploads.storage_root }
  config.after(:suite) { GameUploads.clear_storage }
end
