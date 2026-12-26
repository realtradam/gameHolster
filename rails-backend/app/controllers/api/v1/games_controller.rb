class Api::V1::GamesController < ApplicationController
  #skip_before_action :verify_authenticity_token
  before_action :allow_iframe, only: [:show_file]
  def create
    return render json: { info: "Not logged in" }, status: 401 unless current_user

    attributes = game_params
    images = params[:game].slice(:card_img, :char_img, :title_img)
    invalid_images = images.reject do |_field, image|
      left_empty?(image) || uploaded_file?(image)
    end
    return render json: invalid_images.transform_values { ["is not an uploaded file"] }, status: 422 unless invalid_images.empty?

    @game = current_user.games.new(attributes.except(:status, :platform_tag, :zip))
    @game.status = attributes[:status].to_i
    @game.tags = Array(attributes[:platform_tag]).filter_map do |name|
      Tag.find_by(tag_type: "platform", name: name) unless name.to_s.include?("\0")
    end
    return render json: @game.errors, status: 422 unless @game.valid?

    zip = attributes[:zip]
    return render json: { zip: ["is missing"] }, status: 422 unless uploaded_file?(zip)

    GameFiles.unpack(zip.path) { |folder| @game.save_with_files!(folder) }
    render json: @game, status: :created
  rescue GameFiles::RefusedZip => error
    render json: { zip: [error.message] }, status: 422
  rescue ActiveRecord::RecordInvalid
    render json: @game.errors, status: 422
  rescue ActiveRecord::RecordNotUnique
    render json: { title: [Game::TITLE_TAKEN_MESSAGE] }, status: 422
  end


  def index
    game = Game.published.order(created_at: :desc)
    render json: game.to_json(include: [tags: { only: [:tag_type, :name] }, user: { only: [:user_name, :id] }], except: [:user_id])
  end

  # single game or list of user's games
  #get 'games/:user/:game', to: 'games#show'
  #get 'games/:user', to: 'games#show'
  def show
    user = User.find_by! user_name: params[:user]
    if params[:game].nil?
      games = Game.published.where(user_id: user.id).order(created_at: :desc)
      render json: games.to_json(include: [:tags])
    else
      game = Game.published.find_by! user_id: user.id, titleSlug: params[:game]
      render json: game.to_json(include: [:tags])
    end
  end

  def show_file
    user = User.find_by user_name: params[:user]
    game = user&.games&.published&.find_by(titleSlug: params[:game])
    file = game && GameFiles.find(game.id, params[:path])
    return head :not_found unless file

    expires_in 5.minutes, public: true
    self.status, headers, self.response_body = Rack::Files.new(nil).serving(request, file)
    response.headers.merge!(headers.except("x-cascade").merge(file_type_headers(file)))
  end

  def show_img
    user = User.find_by! user_name: params[:user]
    game = Game.published.find_by! user_id: user.id, titleSlug: params[:game]

    image = case params[:type]
            when "char" then game.char_img
            when "title" then game.title_img
            when "card" then game.card_img
            end
    return head :not_found unless image&.attached?

    send_data image.download, type: 'image/png', disposition: 'inline'
  end

  private

  def game_params
    params.expect(game: [
      :title,
      :description,
      :github_link,
      :img_rendering,
      :status,
      :order,
      :card_img,
      :char_img,
      :title_img,
      :zip,
      platform_tag: []
    ])
  end

  def left_empty?(value)
    value.nil? || value == ""
  end

  def uploaded_file?(value)
    value.is_a?(ActionDispatch::Http::UploadedFile)
  end

  def file_type_headers(file)
    encoding = { ".gz" => "gzip", ".br" => "br" }[File.extname(file)]
    file = file.delete_suffix(File.extname(file)) if encoding
    type = Rack::Mime.mime_type(File.extname(file), "application/octet-stream")
    type += "; charset=utf-8" if type.start_with?("text/")
    { "content-type" => type, "content-encoding" => encoding }.compact
  end

  def allow_iframe
    response.headers.delete('X-Frame-Options')
  end
end
