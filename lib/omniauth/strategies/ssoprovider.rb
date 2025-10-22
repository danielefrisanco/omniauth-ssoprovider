# frozen_string_literal: true

require 'omniauth-oauth2'

module OmniAuth
  module Strategies
    # OmniAuth Strategy for a generic SSO Provider using OAuth 2.0.
    # This class handles the standard OAuth flow:
    # 1. Redirect to the authorization endpoint.
    # 2. Exchange the authorization code for an access token.
    # 3. Fetch user information (the "info" hash) using the access token.
    class SSOProvider < OmniAuth::Strategies::OAuth2
      # The default strategy name for usage (e.g., /auth/sso_provider)
      option :name, :ssoprovider

      # Options for the OAuth 2.0 client
      # The URLs must be configured by the user during initialization
      option :client_options, {
        site:          'https://sso.example.com', # Base URL of the SSO Provider
        authorize_url: '/oauth/authorize',        # Path for authorization code request
        token_url:     '/oauth/token'             # Path for token exchange
      }

      # Options to customize the 'info' hash extraction from the raw user data
      option :user_info_url, '/api/v1/userinfo' # Default endpoint to fetch user data

      # --- Override required OmniAuth methods ---

      # The 'uid' is the unique identifier for the user in the SSO system.
      # OmniAuth requires this method to be implemented.
      uid { raw_info['id'].to_s }

      # The 'info' hash provides normalized user data (name, email, etc.).
      # OmniAuth requires this method to be implemented.
      info do
        {
          name: raw_info['name'],
          email: raw_info['email'],
          # Add more claims here (e.g., 'nickname', 'first_name', 'last_name')
        }
      end

      # The 'extra' hash is used to pass raw provider data, including the JWT payload.
      # This is crucial for passing the access token (JWT) to the consuming application.
      extra do
        {
          'raw_info' => raw_info,
          # The access token is the verified JWT you'll use in the other gem
          'access_token' => access_token.token 
        }
      end

      # --- Custom method to fetch user information ---

      # This method is called after the token exchange is successful.
      # It uses the access token to call the SSO's user info API.
      def raw_info
        @raw_info ||= access_token.get(options.user_info_url).parsed || {}
      rescue ::OAuth2::Error => e
        # Raise an error if fetching user info fails (e.g., expired token, 401 response)
        raise e
      end
    end
  end
end
