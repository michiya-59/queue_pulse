# frozen_string_literal: true

module QueuePulse
  # Tiny wrapper over the configured cache for the two pieces of state QueuePulse
  # needs: the failed-execution high-water mark, and per-fingerprint cooldowns.
  #
  # Backed by Rails.cache (or MemoryStore fallback). If the cache evicts our
  # keys we fail safe: at worst a duplicate alert, never a crash. (Requirements
  # US-2.2, US-3.3, non-functional #3.)
  class State
    NAMESPACE = "queue_pulse"
    HWM_KEY = "#{NAMESPACE}:failed_high_water_mark"

    def initialize(cache)
      @cache = cache
    end

    def failed_high_water_mark
      value = @cache.read(HWM_KEY)
      value && Integer(value)
    rescue ArgumentError, TypeError
      nil
    end

    def set_failed_high_water_mark(id)
      @cache.write(HWM_KEY, id.to_i)
    end

    # True if this fingerprint was alerted within its cooldown window.
    def alerted_recently?(fingerprint)
      !@cache.read(cooldown_key(fingerprint)).nil?
    end

    def mark_alerted(fingerprint, ttl)
      @cache.write(cooldown_key(fingerprint), 1, expires_in: ttl)
    end

    private

    def cooldown_key(fingerprint)
      "#{NAMESPACE}:cooldown:#{fingerprint}"
    end
  end
end
