# frozen_string_literal: true

module OmniAuth
  module SSOProvider
    # Keeps the signing keys of each SSO server in memory for a short time, so
    # that a sign-in does not cost an extra request.
    class JwksCache
      TTL = 300 # seconds

      Entry = Struct.new(:keys, :expires_at)
      private_constant :Entry

      def initialize(ttl: TTL)
        @ttl = ttl
        @entries = {}
        @mutex = Mutex.new
      end

      # The keys cached for the URL, or what the block returns. With refresh,
      # always the latter: that is how a key that appeared during a rotation is
      # found before the cached set expires.
      #
      # The block runs outside the lock, so that a slow server does not hold up
      # the sign-ins that can use the cache.
      def fetch(url, refresh: false)
        (read(url) unless refresh) || write(url, yield)
      end

      def clear
        @mutex.synchronize { @entries.clear }
      end

      private

      def read(url)
        entry = @mutex.synchronize { @entries[url] }
        entry.keys if entry && now < entry.expires_at
      end

      def write(url, keys)
        @mutex.synchronize { @entries[url] = Entry.new(keys, now + @ttl) }
        keys
      end

      def now
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end
    end
  end
end
