class Api::V1::AuthController < ApplicationController
  def data
    if current_user
      render json: { id: current_user.id, user_name: current_user.user_name, admin: current_user.admin? }
    else
      render json: { info: "Not logged in" }, status: 401
    end
  end

  def callback
    account = request.env["omniauth.auth"]
    return failure unless account

    user = User.sign_in(account)
    return redirect_to_studio(login_error: "closed") unless user

    cookies.encrypted[:login] = {
      value: user.session_token,
      expires: 30.days,
      httponly: true,
      secure: true,
      same_site: :lax
    }
    redirect_to_studio
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    failure
  end

  def failure
    redirect_to_studio(login_error: "failed")
  end

  def logout
    current_user&.regenerate_session_token
    cookies.delete(:login)
    head :no_content
  end

  private

  def redirect_to_studio(query = {})
    query_string = "?#{query.to_query}" if query.any?
    redirect_to "#{Rails.configuration.x.site_origin}/#{query_string}#studio", allow_other_host: true
  end
end
