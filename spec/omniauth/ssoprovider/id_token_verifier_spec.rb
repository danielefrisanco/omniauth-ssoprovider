# frozen_string_literal: true

RSpec.describe OmniAuth::SSOProvider::IdTokenVerifier do
  subject(:verifier) do
    described_class.new(issuer: FakeHub::ISSUER, client_id: FakeHub::CLIENT_ID, jwks: ->(_lookup) { hub.jwks })
  end

  let(:hub) { FakeHub.new }
  let(:now) { Time.now.to_i }

  def verify(nonce: 'the-nonce', **token)
    verifier.verify(hub.id_token(nonce: 'the-nonce', **token), nonce: nonce)
  end

  it 'returns the claims' do
    expect(verify).to include('sub' => FakeHub::SUB, 'aud' => FakeHub::CLIENT_ID, 'email' => 'jane@example.com')
  end

  {
    'issued by another server' => { iss: 'https://evil.test' },
    'for another client' => { aud: 'another-client' },
    'for several clients, issued to another one' => { aud: [FakeHub::CLIENT_ID, 'another'], azp: 'another' },
    'with another nonce' => { nonce: 'another-nonce' },
    'without a nonce' => { nonce: nil },
    'without a sub' => { sub: nil },
    'without an iss' => { iss: nil },
    'without an aud' => { aud: nil },
    'without an exp' => { exp: nil },
    'without an iat' => { iat: nil },
    'signed with a key the server does not publish' => { key: 'rogue', kid: 'key-1' },
    'with an unknown kid' => { key: 'rogue' },
    'without a kid' => { kid: nil }
  }.each do |description, token|
    it "refuses an id_token #{description}" do
      claims = { nonce: 'the-nonce', **token }

      expect { verifier.verify(hub.id_token(**claims), nonce: 'the-nonce') }
        .to raise_error(OmniAuth::SSOProvider::InvalidIdToken)
    end
  end

  # The public key is no secret: anyone could sign with it.
  it 'refuses an id_token signed with HMAC and the public key' do
    payload = hub.id_token(nonce: 'the-nonce').split('.')[1]
    signed = "#{[{ alg: 'HS256', kid: 'key-1' }.to_json].pack('m0').tr('+/', '-_').delete('=')}.#{payload}"
    signature = OpenSSL::HMAC.digest('SHA256', FakeHub.key('key-1').public_key.to_pem, signed)
    forged = "#{signed}.#{[signature].pack('m0').tr('+/', '-_').delete('=')}"

    expect { verifier.verify(forged, nonce: 'the-nonce') }
      .to raise_error(OmniAuth::SSOProvider::InvalidIdToken, /algorithm/i)
  end

  it 'refuses an unsigned id_token' do
    unsigned = JWT.encode({ sub: FakeHub::SUB }, nil, 'none')

    expect { verifier.verify(unsigned, nonce: 'the-nonce') }.to raise_error(OmniAuth::SSOProvider::InvalidIdToken)
  end

  ['', 'not a token'].each do |garbage|
    it "refuses #{garbage.inspect}" do
      expect { verifier.verify(garbage, nonce: 'the-nonce') }.to raise_error(OmniAuth::SSOProvider::InvalidIdToken)
    end
  end

  [nil, ''].each do |nonce|
    it "refuses every id_token when the nonce of the sign-in is #{nonce.inspect}" do
      expect { verifier.verify(hub.id_token(nonce: nonce), nonce: nonce) }
        .to raise_error(OmniAuth::SSOProvider::InvalidIdToken, /nonce/)
    end
  end

  it 'accepts several audiences when the id_token was issued to this client' do
    expect { verify(aud: [FakeHub::CLIENT_ID, 'another'], azp: FakeHub::CLIENT_ID) }.not_to raise_error
  end

  it 'allows for clocks that differ by less than a minute' do
    expect { verify(exp: now - 50) }.not_to raise_error
    expect { verify(iat: now + 50) }.not_to raise_error
  end

  it 'refuses an id_token that expired more than a minute ago' do
    expect { verify(exp: now - 70) }.to raise_error(OmniAuth::SSOProvider::InvalidIdToken, /expired/)
  end

  it 'refuses an id_token issued more than a minute in the future' do
    expect { verify(iat: now + 70) }.to raise_error(OmniAuth::SSOProvider::InvalidIdToken, /future/)
  end
end
