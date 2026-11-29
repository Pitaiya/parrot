# frozen_string_literal: true

require "digest"
require_relative "error"

module Parrot
  # Turns what a scanner returns into complete findings.
  #
  # A scanner returns: check, severity, title, message, location, key and
  # optionally category and evidence. Parrot adds the service facts, the
  # fingerprint and the source.
  #
  # The fingerprint never includes the line number, so editing code above a
  # finding does not make it look new. When a scanner reports the same check,
  # path and key more than once, the repetitions get their order of
  # appearance in the fingerprint so that every finding stays distinguishable.
  module Finding
    SEVERITIES = %w[low medium high critical].freeze
    REQUIRED = %i[check severity title message location key].freeze

    def self.complete_all(raws, scanner_id:, service:)
      seen = Hash.new(0)
      raws.map do |raw|
        raw = normalize(raw, scanner_id)
        validate!(raw, scanner_id)

        identity = [raw[:check], raw[:location][:path], raw[:key]]
        occurrence = seen[identity]
        seen[identity] += 1
        build(raw, scanner_id, service, occurrence)
      end
    end

    def self.build(raw, scanner_id, service, occurrence)
      {
        fingerprint: fingerprint(service.id, scanner_id, raw, occurrence),
        service_id: service.id,
        check: raw[:check],
        category: raw[:category],
        severity: raw[:severity],
        title: raw[:title],
        message: raw[:message],
        location: { path: raw[:location][:path], line: raw[:location][:line] },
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

    def self.valid_location?(location)
      location.is_a?(Hash) && location[:path].is_a?(String) && !location[:path].empty?
    end

    # The first occurrence keeps the plain fingerprint, so adding a repetition
    # never changes the identity of the findings that were already there.
    def self.fingerprint(service_id, scanner_id, raw, occurrence)
      parts = [service_id.to_s, scanner_id, raw[:check], raw[:location][:path], raw[:key]]
      parts << occurrence.to_s if occurrence.positive?
      Digest::SHA256.hexdigest(parts.join("\0"))
    end

    private_class_method :build, :normalize, :validate!, :valid_location?, :fingerprint
  end
end
