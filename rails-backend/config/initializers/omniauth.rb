OmniAuth.configure do |config|
  config.path_prefix = "/api/v1/auth"
  config.logger = Rails.logger
  config.allowed_hosts = Rails.configuration.x.login_hosts
  config.failure_raise_out_environments = []
  config.request_validation_phase = lambda do |env|
    next if %w[same-origin same-site].include?(env["HTTP_SEC_FETCH_SITE"])

    raise OmniAuth::AuthenticityError, "The login was not started from the site"
  end
end

Rails.application.config.middleware.use OmniAuth::Builder do
  provider :github, Rails.configuration.x.github_client_id, Rails.configuration.x.github_client_secret
end
