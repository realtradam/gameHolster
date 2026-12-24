require "zip"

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

    @game.zip = zip
    begin
      @game.save_zip(zip)
    rescue Zip::Error
      return render json: { zip: ["is not a valid zip file"] }, status: 422
    end

    if @game.save
      render json: @game, status: :created
    else
      render json: @game.errors, status: 422
    end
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

  # :user/:game/*path/:file
  def show_file
    user = User.find_by user_name: params[:user]

    if(user.nil?)
      game = Game.published.order(created_at: :desc)
      render json: game
      return
    end

    game = Game.published.find_by user_id: user.id, titleSlug: params[:game]

    if(game.nil?)
      game = Game.published.order(created_at: :desc)
      render json: game
      return
    end

    # format and file is seperated in rails
    filename = params[:file]
    if !params[:format].nil?
      filename = "#{filename}.#{params[:format]}"
    end

    # if we have no path, make it a blank string
    # this lets us later match with files that are in the root
    params[:path] ||= ""

    result = game.game_files.blobs.find_by(filename: filename, filepath: params[:path].delete_suffix('/').delete_prefix('/')) # TODO check if we need to do the prefix/suffix deletion at all

    # we shouldnt need this
    #result ||= game.game_files.blobs.find_by(filename: filename)
    if(result.nil?)
      render json: { filename: filename, filepath: params[:path] }
      return
    end

    format = filename.rpartition('.').last
    if format == "html"
      render html: result.download.html_safe
    elsif format == "js"
      render js: result.download.html_safe
      #else
      #  redirect_to url_for(result)
      #end
    elsif format == "gz"
      response.headers['Content-Encoding'] = 'gzip'
      second_ext = filename.rpartition('.').first.rpartition('.').last
      if second_ext == 'js'
        send_data result.download.html_safe, filename: filename, disposition: "inline", type: "application/javascript"
      elsif second_ext == 'wasm'
        send_data result.download.html_safe, filename: filename, disposition: "inline", type: "application/wasm"
      elsif second_ext == 'data'
        send_data result.download.html_safe, filename: filename, disposition: "inline", type: "application/octet-stream"
      else
        send_data result.download.html_safe, filename: filename, disposition: "inline"
      end
    else
      send_data result.download.html_safe, filename: filename, disposition: "inline"
    end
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

  def allow_iframe
    response.headers.delete('X-Frame-Options')
  end
end
