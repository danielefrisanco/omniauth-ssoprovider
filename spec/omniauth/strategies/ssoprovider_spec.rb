# frozen_string_literal: true

RSpec.describe OmniAuth::Strategies::SSOProvider do
  subject(:strategy) { described_class.new(nil, FakeHub::CLIENT_ID, 'client-secret', **options) }

  let(:options) { {} }

  it 'has the documented defaults' do
    expect(strategy.options.to_h.transform_keys(&:to_sym)).to include(
      name: :ssoprovider, scope: 'openid profile email', pkce: true, resource: nil, issuer: nil, userinfo: true,
      user_info_url: '/api/v1/userinfo', jwks_url: '/.well-known/jwks.json'
    )
  end

  it 'has the endpoints of the hub as defaults' do
    expect(strategy.client).to have_attributes(
      site: 'https://sso.example.com',
      authorize_url: 'https://sso.example.com/oauth/authorize',
      token_url: 'https://sso.example.com/oauth/token'
    )
  end

  context 'when only the site is configured' do
    let(:options) { { client_options: { site: 'https://hub.test' } } }

    it 'keeps the default endpoints' do
      expect(strategy.client).to have_attributes(
        authorize_url: 'https://hub.test/oauth/authorize', token_url: 'https://hub.test/oauth/token'
      )
    end
  end

  describe 'the authentication scheme at the token endpoint' do
    def scheme(secret, **client_options)
      client = described_class.new(nil, FakeHub::CLIENT_ID, secret, client_options: client_options).client
      client.options[:auth_scheme]
    end

    it 'is HTTP Basic for a confidential client' do
      expect(scheme('client-secret')).to eq(:basic_auth)
    end

    it 'is the request body for a public client' do
      expect([scheme(nil), scheme('')]).to eq(%i[request_body request_body])
    end

    it 'is the configured one, if any' do
      expect(scheme('client-secret', auth_scheme: :request_body)).to eq(:request_body)
      expect(scheme(nil, auth_scheme: :tls_client_auth)).to eq(:tls_client_auth)
    end
  end
end
