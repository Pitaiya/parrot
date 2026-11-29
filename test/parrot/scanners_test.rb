# frozen_string_literal: true

require "test_helper"

class ScannersTest < Minitest::Test
  def setup
    Parrot::Scanners.reset!
  end

  def test_discovers_scanner_by_file_convention
    assert_includes Parrot::Scanners.all.keys, "fake"
  end

  def test_fetch_returns_the_scanner_module
    assert_equal Parrot::Scanners::Fake, Parrot::Scanners.fetch("fake")
  end

  def test_fetch_unknown_scanner_lists_available_ones
    error = assert_raises(Parrot::ScannerError) { Parrot::Scanners.fetch("nope") }

    assert_match(/unknown scanner 'nope'/, error.message)
    assert_match(/available: .*fake/, error.message)
  end

  def test_registry_helpers_are_not_mistaken_for_scanners
    refute_includes Parrot::Scanners.all.values, Parrot::Scanners::Context
  end
end
