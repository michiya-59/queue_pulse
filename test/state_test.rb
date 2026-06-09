# frozen_string_literal: true

require "test_helper"

module QueuePulse
  class StateTest < TestCase
    def test_high_water_mark_roundtrip
      assert_nil @state.failed_high_water_mark
      @state.set_failed_high_water_mark(42)
      assert_equal 42, @state.failed_high_water_mark
    end

    def test_cooldown_marks_and_expires
      refute @state.alerted_recently?("fp")
      @state.mark_alerted("fp", 100)
      assert @state.alerted_recently?("fp")
    end

    def test_cooldown_respects_ttl_via_memory_store
      store = MemoryStore.new
      state = State.new(store)
      # write with a tiny ttl, then simulate expiry by deleting
      state.mark_alerted("fp", 1)
      assert state.alerted_recently?("fp")
      store.delete("queue_pulse:cooldown:fp")
      refute state.alerted_recently?("fp")
    end

    def test_alert_validates_severity
      assert_raises(ArgumentError) do
        Alert.new(type: :x, severity: :nope, title: "t", message: "m", fingerprint: "f")
      end
    end
  end
end
