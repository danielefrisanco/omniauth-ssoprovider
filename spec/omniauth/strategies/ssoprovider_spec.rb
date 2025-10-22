# frozen_string_literal: true

require 'spec_helper' 
require 'omniauth/strategies/ssoprovider'
require 'webmock/rspec' 
require 'securerandom' 

# Set a consistent host for testing callback URLs
FULL_HOST = 'http://example.org'
CALLBACK_URL = "#{FULL_HOST}/auth/ssoprovider/callback"

RSpec.describe OmniAuth::Strategies::SSOProvider do
  # The standard `strategy` helper (assumed from OmniAuth test helpers)
  let(:instance) { strategy('client_id', 'client_secret') }
  
  # Standard mock response for the user info endpoint
  let(:user_info_response) do
    {
      'id' => 12345,
      'name' => 'Jane Doe',
      'email' => 'jane@example.com',
      'other_data' => 'secret_stuff'
    }
  end

  # Shared session hash for CSRF state
  let(:mock_session) { {} } 
  
  # A robust mock for the Rack environment
  let(:rack_env) do
    { 
      'rack.session' => mock_session, 
      'rack.session.options' => {},
      # Essential Rack/HTTP keys that OmniAuth relies on
      'HTTP_HOST' => 'example.org',
      'SERVER_NAME' => 'example.org',
      'rack.url_scheme' => 'http',
      'REQUEST_METHOD' => 'GET',
      'PATH_INFO' => '/auth/ssoprovider', 
    }
  end

  # --- Configuration Tests (Passing) ---

  describe '#client' do
    it 'is initialized with client_id and client_secret' do
      expect(instance.client.id).to eq('client_id')
      expect(instance.client.secret).to eq('client_secret')
    end

    it 'sets the correct default site' do
      expect(instance.client.site).to eq('https://sso.example.com')
    end
    
    it 'sets the correct authorize and token URLs' do
      expect(instance.client.options[:authorize_url]).to eq('/oauth/authorize')
      expect(instance.client.options[:token_url]).to eq('/oauth/token')
    end
  end

  # --- Request Phase (Authorization URL) Tests - Stable ---
  
  describe '#request_phase' do
    before do
      # Provide the full Rack environment to the instance
      allow(instance).to receive(:env).and_return(rack_env)
      allow(instance).to receive(:session).and_return(mock_session)
      
      # Crucial stubs to ensure internal URL calculation works
      allow(instance).to receive(:full_host).and_return(FULL_HOST)
      allow(instance).to receive(:callback_url).and_return(CALLBACK_URL)
    end
    
    it 'redirects to the correct authorize URL with default parameters' do
      expect(instance).to receive(:redirect) do |url|
        # Check URL construction
        expect(url).to start_with('https://sso.example.com/oauth/authorize?')
        expect(url).to include('redirect_uri=http%3A%2F%2Fexample.org%2Fauth%2Fssoprovider%2Fcallback')
        # Check CSRF state storage
        expect(mock_session['omniauth.state']).to be_a(String)
      end
      instance.request_phase
    end
    
    it 'can include custom scope if configured' do
      inst = strategy('client_id', 'client_secret', scope: 'read write')
      allow(inst).to receive(:env).and_return(rack_env)
      allow(inst).to receive(:session).and_return(mock_session)
      allow(inst).to receive(:full_host).and_return(FULL_HOST)
      allow(inst).to receive(:callback_url).and_return(CALLBACK_URL)
      
      expect(inst).to receive(:redirect) do |url|
        # Expecting %20 encoding for space in the URL
        expect(url).to include('scope=read%20write')
      end
      inst.request_phase
    end
  end

  # --- Callback Phase (Token Exchange and Info Fetching) Tests ---

  describe '#callback_phase' do
    let(:state_token) { 'mock_state_token_12345' }

    let(:access_token) do
      double('access_token',
        options: {},
        token: 'mock_jwt_token',
        expires_in: 3600,
        expires_at: Time.now.to_i + 3600,
        expired?: false, 
        expires?: true,
        refresh_token: 'mock_refresh_token'
      )
    end
    
    # Stub the successful access token behavior in the before block
    before do
      # 1. Simulate the Request Phase's CSRF state storage
      mock_session['omniauth.state'] = state_token 

      # 2. Stub essential environment methods
      allow(instance).to receive(:env).and_return(rack_env)
      allow(instance).to receive(:session).and_return(mock_session)
      
      # 3. Simulate the Callback Request with all necessary stubs
      allow(instance).to receive(:request).and_return(
        double('request', 
          params: { 'code' => 'mock_code', 'state' => state_token },
          scheme: 'http', 
          url: CALLBACK_URL,
          env: rack_env,
          query_string: '' 
        )
      )
      
      # 4. Mock the client/token exchange
      allow(instance).to receive(:client).and_return(double('client'))
      allow(instance.client).to receive(:options).and_return({})
      allow(instance.client).to receive(:auth_code).and_return(
        double('auth_code', get_token: access_token)
      )
      
      # 5. Mock the API call for raw_info to expect only the URL argument
      allow(access_token).to receive(:get).with(
        '/api/v1/userinfo'
      ).and_return(double('response', parsed: user_info_response))
    end
    
    it 'succeeds and sets the uid' do
      instance.callback_phase
      expect(instance.uid).to eq('12345')
    end
    
    it 'sets the correct info hash' do
      instance.callback_phase
      
      expect(instance.info).to eq({
        name: 'Jane Doe',
        email: 'jane@example.com'
      })
    end
    
    it 'sets the correct extra hash including access token' do
      instance.callback_phase
      
      expect(instance.extra['raw_info']).to eq(user_info_response)
      expect(instance.extra['access_token']).to eq('mock_jwt_token')
    end
    
    it 'triggers an authentication failure if raw_info fetching fails' do
      # 1. Stub the access_token.get call to raise the error
      allow(access_token).to receive(:get).with('/api/v1/userinfo').and_raise(::OAuth2::Error.new('401 Unauthorized'))
      
      # 2. Prevent the actual `fail!` from halting the test execution
      allow(instance).to receive(:fail!) 
      
      # 3. Expect the internal strategy failure mechanism to be called with the correct key
      expect(instance).to receive(:fail!).once.with(
        :invalid_credentials, 
        kind_of(::OAuth2::Error)
      )
      
      # 4. Call the phase.
      instance.callback_phase
    end
  end
end
