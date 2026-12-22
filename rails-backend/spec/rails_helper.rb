require "spec_helper"
# Assigned, not ||=, because the dev container sets RAILS_ENV=development.
ENV["RAILS_ENV"] = "test"
require_relative "../config/environment"
abort("RSpec must run in the test environment, not #{Rails.env}") unless Rails.env.test?
require "rspec/rails"
# Keeps the coverage figure independent of CI, which toggles eager loading in config/environments/test.rb.
Rails.application.eager_load!

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  config.use_transactional_fixtures = true
  config.filter_rails_from_backtrace!
end
