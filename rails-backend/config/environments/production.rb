require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot. This eager loads most of Rails and
  # your application in memory, allowing both threaded web servers
  # and those relying on copy on write to perform better.
  # Rake tasks automatically ignore this option for performance.
  config.eager_load = true

  # Full error reports are disabled and caching is turned on.
  config.consider_all_requests_local = false

  # Ensures that a master key has been made available in ENV["RAILS_MASTER_KEY"], config/master.key, or an environment
  # key such as config/credentials/production.key. This key is used to decrypt credentials (and other encrypted files).
  # config.require_master_key = true

  # Disable serving static files from `public/`, relying on NGINX/Apache to do so instead.
  # config.public_file_server.enabled = false

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Specifies the header that your server uses for sending files.
  # config.action_dispatch.x_sendfile_header = "X-Sendfile" # for Apache
  # config.action_dispatch.x_sendfile_header = "X-Accel-Redirect" # for NGINX

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :local

  # Mount Action Cable outside main process or domain.
  # config.action_cable.mount_path = nil
  # config.action_cable.url = "wss://example.com/cable"
  # config.action_cable.allowed_request_origins = [ "http://example.com", /http:\/\/example.*/ ]

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  # Can be used together with config.force_ssl for Strict-Transport-Security and secure cookies.
  config.assume_ssl = true

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  # HSTS is off because the app's hostname is shared with services that only speak plain HTTP, and
  # browsers apply HSTS to every port on a host. `false` sends max-age=0, so browsers also forget it.
  config.ssl_options = { hsts: false }

  # Log to STDOUT by default
  config.logger = ActiveSupport::Logger.new(STDOUT)
    .tap  { |logger| logger.formatter = ::Logger::Formatter.new }
    .then { |logger| ActiveSupport::TaggedLogging.new(logger) }

  # Prepend all log lines with the following tags.
  config.log_tags = [ :request_id ]

  # "info" includes generic and useful information about system operation, but avoids logging too much
  # information to avoid inadvertent exposure of personally identifiable information (PII). If you
  # want to log everything, set the level to "debug".
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Use a different cache store in production.
  # config.cache_store = :mem_cache_store

  # Use a real queuing backend for Active Job (and separate queues per environment).
  # config.active_job.queue_adapter = :resque
  # config.active_job.queue_name_prefix = "asobu_production"

  config.action_mailer.perform_caching = false

  # Ignore bad email addresses and do not raise email delivery errors.
  # Set this to true and configure the email server for immediate delivery to raise delivery errors.
  # config.action_mailer.raise_delivery_errors = false

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Enable DNS rebinding protection and other `Host` header attacks.
  # Comma-separated hostnames from ASOBU_HOSTS. An empty list would turn the check off, so refuse to boot.
  config.hosts = ENV.fetch("ASOBU_HOSTS").split(",").map(&:strip).reject(&:empty?)
  raise "ASOBU_HOSTS must list at least one host" if config.hosts.empty?

  games_host = ENV.fetch("ASOBU_GAMES_HOST").strip.downcase
  raise "ASOBU_GAMES_HOST must be one host name" unless games_host.match?(/\A[a-z0-9-]+(\.[a-z0-9-]+)*\z/)
  entries_covering_games_host = [games_host, ".#{games_host}", games_host.sub(/\A[^.]+/, "")]
  raise "ASOBU_HOSTS must not cover ASOBU_GAMES_HOST" if config.hosts.map(&:downcase).intersect?(entries_covering_games_host)
  config.x.login_hosts = config.hosts.dup
  config.hosts << games_host
  config.x.games_host = games_host

  config.x.github_client_id = ENV.fetch("ASOBU_GITHUB_CLIENT_ID").strip
  raise "ASOBU_GITHUB_CLIENT_ID must not be blank" if config.x.github_client_id.empty?
  config.x.github_client_secret = ENV.fetch("ASOBU_GITHUB_CLIENT_SECRET").strip
  raise "ASOBU_GITHUB_CLIENT_SECRET must not be blank" if config.x.github_client_secret.empty?
  config.x.admin = ENV.fetch("ASOBU_ADMIN").strip
  raise "ASOBU_ADMIN must look like github:12345" unless config.x.admin.match?(/\A\w+:\w+\z/)
  config.x.site_origin = ENV.fetch("ASOBU_SITE_ORIGIN").strip
  raise "ASOBU_SITE_ORIGIN must be one origin without a path" unless config.x.site_origin.match?(%r{\Ahttps?://[^\s/?#,]+\z})
  config.x.upload_origin = ENV.fetch("ASOBU_UPLOAD_ORIGIN").strip
  raise "ASOBU_UPLOAD_ORIGIN must be one origin without a path" unless config.x.upload_origin.match?(%r{\Ahttps?://[^\s/?#,]+\z})
  config.x.login_open = ENV["ASOBU_LOGIN_OPEN"] == "true"

  # Skip DNS rebinding protection for the default health check endpoint.
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"
end
