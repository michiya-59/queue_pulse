# frozen_string_literal: true

module QueuePulse
  # Wires the gem into a Rails app: loads the rake tasks. The background poller
  # is left opt-in (QueuePulse.start_poller!) to avoid surprising thread
  # behaviour in web processes.
  class Railtie < Rails::Railtie
    rake_tasks do
      load File.expand_path("../tasks/queue_pulse.rake", __dir__)
    end
  end
end
