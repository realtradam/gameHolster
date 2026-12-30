class Api::V1::GamesController < ApplicationController
  #skip_before_action :verify_authenticity_token
  before_action :allow_iframe, only: [:show_file]
  def create
    uploader = User.find_by_token_for(:upload, request.authorization.to_s.delete_prefix("Bearer "))
    return render json: { info: "Not logged in" }, status: 401 unless uploader&.admin?

    attributes = game_params
    images = params[:game].slice(:card_img, :char_img, :title_img)
    invalid_images = images.reject do |_field, image|
      left_empty?(image) || uploaded_file?(image)
    end
    return render json: invalid_images.transform_values { ["is not an uploaded file"] }, status: 422 unless invalid_images.empty?

    @game = uploader.games.new(attributes.except(:status, :platform_tag, :zip))
    @game.status = attributes[:status].to_i
    @game.tags = Array(attributes[:platform_tag]).filter_map do |name|
      Tag.find_by(tag_type: "platform", name: name) unless name.to_s.include?("\0")
    end
    return render json: @game.errors, status: 422 unless @game.valid?

    zip = attributes[:zip]
    return render json: { zip: ["is missing"] }, status: 422 unless uploaded_file?(zip)

    refused_images = attach_converted(images)
    return render json: refused_images, status: 422 unless refused_images.empty?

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
    type, format = params.values_at(:type, :format)
    return head :not_found unless Game::IMAGE_TYPES.include?(type) && Game::IMAGE_FORMATS.include?(format)

    user = User.find_by user_name: params[:user]
    game = user&.games&.published&.find_by(titleSlug: params[:game])
    image = game&.public_send("#{type}_#{format}")
    return head :not_found unless image&.attached?

    expires_in 5.minutes, public: true
    send_data image.download, type: "image/#{format}", disposition: "inline"
  end

  private

  def attach_converted(images)
    refused_images = images.each_pair.with_object({}) do |(field, image), refused|
      next if left_empty?(image)

      type = field.delete_suffix("_img")
      Artwork.convert(image.path, pixel_art: @game.pixel_art?).each do |format, content|
        @game.public_send("#{type}_#{format}").attach(io: StringIO.new(content), filename: "#{type}.#{format}")
      end
    rescue Artwork::RefusedImage => error
      refused[field] = [error.message]
    end
    GC.start if images.values.any?(&:present?)
    refused_images
  end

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
