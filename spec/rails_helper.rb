require "spec_helper"
# Always the test environment, even if RAILS_ENV is set in the shell.
ENV["RAILS_ENV"] = "test"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  # Start from empty tables, whatever an earlier run or `db:seed` left behind.
  config.before(:suite) { ActiveRecord::Base.connection.truncate_tables(*ActiveRecord::Base.connection.tables - %w[schema_migrations ar_internal_metadata]) }
  config.include FactoryBot::Syntax::Methods
  config.include ActiveSupport::Testing::TimeHelpers
  config.before { Rails.cache.clear }
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
end
