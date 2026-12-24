# frozen_string_literal: true

source 'https://rubygems.org'

gemspec

# CI also runs the suite on the oldest supported version of jwt.
gem 'jwt', ENV.fetch('JWT_VERSION') unless ENV['JWT_VERSION'].to_s.empty?

gem 'rack-session', '~> 2.0'
gem 'rack-test', '~> 2.1'
gem 'rake', '~> 13.0'
gem 'rspec', '~> 3.13'
gem 'webmock', '>= 3.25', '< 7'

group :lint do
  gem 'bundler-audit', '~> 0.9', require: false
  gem 'rubocop', '~> 1.80', require: false
  gem 'rubocop-rake', '~> 0.7', require: false
  gem 'rubocop-rspec', '~> 3.7', require: false
end
