# frozen_string_literal: true

module OmniAuth
  module SSOProvider
    class Error < StandardError; end

    # The id_token of the token response cannot be trusted. Ends the sign-in as
    # an :invalid_id_token failure.
    class InvalidIdToken < Error; end

    # The userinfo document does not identify the user who signed in. Ends the
    # sign-in as an :invalid_credentials failure.
    class InvalidUserInfo < Error; end
  end
end
