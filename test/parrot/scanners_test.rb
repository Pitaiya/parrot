# frozen_string_literal: true

require "test_helper"

class ScannersTest < Minitest::Test
  def setup
    Parrot::Scanners.reset!
  end

  def teardown
    Parrot::Scanners.reset!
  end

  def test_discovers_every_scanner_by_file_convention
    assert_equal %w[fake other], Parrot::Scanners.all.keys.sort
  end

  def test_fetch_returns_the_scanner_module
    assert_equal Parrot::Scanners::Fake, Parrot::Scanners.fetch("fake")
  end

  def test_fetch_unknown_scanner_lists_available_ones
    error = assert_raises(Parrot::ScannerError) { Parrot::Scanners.fetch("nope") }

    assert_match(/unknown scanner 'nope'/, error.message)
    assert_match(/available: fake, other/, error.message)
  end

  def test_registry_helpers_are_not_mistaken_for_scanners
    refute_includes Parrot::Scanners.all.values, Parrot::Scanners::Context
  end

  def test_refuses_a_scanner_written_for_another_api_version
    with_scanner(api_version: Parrot::Scanners::API_VERSION + 1) do
      error = assert_raises(Parrot::ScannerError) { Parrot::Scanners.all }

      assert_match(/scanner 'stale' targets plugin API #{Parrot::Scanners::API_VERSION + 1}/, error.message)
    end
  end

  def test_refuses_a_scanner_that_declares_no_api_version
    with_scanner(api_version: nil) do
      error = assert_raises(Parrot::ScannerError) { Parrot::Scanners.all }

      assert_match(/scanner 'stale' targets plugin API nil/, error.message)
    end
  end

  private

  # Defines a scanner module the way an installed gem would.
  def with_scanner(api_version:)
    stale = Module.new
    stale.const_set(:ID, "stale")
    stale.const_set(:API_VERSION, api_version) if api_version
    stale.define_singleton_method(:call) { |_context| [] }
    Parrot::Scanners.const_set(:Stale, stale)
    yield
  ensure
    Parrot::Scanners.send(:remove_const, :Stale)
  end
end
