# frozen_string_literal: true

module QueuePulse
  # Optional background poller. Runs QueuePulse.check! every poll_interval
  # seconds in a daemon thread. Opt-in (call QueuePulse.start_poller!) because
  # most apps prefer scheduling CheckJob via Solid Queue recurring tasks.
  class Poller
    def initialize(config)
      @config = config
      @thread = nil
      @running = false
    end

    def start
      return self if @running

      @running = true
      @thread = Thread.new do
        Thread.current.name = "queue_pulse-poller"
        loop do
          break unless @running

          QueuePulse.check!
          sleep(@config.poll_interval)
        end
      end
      @config.logger.info("[QueuePulse] poller started (every #{@config.poll_interval}s)")
      self
    end

    def stop
      @running = false
      @thread&.wakeup
      @thread = nil
    end

    def running?
      @running
    end
  end

  class << self
    def start_poller!
      @poller ||= Poller.new(config)
      @poller.start
    end

    def stop_poller!
      @poller&.stop
    end
  end
end
