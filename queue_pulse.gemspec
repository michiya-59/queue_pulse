# frozen_string_literal: true

require_relative "lib/queue_pulse/version"

Gem::Specification.new do |spec|
  spec.name = "queue_pulse"
  spec.version = QueuePulse::VERSION
  spec.authors = ["Michiya Suzuki"]
  spec.summary = "Immediate alerting + metrics for Solid Queue background jobs."
  spec.description = <<~DESC
    QueuePulse reads Solid Queue's existing tables (read-only, no migration) and
    notifies you the moment background jobs fail, stall, back up, or workers die.
    It fills the gap left by Mission Control Jobs, which has no alerting and no
    historical metrics — without making you run Datadog.
  DESC
  spec.homepage = "https://github.com/michiya-59/queue_pulse"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.1.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir[
    "lib/**/*.rb",
    "lib/tasks/*.rake",
    "README.md",
    "CHANGELOG.md",
    "LICENSE.txt"
  ]
  spec.require_paths = ["lib"]

  spec.add_dependency "solid_queue", ">= 1.0", "< 3.0"

  spec.add_development_dependency "minitest", "~> 5.0"
  spec.add_development_dependency "rake", "~> 13.0"
  # For the integration test that runs against the real Solid Queue schema.
  spec.add_development_dependency "activerecord", ">= 7.1"
  spec.add_development_dependency "activesupport", ">= 7.1"
  spec.add_development_dependency "sqlite3", ">= 1.6"
end
