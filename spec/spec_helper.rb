require "bundler/setup"
require "vix_verify_green_id"
require "active_support/core_ext/hash/conversions"
# Stubs HTTP for the whole suite. The gem talks to a paid identity verification
# service, so no spec may ever make a real request.
require "webmock/rspec"
require 'shoulda/matchers'
require 'pry'
Bundler.setup

ActiveRecord::Base.establish_connection(
    :adapter => 'sqlite3',
    :database => ':memory:'
)
require 'schema'

# Any request that isn't stubbed raises WebMock::NetConnectNotAllowedError instead of
# being sent. Localhost is blocked too. Once VCR is loaded it takes over this decision
# (see spec/support/vcr.rb); this still applies whenever VCR is turned off.
WebMock.disable_net_connect!

Dir[File.join(__dir__, "support", "**", "*.rb")].sort.each { |file| require file }
ActiveRecord.use_yaml_unsafe_load = true

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!
  config.run_all_when_everything_filtered = true
  config.filter_run :focus
  config.order = 'random'
  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end
