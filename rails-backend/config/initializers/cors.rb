# Be sure to restart your server when you modify this file.

# Avoid CORS issues when API is called from the frontend app.
# Handle Cross-Origin Resource Sharing (CORS) in order to accept cross-origin Ajax requests.

# Read more: https://github.com/cyu/rack-cors

# Rails.application.config.middleware.insert_before 0, Rack::Cors do
#   allow do
#     origins "example.com"
#
#     resource "*",
#       headers: :any,
#       methods: [:get, :post, :put, :patch, :delete, :options, :head]
#   end
# end

 Rails.application.config.middleware.insert_before 0, Rack::Cors do
   allow do
     # Comma-separated list of exact origins from ASOBU_CORS_ORIGINS, e.g. 'localhost:5173,https://app.example.com'.
     # An entry without a scheme matches http and https; subdomains and other ports never match.
     # Unset or empty allows no origins.
     origins ENV.fetch('ASOBU_CORS_ORIGINS', '').split(',').map(&:strip)

     resource '/api/v1/*',
       headers: :any,
       methods: [:get, :post, :put, :patch, :delete, :options, :head],
       credentials: true # <- need this to enable auth
   end
 end
