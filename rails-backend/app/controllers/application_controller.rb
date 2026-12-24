class ApplicationController < ActionController::API
  include ActionController::Cookies
  include ActionController::RequestForgeryProtection

  private

  def current_user
    @current_user ||= User.find_by(access_token_digest: cookies[:session]) if cookies[:session].present?
  end
end
