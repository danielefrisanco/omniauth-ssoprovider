# frozen_string_literal: true

require 'rack/builder'
require 'rack/session'
require 'rack/test'
require_relative 'fake_hub'

# A minimal Rack app that signs in through `provider :ssoprovider`, and the HTTP
# requests of a sign-in. The including group defines `provider_options`.
module ClientApp
  include Rack::Test::Methods

  ORIGIN = 'https://client.test'
  CALLBACK_URL = "#{ORIGIN}/auth/ssoprovider/callback".freeze
  TOKEN_URL = "#{FakeHub::ISSUER}/oauth/token".freeze
  JWKS_URL = "#{FakeHub::ISSUER}/.well-known/jwks.json".freeze
  API_USER_INFO_URL = "#{FakeHub::ISSUER}/api/v1/userinfo".freeze
  OIDC_USER_INFO_URL = "#{FakeHub::ISSUER}/oauth/userinfo".freeze

  attr_reader :auth, :authorization, :authorization_url

  def app
    @app ||= build_app(client_secret, client_options: { site: FakeHub::ISSUER }, **provider_options)
  end

  def client_secret
    'client-secret'
  end

  def provider_options
    {}
  end

  # The parameters of the redirect to the authorization endpoint.
  def start_sign_in
    post "#{ORIGIN}/auth/ssoprovider"
    @authorization_url = URI(last_response.location)
    @authorization = URI.decode_www_form(@authorization_url.query).to_h
  end

  def finish_sign_in(params = { code: 'the-code', state: authorization['state'] })
    get CALLBACK_URL, params
  end

  # The type of the failure the app was redirected with, nil after a success.
  def failure
    location = last_response.location
    URI.decode_www_form(URI(location).query).to_h['message'] if location
  end

  def stub_json(verb, url, body, status: 200)
    stub_request(verb, url)
      .to_return(status: status, body: JSON.generate(body), headers: { 'Content-Type' => 'application/json' })
  end

  # Starts a sign-in and stubs what the hub answers to the rest of it.
  def sign_in(hub, **token_overrides)
    start_sign_in
    stub_json(:post, TOKEN_URL, hub.token_response(nonce: authorization['nonce'], **token_overrides))
    stub_json(:get, JWKS_URL, hub.jwks)
    stub_json(:get, API_USER_INFO_URL, hub.api_user_info)
    stub_json(:get, OIDC_USER_INFO_URL, hub.oidc_user_info)
    yield if block_given?
    finish_sign_in
  end

  private

  def build_app(secret, **options)
    example = self
    Rack::Builder.app do
      use Rack::Session::Cookie, secret: 'x' * 64
      use(OmniAuth::Builder) { provider :ssoprovider, FakeHub::CLIENT_ID, secret, **options }
      run(lambda do |env|
        example.instance_variable_set(:@auth, env['omniauth.auth'])
        [200, { 'content-type' => 'text/plain' }, ['signed in']]
      end)
    end
  end
end
