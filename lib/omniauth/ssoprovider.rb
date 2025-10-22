# frozen_string_literal: true

# Load the version file
require_relative "ssoprovider/version"
# Load the core strategy class
require_relative "strategies/ssoprovider"

# Add the strategy to OmniAuth's list of available strategies
module OmniAuth
  def self.ssoprovider_strategy
    # Ensure the strategy is registered under the expected name in OmniAuth
    Strategies::SSOProvider
  end
end
