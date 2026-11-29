# frozen_string_literal: true

require "date"
require "securerandom"
require "time"
require_relative "baseline"
require_relative "config"
require_relative "envelope"
require_relative "finding"
require_relative "scanners"
require_relative "service"
require_relative "version"

module Parrot
  # Runs one scanner on a repository and builds the report.
  #
  # Parrot has no detection logic. It reads the configuration, runs the
  # scanner, completes each finding, compares with the base commit of a pull
  # request when there is one, and wraps the result.
  class Runner
    SCHEMA_VERSION = 1

    # Everything needed to run the scanner on a checkout.
    Job = Struct.new(:scanner_id, :scanner, :service, :config)

    def initialize(root:, today: Time.now.utc.to_date, env: ENV)
      @root = root
      @today = today
      @env = env
    end

    def run(scanner_id, base: nil)
      job = Job.new(scanner_id, Scanners.fetch(scanner_id), Service.load(@root), Config::Loader.new(@root).load)
      envelope = Envelope.build(@root, @env)

      report = build_report(job, envelope, complete(job, @root))
      compare(report, job, base || envelope[:base_commit])
      report
    end

    private

    def build_report(job, envelope, findings)
      service = job.service
      warnings = job.config.warnings.dup
      warnings << "service.yaml has no id; fingerprints are not scoped to a service" if service.id.nil?

      {
        schema_version: SCHEMA_VERSION,
        scan_id: SecureRandom.uuid,
        parrot_version: VERSION,
        started_at: Time.now.utc.iso8601,
        scanner: job.scanner_id,
        **envelope,
        service: { id: service.id, criticality: service.criticality, dependencies: service.dependencies },
        warnings: warnings,
        findings: findings
      }
    end

    def complete(job, root)
      raw = call_scanner(job, root)
      raise ScannerError, "scanner '#{job.scanner_id}' must return an array of findings" unless raw.is_a?(Array)

      raw.map { |finding| Finding.complete(finding, scanner_id: job.scanner_id, service: job.service) }
    end

    # A scanner is third-party code: any error it raises becomes a ScannerError
    # that names the scanner, so the CLI reports it instead of crashing.
    def call_scanner(job, root)
      context = Scanners::Context.new(root: root, config: job.config.debt_analyzer, today: @today)
      job.scanner.call(context)
    rescue Error
      raise
    rescue StandardError => e
      raise ScannerError, "scanner '#{job.scanner_id}' failed: #{e.message}"
    end

    # Marks each finding as new or existing against the base commit. The base
    # run uses the same service facts and configuration as the head, so the
    # fingerprints are comparable. When the base cannot be checked out, the
    # findings keep no status and a warning explains why.
    def compare(report, job, base)
      return if base.nil? || base.empty?

      base_set = base_fingerprints(job, base)
      head_set = fingerprints(report[:findings])
      report[:findings].each do |finding|
        finding[:status] = base_set.include?(finding[:fingerprint]) ? "existing" : "new"
      end
      report[:comparison] = summary(base, head_set, base_set)
    rescue BaselineError => e
      report[:warnings] << "comparison skipped: #{e.message}"
    end

    def base_fingerprints(job, base)
      Baseline.new(@root, base).with_checkout { |dir| fingerprints(complete(job, dir)) }
    end

    def fingerprints(findings)
      findings.to_set { |finding| finding[:fingerprint] }
    end

    def summary(base, head, base_set)
      { base_commit: base, new: (head - base_set).size, existing: (head & base_set).size,
        resolved: (base_set - head).size }
    end
  end
end
