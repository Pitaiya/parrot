# frozen_string_literal: true

$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
# Simulates an installed scanner gem that ships parrot/scanners/fake.rb.
$LOAD_PATH.unshift(File.expand_path("fixtures/scanners", __dir__))

require "minitest/autorun"
require "tmpdir"
require "json"
require "parrot"
