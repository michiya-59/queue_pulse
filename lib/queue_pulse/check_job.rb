# frozen_string_literal: true

module QueuePulse
  # Schedule this via Solid Queue recurring tasks to run checks periodically:
  #
  #   # config/recurring.yml
  #   queue_pulse_check:
  #     class: QueuePulse::CheckJob
  #     schedule: every minute
  class CheckJob < ActiveJob::Base
    queue_as :queue_pulse

    def perform
      QueuePulse.check!
    end
  end
end
