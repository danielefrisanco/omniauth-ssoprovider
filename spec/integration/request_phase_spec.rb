# frozen_string_literal: true

RSpec.describe 'The redirect to the authorization endpoint' do
  include ClientApp

  let(:provider_options) { {} }

  before { start_sign_in }

  it 'goes to the authorization endpoint of the site' do
    expect(authorization_url.to_s).to start_with('https://hub.test/oauth/authorize?')
  end

  it 'sends what the hub requires' do
    expect(authorization).to include(
      'response_type' => 'code', 'client_id' => 'client-id', 'redirect_uri' => ClientApp::CALLBACK_URL,
      'scope' => 'openid profile email', 'resource' => 'https://hub.test/api'
    )
  end

  it 'sends an S256 code challenge' do
    expect(authorization).to include('code_challenge' => /\A[\w-]{43}\z/, 'code_challenge_method' => 'S256')
  end

  it 'sends a new state and nonce each time' do
    values = authorization.values_at('state', 'nonce')
    start_sign_in
    values += authorization.values_at('state', 'nonce')

    expect(values).to all(match(/\A[\w-]{22,}\z/))
    expect(values.uniq).to eq(values)
  end

  context 'when PKCE is turned off' do
    let(:provider_options) { { pkce: false } }

    it 'sends no code challenge' do
      expect(authorization.keys).not_to include('code_challenge', 'code_challenge_method')
    end
  end

  context 'with a scope' do
    let(:provider_options) { { scope: 'openid offline_access' } }

    it 'sends that scope' do
      expect(authorization['scope']).to eq('openid offline_access')
    end
  end

  describe 'the resource' do
    {
      'is the API of the hub when its userinfo URL is absolute' =>
        [{ user_info_url: 'https://hub.test/api/v1/userinfo' }, 'https://hub.test/api'],
      'has no double slash when the site ends with one' =>
        [{ client_options: { site: 'https://hub.test/' } }, 'https://hub.test/api'],
      'is not sent for another userinfo endpoint' => [{ user_info_url: '/oauth/userinfo' }, nil],
      'is not sent for the same path of another server' =>
        [{ user_info_url: 'https://other.test/api/v1/userinfo' }, nil],
      'is the configured one' => [{ resource: 'https://billing.test' }, 'https://billing.test'],
      'is not sent when it is false' => [{ resource: false }, nil],
      # How apps had to set it with 0.1.x.
      'is the one in authorize_params, if any' =>
        [{ authorize_params: { resource: 'https://billing.test' } }, 'https://billing.test']
    }.each do |description, (options, resource)|
      context "with #{options}" do
        let(:provider_options) { options }

        it(description) { expect(authorization['resource']).to eq(resource) }
      end
    end
  end
end
