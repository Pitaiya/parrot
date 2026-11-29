# frozen_string_literal: true

require "date"
require "securerandom"
require "time"
require_relative "config"
require_relative "finding"
require_relative "scanners"
require_relative "service"
require_relative "version"

module Parrot
  # Runs one scanner on a repository and builds the report.
  #
  # Parrot has no detection logic. It reads the configuration, runs the
  # scanner, completes each finding and wraps the result.
  class Runner
    SCHEMA_VERSION = 1

    def initialize(root:, today: Time.now.utc.to_date)
      @root = root
      @today = today
    end

    def run(scanner_id)
      scanner = Scanners.fetch(scanner_id)
      service = Service.load(@root)
      config = Config::Loader.new(@root).load
      raw = scanner.call(Scanners::Context.new(root: @root, config: config.debt_analyzer, today: @today))
      raise ScannerError, "scanner '#{scanner_id}' must return an array of findings" unless raw.is_a?(Array)

      report(scanner_id, service, config, raw)
    end

    private

    def report(scanner_id, service, config, raw)
      warnings = config.warnings.dup
      warnings << "service.yaml has no id; fingerprints are not scoped to a service" if service.id.nil?

      {
        schema_version: SCHEMA_VERSION,
        scan_id: SecureRandom.uuid,
        parrot_version: VERSION,
        started_at: Time.now.utc.iso8601,
        scanner: scanner_id,
        service: { id: service.id, criticality: service.criticality, dependencies: service.dependencies },
        warnings: warnings,
        findings: raw.map { |finding| Finding.complete(finding, scanner_id: scanner_id, service: service) }
      }
    end
  end
end
