class ApplicationController < ActionController::API
  include ActionController::Cookies
  include ActionController::RequestForgeryProtection

  private

  def current_user
    session_token = cookies.encrypted[:login]
    @current_user ||= User.find_by(session_token: session_token) if session_token.present?
  end
end
