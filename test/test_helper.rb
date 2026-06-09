# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "minitest/autorun"
require "queue_pulse"

module QueuePulse
  class TestCase < Minitest::Test
    def setup
      QueuePulse.reset_config!
      QueuePulse.config.logger = Logger.new(IO::NULL)
      @store = QueuePulse::MemoryStore.new
      QueuePulse.config.cache = @store
      @state = QueuePulse::State.new(@store)
    end

    def build_source(now: Time.utc(2026, 1, 1, 12, 0, 0))
      QueuePulse::Source::Fake.new(now: now)
    end
  end
end
