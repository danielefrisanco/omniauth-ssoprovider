# frozen_string_literal: true

require_relative "lib/omniauth/ssoprovider/version"

Gem::Specification.new do |spec|
  spec.name          = "omniauth-ssoprovider"
  spec.version       = OmniAuth::SSOProvider::VERSION
  spec.authors       = ["Daniele Frisanco"]
  spec.email         = ["daniele.frisanco@gmail.com"]

  spec.summary       = "An OmniAuth strategy for integrating with a generic OAuth 2.0 based SSO provider."
  spec.description   = "Simplifies the integration of a custom, standards-compliant SSO service into any Rack-based application (like Rails or Sinatra) using the OmniAuth framework."
  spec.homepage      = "https://github.com/danielefrisanco/omniauth-ssoprovider"
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 2.7.0", "< 4.0.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/CHANGELOG.md"
  spec.metadata["issue_tracker_uri"] = "#{spec.homepage}/issues"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    `git ls-files -z`.split("\x0").reject do |f|
      # Exclude the gemspec itself, test directories, vendor/bundle, build packages (pkg),
      # and development config files (starting with '.') or Gemfiles.
      (f == __FILE__) || f.match(%r{^(test|spec|features|vendor|pkg)/|^\.|^Gemfile})
    end
  end

  spec.bindir        = "exe"
  spec.executables   = spec.files.grep(%r{^exe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  # Core dependencies
  spec.add_dependency "omniauth", "~> 2.1"
  spec.add_dependency "omniauth-oauth2", "~> 1.8"

  # Development dependencies
  spec.add_development_dependency "bundler", "~> 2.0"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "rspec", "~> 3.10"
  spec.add_development_dependency "webmock", "~> 3.0"
  spec.add_development_dependency "omniauth-test", "~> 0.0.11"
end
