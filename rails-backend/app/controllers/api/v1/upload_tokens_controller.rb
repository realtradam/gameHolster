class Api::V1::UploadTokensController < ApplicationController
  def create
    return render json: { info: "Not logged in" }, status: 401 unless current_user
    return render json: { info: "Only the admin can upload" }, status: 403 unless current_user.admin?

    render json: {
      token: current_user.generate_token_for(:upload),
      url: "#{Rails.configuration.x.upload_origin}/api/v1/games"
    }, status: :created
  end
end
