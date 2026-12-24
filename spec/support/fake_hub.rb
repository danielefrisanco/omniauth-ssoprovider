# frozen_string_literal: true

require 'json'
require 'jwt'
require 'openssl'
require 'securerandom'

# Mints the tokens and documents the SSO server (SecureSSOHub) sends, with the
# claims its contract lists, so that the specs stay aligned with it.
class FakeHub
  ISSUER = 'https://hub.test'
  CLIENT_ID = 'client-id'
  SUB = 'b1f3c5d7-sso-id'

  # Generating RSA keys is slow, so the specs share them.
  def self.key(name)
    @keys ||= {}
    @keys[name] ||= OpenSSL::PKey::RSA.new(2048)
  end

  def self.jwk(name)
    JWT::JWK.new(key(name), { kid: name, use: 'sig', alg: 'RS256' }).export
  end

  attr_reader :scopes

  def initialize(scopes: %w[openid profile email], admin: false)
    @scopes = scopes
    @admin = admin
  end

  def jwks(*names)
    names = ['key-1'] if names.empty?
    { keys: names.map { |name| self.class.jwk(name) } }
  end

  def access_token(**claims)
    encode({
             iss: ISSUER, sub: SUB, aud: "#{ISSUER}/api", azp: CLIENT_ID, scope: scopes.join(' '), scopes: scopes,
             jti: SecureRandom.uuid, **times(600), **personal_claims, admin: @admin, **claims
           }, typ: 'at+jwt')
  end

  def id_token(nonce:, key: 'key-1', kid: key, **claims)
    now = Time.now.to_i
    payload = {
      iss: ISSUER, sub: SUB, aud: CLIENT_ID, nonce: nonce, auth_time: now, at_hash: 'at-hash',
      iat: now, exp: now + 600, **personal_claims.slice(:name, :email), **claims
    }
    encode(payload.compact, key: key, kid: kid)
  end

  def token_response(nonce:, **overrides)
    {
      access_token: access_token, token_type: 'Bearer', expires_in: 600, scope: scopes.join(' '),
      refresh_token: ('refresh-token' if scopes.include?('offline_access')),
      id_token: (id_token(nonce: nonce) if scopes.include?('openid')),
      **overrides
    }.compact
  end

  # GET /api/v1/userinfo
  def api_user_info
    { id: SUB, sub: SUB, **personal_claims, roles: @admin ? ['admin'] : [] }
  end

  # GET /oauth/userinfo
  def oidc_user_info
    { sub: SUB, **personal_claims }
  end

  private

  def personal_claims
    claims = {}
    claims[:name] = 'Jane Doe' if scopes.include?('profile')
    claims.merge!(email: 'jane@example.com', email_verified: true) if scopes.include?('email')
    claims
  end

  def times(lifetime)
    now = Time.now.to_i
    { iat: now, nbf: now, exp: now + lifetime }
  end

  def encode(payload, key: 'key-1', kid: key, **header)
    JWT.encode(payload, self.class.key(key), 'RS256', { kid: kid, **header }.compact)
  end
end
