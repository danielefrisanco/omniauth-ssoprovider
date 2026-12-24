# frozen_string_literal: true

require 'jwt'
require 'rack/utils'
require_relative 'errors'

module OmniAuth
  module SSOProvider
    # Validates an id_token as OpenID Connect Core 1.0, section 3.1.3.7, asks of
    # a client.
    class IdTokenVerifier
      ALGORITHM = 'RS256'
      LEEWAY = 60 # seconds the two clocks may differ
      REQUIRED_CLAIMS = %w[iss sub aud exp iat].freeze

      # jwks is a callable as JWT.decode takes it: it gets a Hash, with
      # :kid_not_found set when the keys it returned before lack the token's kid.
      def initialize(issuer:, client_id:, jwks:)
        @issuer = issuer
        @client_id = client_id
        @jwks = jwks
      end

      # The claims of the id_token. Raises InvalidIdToken unless all of them hold.
      def verify(id_token, nonce:)
        claims, = JWT.decode(id_token, nil, true, decode_options)
        verify_issued_at(claims['iat'])
        verify_authorized_party(claims['azp'])
        verify_nonce(claims['nonce'], nonce)
        claims
      rescue JWT::DecodeError => e
        raise InvalidIdToken, e.message
      end

      private

      def decode_options
        {
          algorithms: [ALGORITHM], jwks: @jwks, leeway: LEEWAY, required_claims: REQUIRED_CLAIMS,
          iss: @issuer, verify_iss: true, aud: @client_id, verify_aud: true
        }
      end

      # Not left to JWT.decode: its iat check has no leeway in jwt 2.
      def verify_issued_at(issued_at)
        return if issued_at.is_a?(Numeric) && issued_at <= Time.now.to_i + LEEWAY

        raise InvalidIdToken, 'The id_token was issued in the future'
      end

      def verify_authorized_party(authorized_party)
        return if authorized_party.nil? || authorized_party == @client_id

        raise InvalidIdToken, 'The id_token was issued to another client'
      end

      def verify_nonce(actual, expected)
        return if !expected.to_s.empty? && Rack::Utils.secure_compare(actual.to_s, expected)

        raise InvalidIdToken, 'The id_token does not belong to this sign-in: its nonce does not match'
      end
    end
  end
end
