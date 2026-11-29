# frozen_string_literal: true

# Test fixture: a scanner shipped "by a gem" that parrot must discover by file
# convention. It reports one finding per tracked file named `*.debt`, or
# malformed output when its settings ask for it.
module Parrot
  module Scanners
    module Fake
      ID = "fake"
      API_VERSION = 1

      # Settings `mode:` that make the scanner misbehave, and what it returns.
      MALFORMED = {
        "bad_return" => -> { "not an array" },
        "incomplete" => -> { [{ check: "fake-check", severity: "low" }] },
        "bad_severity" => lambda {
          [{ check: "c", severity: "urgent", title: "t", message: "m", location: { path: "a" }, key: "k" }]
        },
        "raise" => -> { raise "boom" }
      }.freeze

      def self.call(context)
        mode = context.config && context.config["mode"]
        return MALFORMED.fetch(mode).call if MALFORMED.key?(mode)

        context.files.select { |file| file.path.end_with?(".debt") }.map do |file|
          finding(file.path, context, mode)
        end
      end

      def self.finding(path, context, mode)
        evidence = mode == "nan_evidence" ? { value: Float::NAN } : { today: context.today.iso8601 }
        {
          check: "fake-check",
          category: "code",
          severity: "low",
          title: "Fake debt",
          message: "Found #{path}",
          location: { "path" => path, "line" => 3 },
          key: path,
          evidence: evidence
        }
      end
    end
  end
end
