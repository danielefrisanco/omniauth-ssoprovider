# frozen_string_literal: true

require_relative 'lib/omniauth/ssoprovider/version'

Gem::Specification.new do |spec|
  spec.name          = 'omniauth-ssoprovider'
  spec.version       = OmniAuth::SSOProvider::VERSION
  spec.authors       = ['Daniele Frisanco']
  spec.email         = ['daniele.frisanco@gmail.com']

  spec.summary       = 'An OmniAuth strategy for a custom OAuth 2.1 / OpenID Connect SSO server.'
  spec.description   = 'Signs users of any Rack application (Rails, Sinatra, ...) in against a custom SSO server ' \
                       'with OmniAuth: authorization code flow with PKCE, verified id_tokens, resource indicators, ' \
                       'and the access token for calling other services.'
  spec.homepage      = 'https://github.com/danielefrisanco/omniauth-ssoprovider'
  spec.license       = 'MIT'
  spec.required_ruby_version = '>= 3.1'

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata['issue_tracker_uri'] = "#{spec.homepage}/issues"

  # An explicit list: a stray file in the repository never ends up in the gem.
  spec.files = Dir.chdir(__dir__) { Dir['lib/**/*.rb', 'CHANGELOG.md', 'LICENSE.txt', 'README.md'] }
  spec.require_paths = ['lib']

  # The floors keep out releases with known vulnerabilities; see the CHANGELOG
  # entry for 0.2.0 before lowering any of them.
  spec.add_dependency 'jwt', '>= 2.8', '< 4'
  spec.add_dependency 'oauth2', '>= 2.1.0', '< 3'
  spec.add_dependency 'omniauth', '~> 2.4', '>= 2.4.3'
  spec.add_dependency 'omniauth-oauth2', '~> 1.10', '>= 1.10.2'
end
