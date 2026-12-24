# frozen_string_literal: true

require 'json'
require 'omniauth-oauth2'
require 'securerandom'
require_relative '../ssoprovider/errors'
require_relative '../ssoprovider/id_token_verifier'
require_relative '../ssoprovider/jwks_cache'

module OmniAuth
  module Strategies
    # Signs users in against a custom OAuth 2.1 / OpenID Connect SSO server:
    # authorization code flow with PKCE, id_token verification, and a userinfo
    # request with the access token.
    class SSOProvider < OmniAuth::Strategies::OAuth2
      # The userinfo endpoint of the server's own API. It only accepts access
      # tokens issued for that API; see #resource.
      API_USER_INFO_PATH = '/api/v1/userinfo'

      NONCES_SESSION_KEY = 'omniauth.ssoprovider.nonces'
      MAX_STORED_NONCES = 3

      JWKS_CACHE = OmniAuth::SSOProvider::JwksCache.new
      private_constant :JWKS_CACHE

      option :name, :ssoprovider

      option :client_options, {
        site: 'https://sso.example.com',
        authorize_url: '/oauth/authorize',
        token_url: '/oauth/token'
      }

      option :scope, 'openid profile email'
      option :pkce, true

      # The API the access token is for (RFC 8707). nil picks the server's own
      # API if user_info_url is part of it; false never sends the parameter.
      option :resource, nil

      # The iss claim id_tokens must have. nil means the site.
      option :issuer, nil
      option :jwks_url, '/.well-known/jwks.json'

      option :user_info_url, API_USER_INFO_PATH

      # false takes the user's data from the id_token, without a request to
      # user_info_url. If the server sent no id_token, the request is made.
      option :userinfo, true

      uid { user_id }

      info do
        {
          name: raw_info['name'],
          email: raw_info['email']
        }
      end

      # A key is left out if the server did not send its value. In particular, no
      # 'roles' means that they are unknown, and an empty Array that there are none.
      extra do
        {
          'raw_info' => raw_info,
          'access_token' => access_token.token,
          'refresh_token' => access_token.refresh_token,
          'expires_at' => access_token.expires_at,
          'scope' => granted_scopes,
          'id_token' => @id_token_claims,
          'roles' => (Array(raw_info['roles']) unless raw_info['roles'].nil?),
          'email_verified' => raw_info['email_verified']
        }.compact
      end

      # A client without a secret is a public one. It must send its client_id
      # only, but oauth2 would send a Basic header with an empty password.
      def client
        options.client_secret = nil if options.client_secret.to_s.empty?
        super.tap do |client|
          public_client = client.secret.nil? && client.options[:auth_scheme].to_s == 'basic_auth'
          client.options[:auth_scheme] = :request_body if public_client
        end
      end

      def authorize_params
        super.tap do |params|
          params[:resource] ||= resource if resource
          params[:nonce] = store_nonce(params[:state].to_s)
        end
      end

      def callback_phase
        # Take the nonce first, so that it is used up even if the callback fails.
        @nonce = take_nonce(request.params['state'].to_s)
        super
      rescue OmniAuth::SSOProvider::InvalidIdToken => e
        fail!(:invalid_id_token, e)
      rescue OmniAuth::SSOProvider::InvalidUserInfo => e
        fail!(:invalid_credentials, e)
      end

      # What the server says about the user: the userinfo document or, with
      # userinfo: false, the claims of the id_token.
      def raw_info
        @raw_info ||= @id_token_claims && !options.userinfo ? @id_token_claims : fetch_user_info
      end

      protected

      def build_access_token
        super.tap do |token|
          id_token = token && token['id_token']
          @id_token_claims = id_token_verifier.verify(id_token, nonce: @nonce) if id_token
        end
      end

      private

      def site
        options.client_options.site.to_s.chomp('/')
      end

      def resource
        return options.resource unless options.resource.nil?

        "#{site}/api" if [API_USER_INFO_PATH, "#{site}#{API_USER_INFO_PATH}"].include?(options.user_info_url)
      end

      def user_id
        ids = [@id_token_claims&.fetch('sub'), raw_info['sub'], raw_info['id']].map(&:to_s)
        # An app that looks users up by an empty uid would mix up their accounts.
        ids.find { |id| !id.empty? } ||
          raise(OmniAuth::SSOProvider::InvalidUserInfo, 'The userinfo document has neither a sub nor an id')
      end

      def granted_scopes
        scope = access_token['scope']
        scope.is_a?(String) ? scope.split : scope
      end

      def fetch_user_info
        document = access_token.get(options.user_info_url).parsed
        unless document.is_a?(Hash)
          raise OmniAuth::SSOProvider::InvalidUserInfo, 'The userinfo response is not a JSON object'
        end

        verify_same_user(document['sub'])
        document
      end

      # OpenID Connect Core 1.0, section 5.3.2.
      def verify_same_user(sub)
        return if @id_token_claims.nil? || sub.nil? || sub.to_s == @id_token_claims['sub'].to_s

        raise OmniAuth::SSOProvider::InvalidUserInfo, 'The userinfo document is about another user than the id_token'
      end

      def id_token_verifier
        OmniAuth::SSOProvider::IdTokenVerifier.new(
          issuer: options.issuer || site,
          client_id: options.client_id,
          jwks: ->(lookup) { signing_keys(refresh: lookup[:kid_not_found]) }
        )
      end

      def signing_keys(refresh:)
        url = client.connection.build_url(options.jwks_url).to_s
        JWKS_CACHE.fetch(url, refresh: refresh) { download_signing_keys(url) }
      end

      # Only the RSA signature keys: the set may have others, which jwt might
      # not be able to load.
      def download_signing_keys(url)
        document = JSON.parse(client.request(:get, url).body, symbolize_names: true)
        keys = document.is_a?(Hash) ? Array(document[:keys]).grep(Hash) : []
        { keys: keys.select { |key| key[:kty] == 'RSA' && [nil, 'sig'].include?(key[:use]) } }
      rescue ::OAuth2::Error, JSON::ParserError => e
        raise OmniAuth::SSOProvider::InvalidIdToken, "Cannot load the signing keys from #{url}: #{e.message}"
      end

      # One nonce per state, because several sign-ins can be in progress at once,
      # for example in several tabs. Only the latest are kept: the session may be
      # a 4 KB cookie.
      def store_nonce(state)
        nonce = SecureRandom.urlsafe_base64(16)
        nonces = stored_nonces.except(state).merge(state => nonce)
        session[NONCES_SESSION_KEY] = nonces.to_a.last(MAX_STORED_NONCES).to_h
        nonce
      end

      def take_nonce(state)
        nonces = stored_nonces
        state = nonces.keys.last if options.provider_ignores_state && !nonces.key?(state)
        nonce = nonces.delete(state)
        session[NONCES_SESSION_KEY] = nonces if nonce
        nonce
      end

      # A copy: a session only notices a change when its key is assigned.
      def stored_nonces
        session[NONCES_SESSION_KEY].to_h.dup
      end
    end
  end
end

# So that `provider :ssoprovider` finds the class. Registered here, next to it,
# because apps may require this file directly, as the README of 0.1.x said to.
OmniAuth.config.add_camelization 'ssoprovider', 'SSOProvider'
