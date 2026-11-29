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
      raw = call_scanner(scanner, scanner_id, config)
      raise ScannerError, "scanner '#{scanner_id}' must return an array of findings" unless raw.is_a?(Array)

      report(scanner_id, service, config, raw)
    end

    private

    # A scanner is third-party code: any error it raises becomes a ScannerError
    # that names the scanner, so the CLI reports it instead of crashing.
    def call_scanner(scanner, scanner_id, config)
      scanner.call(Scanners::Context.new(root: @root, config: config.debt_analyzer, today: @today))
    rescue Error
      raise
    rescue StandardError => e
      raise ScannerError, "scanner '#{scanner_id}' failed: #{e.message}"
    end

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
