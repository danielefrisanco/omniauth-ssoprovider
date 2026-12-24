# frozen_string_literal: true

require 'open3'
require 'rbconfig'

RSpec.describe OmniAuth::SSOProvider do
  # In a process of its own, so that nothing the suite has loaded can help.
  def boot(file)
    script = <<~RUBY
      require '#{file}'
      app = OmniAuth::Builder.new(->(_env) {}) { provider :ssoprovider, 'id', 'secret' }.to_app
      print app.class
    RUBY
    Open3.capture2e(RbConfig.ruby, '-I', File.expand_path('../../lib', __dir__), '-e', script).first
  end

  # The names of `gem "omniauth-ssoprovider"`, and of `require:` in the README of 0.1.x.
  %w[omniauth-ssoprovider omniauth/ssoprovider omniauth/strategies/ssoprovider].each do |file|
    it "makes `provider :ssoprovider` work after requiring only #{file}" do
      expect(boot(file)).to eq('OmniAuth::Strategies::SSOProvider')
    end
  end

  describe 'the gem' do
    subject(:gemspec) { Gem::Specification.load(File.expand_path('../../omniauth-ssoprovider.gemspec', __dir__)) }

    def allows?(name, version)
      gemspec.runtime_dependencies.find { |dependency| dependency.name == name }.match?(name, version)
    end

    it 'does not allow the vulnerable releases of its dependencies' do
      vulnerable = { 'omniauth' => '2.4.2', 'omniauth-oauth2' => '1.10.1', 'oauth2' => '2.0.26' }

      expect(vulnerable.select { |name, version| allows?(name, version) }).to be_empty
    end

    it 'allows the fixed ones' do
      fixed = { 'omniauth' => '2.4.3', 'omniauth-oauth2' => '1.10.2', 'oauth2' => '2.1.0' }

      expect(fixed.reject { |name, version| allows?(name, version) }).to be_empty
    end

    it 'contains the library and its documentation only' do
      expect(gemspec.files).to all(match(%r{\Alib/.+\.rb\z|\A(CHANGELOG|README)\.md\z|\ALICENSE\.txt\z}))
        .and include('lib/omniauth-ssoprovider.rb', 'lib/omniauth/strategies/ssoprovider.rb')
    end

    it 'links to its issues and requires MFA to be published' do
      expect(gemspec.metadata).to include(
        'bug_tracker_uri' => 'https://github.com/danielefrisanco/omniauth-ssoprovider/issues',
        'rubygems_mfa_required' => 'true'
      )
    end

    it 'supports Ruby 3.1 and later, including 4' do
      supported = %w[3.0.7 3.1.0 3.4.0 4.0.0].select do |version|
        gemspec.required_ruby_version.satisfied_by?(Gem::Version.new(version))
      end

      expect(supported).to eq(%w[3.1.0 3.4.0 4.0.0])
    end
  end
end
