# frozen_string_literal: true

# Test fixture: a scanner shipped "by a gem" that parrot must discover by file
# convention. It reports one finding per file named `*.debt` in the repository,
# or malformed output when the configuration asks for it.
module Parrot
  module Scanners
    module Fake
      ID = "fake"

      def self.bad_severity_finding
        { check: "c", severity: "urgent", title: "t", message: "m", location: { path: "a" }, key: "k" }
      end

      def self.call(context)
        mode = context.config && context.config["mode"]
        return "not an array" if mode == "bad_return"

        raise "boom" if mode == "raise"

        return [{ check: "fake-check", severity: "low" }] if mode == "incomplete"
        return [bad_severity_finding] if mode == "bad_severity"

        Dir.glob("*.debt", base: context.root).sort.map do |name|
          {
            check: "fake-check",
            category: "code",
            severity: "low",
            title: "Fake debt",
            message: "Found #{name}",
            location: { "path" => name, "line" => 3 },
            key: name,
            evidence: { today: context.today.iso8601 }
          }
        end
      end
    end
  end
end
