# frozen_string_literal: true

RSpec.describe 'The callback' do
  include ClientApp

  let(:hub) { FakeHub.new }
  let(:provider_options) { {} }

  describe 'the auth hash' do
    it 'identifies the user' do
      sign_in(hub)

      expect(auth).to have_attributes(provider: :ssoprovider, uid: FakeHub::SUB)
      expect(auth.info).to have_attributes(name: 'Jane Doe', email: 'jane@example.com')
      expect(auth.info.nickname).to be_nil
    end

    it 'has the userinfo document and what is known about the user in extra' do
      sign_in(hub)

      expect(auth.extra.raw_info.to_h).to eq(JSON.parse(hub.api_user_info.to_json))
      expect(auth.extra).to have_attributes(roles: [], email_verified: true, scope: %w[openid profile email])
      expect(auth.extra.id_token).to include('sub' => FakeHub::SUB, 'aud' => FakeHub::CLIENT_ID)
    end

    it 'has the access token and its expiry' do
      sign_in(hub)

      claims, = JWT.decode(auth.extra.access_token, FakeHub.key('key-1').public_key, true, algorithm: 'RS256')
      expect(claims).to include('aud' => 'https://hub.test/api', 'sub' => FakeHub::SUB)
      expect(auth.extra.expires_at).to be_an(Integer).and be_within(5).of(Time.now.to_i + 600)
      expect(auth.credentials).to have_attributes(token: auth.extra.access_token, expires: true)
    end

    it 'has no refresh token unless offline_access was granted' do
      sign_in(hub)
      expect(auth.extra).not_to have_key('refresh_token')

      sign_in(FakeHub.new(scopes: %w[openid offline_access]))
      expect(auth.extra.refresh_token).to eq('refresh-token')
    end

    it 'has the roles of an admin' do
      sign_in(FakeHub.new(admin: true))

      expect(auth.extra.roles).to eq(['admin'])
    end

    it 'tells a scope that was not granted from an empty value' do
      sign_in(FakeHub.new(scopes: %w[openid]))

      expect(auth.info).to have_attributes(name: nil, email: nil)
      expect(auth.extra.scope).to eq(%w[openid])
      expect(auth.extra).not_to have_key('email_verified')
    end

    it 'has no scope when the server did not send it' do
      sign_in(hub, scope: nil)

      expect(auth.extra).not_to have_key('scope')
    end
  end

  describe 'the token request' do
    def token_request(&block)
      a_request(:post, ClientApp::TOKEN_URL).with(&block)
    end

    def form(request)
      URI.decode_www_form(request.body).to_h
    end

    it 'sends the redirect_uri of the authorization request' do
      sign_in(hub)

      expect(token_request { |request| form(request)['redirect_uri'] == authorization['redirect_uri'] })
        .to have_been_made.once
    end

    it 'sends the verifier of the code challenge' do
      sign_in(hub)

      expect(token_request do |request|
        digest = OpenSSL::Digest::SHA256.digest(form(request)['code_verifier'])
        [digest].pack('m0').tr('+/', '-_').delete('=') == authorization['code_challenge']
      end).to have_been_made.once
    end

    it 'authenticates a confidential client with HTTP Basic only' do
      sign_in(hub)

      expect(a_request(:post, ClientApp::TOKEN_URL).with(basic_auth: %w[client-id client-secret]) do |request|
        !form(request).key?('client_secret')
      end).to have_been_made.once
    end

    [nil, ''].each do |secret|
      context "with #{secret.inspect} as the client secret" do
        let(:client_secret) { secret }

        it 'sends the client_id only' do
          sign_in(hub)

          expect(token_request do |request|
            form(request)['client_id'] == 'client-id' && !form(request).key?('client_secret') &&
              !request.headers.key?('Authorization')
          end).to have_been_made.once
          expect(auth.uid).to eq(FakeHub::SUB)
        end
      end
    end
  end

  describe 'the id_token' do
    {
      'signed with another key' => { key: 'rogue', kid: 'key-1' },
      'with another nonce' => { nonce: 'another-nonce' },
      'for another client' => { aud: 'another-client' },
      'issued by another server' => { iss: 'https://evil.test' },
      'that has expired' => { exp: 1 }
    }.each do |description, claims|
      it "ends the sign-in when it is one #{description}" do
        sign_in(hub) do
          id_token = hub.id_token(nonce: authorization['nonce'], **claims)
          stub_json(:post, ClientApp::TOKEN_URL, hub.token_response(nonce: nil, id_token: id_token))
        end

        expect(failure).to eq('invalid_id_token')
        expect(auth).to be_nil
      end
    end

    it 'ends the sign-in when it is empty' do
      sign_in(hub, id_token: '')

      expect(failure).to eq('invalid_id_token')
    end

    it 'is accepted for each of several sign-ins in progress' do
      first = start_sign_in
      start_sign_in
      stub_json(:post, ClientApp::TOKEN_URL, hub.token_response(nonce: first['nonce']))
      stub_json(:get, ClientApp::JWKS_URL, hub.jwks)
      stub_json(:get, ClientApp::API_USER_INFO_URL, hub.api_user_info)
      finish_sign_in(code: 'the-code', state: first['state'])

      expect(auth.uid).to eq(FakeHub::SUB)
    end

    it 'does not make the session grow with each abandoned sign-in' do
      10.times { start_sign_in }

      expect(last_request.env['rack.session'][OmniAuth::Strategies::SSOProvider::NONCES_SESSION_KEY].size).to eq(3)
    end

    it 'cannot be used again with the same state' do
      sign_in(hub)
      finish_sign_in

      expect(failure).to eq('csrf_detected')
      expect(last_request.env['rack.session'][OmniAuth::Strategies::SSOProvider::NONCES_SESSION_KEY]).to be_empty
    end

    context 'with an issuer' do
      let(:provider_options) { { issuer: 'https://issuer.test/' } }

      it 'must come from it' do
        sign_in(hub)
        expect(failure).to eq('invalid_id_token')

        sign_in(hub) do
          id_token = hub.id_token(nonce: authorization['nonce'], iss: 'https://issuer.test/')
          stub_json(:post, ClientApp::TOKEN_URL, hub.token_response(nonce: nil, id_token: id_token))
        end
        expect(auth.uid).to eq(FakeHub::SUB)
      end
    end

    context 'when the site ends with a slash' do
      let(:provider_options) { { client_options: { site: 'https://hub.test/' } } }

      it 'may have the issuer without it' do
        sign_in(hub)

        expect(auth.uid).to eq(FakeHub::SUB)
      end
    end

    context 'when the server does not return the state' do
      let(:provider_options) { { provider_ignores_state: true } }

      it 'must have the nonce of the latest sign-in' do
        sign_in(hub) { allow(self).to receive(:finish_sign_in) }
        get ClientApp::CALLBACK_URL, code: 'the-code'

        expect(auth.uid).to eq(FakeHub::SUB)
      end
    end
  end

  describe 'the signing keys' do
    it 'are requested once for several sign-ins' do
      2.times { sign_in(hub) }

      expect(a_request(:get, ClientApp::JWKS_URL)).to have_been_made.once
    end

    it 'are requested again when the id_token has a new kid' do
      sign_in(hub)
      sign_in(hub) do
        id_token = hub.id_token(nonce: authorization['nonce'], key: 'key-2')
        stub_json(:post, ClientApp::TOKEN_URL, hub.token_response(nonce: nil, id_token: id_token))
        stub_json(:get, ClientApp::JWKS_URL, hub.jwks('key-1', 'key-2'))
      end

      expect(failure).to be_nil
      expect(a_request(:get, ClientApp::JWKS_URL)).to have_been_made.twice
    end

    it 'may be published next to other kinds of keys' do
      sign_in(hub) do
        others = [{ kty: 'OKP', crv: 'Ed25519', kid: 'other', x: 'x' }, { kty: 'unknown', kid: 'key-1' }]
        stub_json(:get, ClientApp::JWKS_URL, { keys: others + hub.jwks[:keys] })
      end

      expect(failure).to be_nil
    end

    it 'are not taken from encryption keys' do
      sign_in(hub) do
        stub_json(:get, ClientApp::JWKS_URL, { keys: hub.jwks[:keys].map { |key| key.merge(use: 'enc') } })
      end

      expect(failure).to eq('invalid_id_token')
    end

    {
      'the server fails' => { status: 500 },
      'they are not JSON' => { body: '<html>' },
      'they are not a JSON object' => { body: '[]' },
      'there are none' => { body: '{"keys":null}' }
    }.each do |description, response|
      it "end the sign-in when #{description}" do
        sign_in(hub) { stub_request(:get, ClientApp::JWKS_URL).to_return(**response) }

        expect(failure).to eq('invalid_id_token')
      end
    end

    it 'end the sign-in with a timeout when the server does not answer' do
      sign_in(hub) { stub_request(:get, ClientApp::JWKS_URL).to_timeout }

      expect(failure).to eq('timeout')
    end

    context 'with a jwks_url' do
      let(:provider_options) { { jwks_url: 'https://keys.test/jwks' } }

      it 'come from it' do
        sign_in(hub) { stub_json(:get, 'https://keys.test/jwks', hub.jwks) }

        expect(auth.uid).to eq(FakeHub::SUB)
        expect(a_request(:get, ClientApp::JWKS_URL)).not_to have_been_made
      end
    end
  end

  describe 'the userinfo document' do
    it 'ends the sign-in when the server refuses the access token' do
      sign_in(hub) { stub_json(:get, ClientApp::API_USER_INFO_URL, { error: 'invalid_token' }, status: 401) }

      expect(failure).to eq('invalid_credentials')
    end

    it 'ends the sign-in when it is about another user than the id_token' do
      sign_in(hub) { stub_json(:get, ClientApp::API_USER_INFO_URL, hub.api_user_info.merge(sub: 'another')) }

      expect(failure).to eq('invalid_credentials')
    end

    it 'ends the sign-in when it is not a JSON object' do
      sign_in(hub) { stub_request(:get, ClientApp::API_USER_INFO_URL).to_return(body: 'hello') }

      expect(failure).to eq('invalid_credentials')
    end

    context 'without an id_token' do
      let(:hub) { FakeHub.new(scopes: %w[profile email]) }

      it 'is enough to sign in' do
        sign_in(hub)

        expect(auth.uid).to eq(FakeHub::SUB)
        expect(auth.extra).not_to have_key('id_token')
      end

      it 'provides the uid from sub, or else from id' do
        sign_in(hub) { stub_json(:get, ClientApp::API_USER_INFO_URL, { id: 1, sub: 'the-sub' }) }
        expect(auth.uid).to eq('the-sub')

        sign_in(hub) { stub_json(:get, ClientApp::API_USER_INFO_URL, { id: 12_345 }) }
        expect(auth.uid).to eq('12345')
      end

      it 'ends the sign-in when it has neither' do
        sign_in(hub) { stub_json(:get, ClientApp::API_USER_INFO_URL, { sub: '', name: 'Jane Doe' }) }

        expect(failure).to eq('invalid_credentials')
      end
    end

    context 'when it is the OpenID Connect one' do
      let(:hub) { FakeHub.new(admin: true) }
      let(:provider_options) { { user_info_url: '/oauth/userinfo' } }

      it 'says nothing about roles, so extra does not either' do
        sign_in(hub)

        expect(auth).to have_attributes(uid: FakeHub::SUB)
        expect(auth.extra).to have_attributes(email_verified: true)
        expect(auth.extra).not_to have_key('roles')
      end
    end
  end

  context 'with userinfo: false' do
    let(:provider_options) { { userinfo: false } }

    it 'takes the user from the id_token, without a userinfo request' do
      sign_in(hub)

      expect(auth).to have_attributes(uid: FakeHub::SUB, info: hub.oidc_user_info.slice(:name, :email))
      expect(auth.extra.raw_info).to eq(auth.extra.id_token)
      expect(a_request(:get, ClientApp::API_USER_INFO_URL)).not_to have_been_made
    end

    it 'knows whether the email is verified' do
      sign_in(hub)

      expect(auth.extra.email_verified).to be(true)
    end

    it 'does not claim to know the roles' do
      sign_in(FakeHub.new(admin: true))

      expect(auth.extra).not_to have_key('roles')
    end

    it 'still makes the request when there is no id_token' do
      sign_in(FakeHub.new(scopes: %w[profile]))

      expect(auth.info.name).to eq('Jane Doe')
    end
  end

  describe 'an error' do
    before { start_sign_in }

    # What the hub sends back to the redirect_uri.
    %w[access_denied invalid_scope invalid_request invalid_target unsupported_response_type].each do |error|
      it "fails with #{error} when the server sent it" do
        finish_sign_in(error: error, error_description: 'Why.', state: authorization['state'])

        expect(failure).to eq(error)
        expect(last_request.env).to include('omniauth.error.type' => error.to_sym)
        expect(last_request.env['omniauth.error'].message).to include(error, 'Why.')
      end
    end

    it 'fails with csrf_detected when the state was tampered with' do
      finish_sign_in(code: 'the-code', state: "#{authorization['state']}x")

      expect(failure).to eq('csrf_detected')
      expect(a_request(:post, ClientApp::TOKEN_URL)).not_to have_been_made
    end

    it 'fails with invalid_credentials when the server refuses the code' do
      stub_json(:post, ClientApp::TOKEN_URL, { error: 'invalid_grant' }, status: 400)
      finish_sign_in

      expect(failure).to eq('invalid_credentials')
    end

    it 'fails with timeout when the server does not answer' do
      stub_request(:post, ClientApp::TOKEN_URL).to_timeout
      finish_sign_in

      expect(failure).to eq('timeout')
    end
  end
end
