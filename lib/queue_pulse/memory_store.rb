# frozen_string_literal: true

module QueuePulse
  # Minimal in-process cache used as a fallback when Rails.cache is unavailable
  # (e.g. plain Ruby tests, or apps with no cache store configured).
  #
  # Implements the small subset of the ActiveSupport::Cache interface QueuePulse
  # relies on: #read, #write (with :expires_in), #delete. Thread-safe.
  class MemoryStore
    Entry = Struct.new(:value, :expires_at)

    def initialize
      @data = {}
      @mutex = Mutex.new
    end

    def read(key)
      @mutex.synchronize do
        entry = @data[key]
        return nil unless entry
        if entry.expires_at && entry.expires_at <= monotonic_now
          @data.delete(key)
          return nil
        end
        entry.value
      end
    end

    def write(key, value, expires_in: nil)
      @mutex.synchronize do
        expires_at = expires_in ? monotonic_now + expires_in : nil
        @data[key] = Entry.new(value, expires_at)
      end
      true
    end

    def delete(key)
      @mutex.synchronize { @data.delete(key) }
      true
    end

    private

    def monotonic_now
      Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
