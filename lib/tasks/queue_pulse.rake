# frozen_string_literal: true

namespace :queue_pulse do
  desc "Run one QueuePulse monitoring pass and deliver any alerts"
  task check: :environment do
    alerts = QueuePulse.check!
    puts "[QueuePulse] delivered #{alerts.size} alert(s)"
  end
end
