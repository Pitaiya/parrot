# frozen_string_literal: true

require "digest"
require_relative "error"

module Parrot
  # Turns what a scanner returns into a complete finding.
  #
  # A scanner returns: check, severity, title, message, location, key and
  # optionally category and evidence. Parrot adds the service facts, the
  # fingerprint and the source. The fingerprint never includes the line
  # number, so editing code above a finding does not make it look new.
  module Finding
    SEVERITIES = %w[low medium high critical].freeze
    REQUIRED = %i[check severity title message location key].freeze

    def self.complete(raw, scanner_id:, service:)
      raw = normalize(raw, scanner_id)
      validate!(raw, scanner_id)

      {
        fingerprint: fingerprint(service.id, scanner_id, raw),
        service_id: service.id,
        check: raw[:check],
        category: raw[:category],
        severity: raw[:severity],
        title: raw[:title],
        message: raw[:message],
        location: location_of(raw),
        evidence: raw[:evidence] || {},
        criticality: service.criticality,
        dependencies: service.dependencies,
        source: { scanner: scanner_id }
      }
    end

    def self.normalize(raw, scanner_id)
      raise ScannerError, "scanner '#{scanner_id}' returned a finding that is not a hash" unless raw.is_a?(Hash)

      normalized = raw.transform_keys(&:to_sym)
      location = normalized[:location]
      normalized[:location] = location.transform_keys(&:to_sym) if location.is_a?(Hash)
      normalized
    end

    def self.validate!(raw, scanner_id)
      missing = REQUIRED.reject { |field| raw[field] }
      raise ScannerError, "scanner '#{scanner_id}' finding is missing: #{missing.join(", ")}" unless missing.empty?
      unless valid_location?(raw[:location])
        raise ScannerError, "scanner '#{scanner_id}' finding has an invalid location"
      end
      return if SEVERITIES.include?(raw[:severity])

      raise ScannerError, "scanner '#{scanner_id}' finding severity must be one of #{SEVERITIES.join(", ")}"
    end

    def self.location_of(raw)
      { path: raw[:location][:path], line: raw[:location][:line] }
    end

    def self.valid_location?(location)
      location.is_a?(Hash) && location[:path].is_a?(String) && !location[:path].empty?
    end

    def self.fingerprint(service_id, scanner_id, raw)
      parts = [service_id.to_s, scanner_id, raw[:check], raw[:location][:path], raw[:key]]
      Digest::SHA256.hexdigest(parts.join("\0"))
    end

    private_class_method :normalize, :validate!, :location_of, :valid_location?, :fingerprint
  end
end
