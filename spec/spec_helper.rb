# frozen_string_literal: true

require "bundler/setup"
require "exchange_rates"

# VCR and WebMock configuration
require "vcr"
require "webmock/rspec"

Dir[File.join(__dir__, "support/**/*.rb")].each { |file| require file }

VCR.configure do |c|
  c.cassette_library_dir = "spec/vcr_cassettes"
  c.hook_into :webmock
  c.configure_rspec_metadata!
  c.default_cassette_options = { record: :once }
end

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end
