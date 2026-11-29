# frozen_string_literal: true

require "date"
require "securerandom"
require "time"
require_relative "baseline"
require_relative "config"
require_relative "envelope"
require_relative "files"
require_relative "finding"
require_relative "scanners"
require_relative "service"
require_relative "version"

module Parrot
  # Runs the selected scanners on a repository and builds one report.
  #
  # Parrot has no detection logic. It reads the configuration, lists the
  # tracked files once, runs each scanner, completes each finding, compares
  # with the base commit of a pull request when there is one, and wraps the
  # result.
  class Runner
    SCHEMA_VERSION = 1

    # Everything needed to run the scanners on a checkout: the scanner modules
    # by id, in the order they run, plus the service facts and configuration.
    Job = Struct.new(:scanners, :service, :config)

    def initialize(root:, today: Time.now.utc.to_date, env: ENV)
      @root = root
      @today = today
      @env = env
    end

    # `only` names the scanners to run. Without it, the ones listed under
    # `scanners` in the configuration run, or every installed scanner when the
    # configuration does not choose.
    def run(only: [], base: nil)
      config = Config::Loader.new(@root).load
      job = Job.new(select(only, config), Service.load(@root), config)
      envelope = Envelope.build(@root, @env)

      report = build_report(job, envelope, scan(job, @root))
      compare(report, job, base || envelope[:base_commit])
      report
    end

    private

    def select(only, config)
      ids = only.empty? ? (config.scanner_ids || Scanners.all.keys.sort) : only.uniq
      raise ScannerError, "no scanner to run" if ids.empty?

      ids.to_h { |id| [id, Scanners.fetch(id)] }
    end

    def build_report(job, envelope, findings)
      service = job.service
      warnings = job.config.warnings.dup
      warnings << "service.yaml has no id; fingerprints are not scoped to a service" if service.id.nil?

      {
        schema_version: SCHEMA_VERSION,
        scan_id: SecureRandom.uuid,
        parrot_version: VERSION,
        started_at: Time.now.utc.iso8601,
        scanners: job.scanners.keys,
        **envelope,
        service: { id: service.id, criticality: service.criticality, dependencies: service.dependencies },
        warnings: warnings,
        findings: findings
      }
    end

    def scan(job, root)
      files = Files.tracked(root)
      job.scanners.flat_map do |id, scanner|
        context = Scanners::Context.new(root: root, files: files, config: job.config.settings_for(id), today: @today)
        complete(job, id, scanner, context)
      end
    end

    def complete(job, id, scanner, context)
      raw = call_scanner(id, scanner, context)
      raise ScannerError, "scanner '#{id}' must return an array of findings" unless raw.is_a?(Array)

      Finding.complete_all(raw, scanner_id: id, service: job.service)
    end

    # A scanner is third-party code: any error it raises becomes a ScannerError
    # that names the scanner, so the CLI reports it instead of crashing.
    def call_scanner(id, scanner, context)
      scanner.call(context)
    rescue Error
      raise
    rescue StandardError => e
      raise ScannerError, "scanner '#{id}' failed: #{e.message}"
    end

    # Marks each finding as new or existing against the base commit. The base
    # run uses the same service facts, configuration and scanners as the head,
    # so the fingerprints are comparable. When the base cannot be checked out,
    # the findings keep no status and a warning explains why.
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
      Baseline.new(@root, base).with_checkout { |dir| fingerprints(scan(job, dir)) }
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
