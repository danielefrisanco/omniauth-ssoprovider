# frozen_string_literal: true

RSpec.describe OmniAuth::SSOProvider::JwksCache do
  subject(:cache) { described_class.new(ttl: 300) }

  let(:url) { 'https://hub.test/jwks' }

  def at(seconds)
    allow(Process).to receive(:clock_gettime).and_call_original
    allow(Process).to receive(:clock_gettime).with(Process::CLOCK_MONOTONIC).and_return(seconds)
  end

  before do
    at(1000.0)
    cache.fetch(url) { :old }
  end

  it 'returns the cached keys until the TTL is over' do
    at(1299.0)

    expect(cache.fetch(url) { :new }).to eq(:old)
  end

  it 'loads the keys again after the TTL' do
    at(1300.0)

    expect(cache.fetch(url) { :new }).to eq(:new)
  end

  it 'replaces the cached keys on a refresh' do
    cache.fetch(url, refresh: true) { :new }

    expect(cache.fetch(url) { :newer }).to eq(:new)
  end

  it 'keeps the keys of each server apart' do
    expect(cache.fetch('https://other.test/jwks') { :other }).to eq(:other)
  end

  it 'caches nothing when loading fails' do
    expect { cache.fetch(url, refresh: true) { raise 'down' } }.to raise_error('down')
    expect(cache.fetch(url) { :new }).to eq(:old)
  end
end
