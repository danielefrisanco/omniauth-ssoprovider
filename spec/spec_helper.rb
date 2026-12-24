# frozen_string_literal: true

# OmniAuth's failure endpoint raises in development, which is what no RACK_ENV means to some tools.
ENV['RACK_ENV'] = 'test'

require 'bundler/setup'
require 'webmock/rspec'
require 'omniauth-ssoprovider'

Dir[File.join(__dir__, 'support', '*.rb')].each { |file| require file }

RSpec.configure do |config|
  config.example_status_persistence_file_path = '.rspec_status'
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed

  config.expect_with(:rspec) { |expectations| expectations.syntax = :expect }
  config.mock_with(:rspec) { |mocks| mocks.verify_partial_doubles = true }

  config.before do
    OmniAuth.config.logger = Logger.new(nil)
    OmniAuth.config.allowed_hosts = ['client.test']
    # The request phase of the specs is a plain POST without a CSRF token.
    OmniAuth.config.request_validation_phase = nil
    OmniAuth::Strategies::SSOProvider.const_get(:JWKS_CACHE, false).clear
  end
end
