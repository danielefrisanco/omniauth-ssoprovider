# frozen_string_literal: true

require 'bundler/setup'
require 'rspec'
require 'webmock/rspec'
require 'omniauth'

require 'omniauth-oauth2'
# Require the main entry point for your new gem
require 'omniauth/ssoprovider'

# --- Custom Strategy Testing Helpers (No OmniAuth::Test dependency) ---
module StrategyTestingHelpers
  # A simple, mock Rack application used by the strategy instances.
  def app
    lambda { |env| [200, { 'Content-Type' => 'text/plain' }, ['Hello, world!']] }
  end

  # Helper method to quickly initialize an instance of the strategy
  # with the mock app and optional arguments.
  def strategy(identifier = 'client_id', secret = 'client_secret', options = {})
    # This automatically includes the mock `app` from the method above.
    described_class.new(app, identifier, secret, options)
  end
end
# ---------------------------------------------------------------------

# Configure RSpec
RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
  
  # Include our custom module that defines `app` and `strategy`
  config.include StrategyTestingHelpers

  # Configure OmniAuth to enable the testing features
  OmniAuth.config.test_mode = true
  
  # Clear the OmniAuth setup after each test to prevent pollution (critical for testing)
  config.after(:each) do
    OmniAuth.config.mock_auth[:default] = nil
  end
end
