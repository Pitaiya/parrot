# frozen_string_literal: true

require_relative "lib/parrot/version"

Gem::Specification.new do |spec|
  spec.name = "parrot"
  spec.version = Parrot::VERSION
  spec.summary = "Pitaiya scanners CLI"
  spec.description = "Runs Pitaiya scanners (technical debt, criticality) in a client's CI or locally."
  spec.license = "MIT"
  spec.authors = ["Pitaiya"]
  spec.required_ruby_version = ">= 3.4"

  spec.files = Dir["lib/**/*.rb", "bin/*", "LICENSE", "README.md"]
  spec.bindir = "bin"
  spec.executables = ["parrot"]

  spec.add_dependency "thor", "~> 1.3"

  spec.metadata["rubygems_mfa_required"] = "true"
end
