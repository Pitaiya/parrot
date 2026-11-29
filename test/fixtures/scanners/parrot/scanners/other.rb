# frozen_string_literal: true

# Test fixture: a second scanner, so that parrot has more than one to choose
# from. It reports one finding per tracked file named `*.other`.
module Parrot
  module Scanners
    module Other
      ID = "other"
      API_VERSION = 1

      def self.call(context)
        context.files.select { |file| file.path.end_with?(".other") }.map do |file|
          {
            check: "other-check",
            severity: "high",
            title: "Other debt",
            message: "Found #{file.path}",
            location: { path: file.path },
            key: file.path
          }
        end
      end
    end
  end
end
