# frozen_string_literal: true

require "test_helper"

# Which scanners run: the command line, the configuration or every installed one.
class SelectionTest < Minitest::Test
  TODAY = Date.new(2026, 11, 29)

  def run_scanners(dir, only: [])
    Parrot::Runner.new(root: dir, today: TODAY, env: {}).run(only: only)
  end

  def paths(report)
    report[:findings].map { |finding| finding[:location][:path] }
  end

  def test_runs_every_installed_scanner_when_nothing_chooses
    with_repo("service.yaml" => "id: s\n", "a.debt" => "", "b.other" => "") do |dir|
      report = run_scanners(dir)

      assert_equal %w[fake other], report[:scanners]
      assert_equal(%w[fake other], report[:findings].map { |finding| finding[:source][:scanner] })
    end
  end

  def test_the_configuration_chooses_the_scanners
    with_repo(".parrot" => "scanners:\n  other:\n", "a.debt" => "", "b.other" => "") do |dir|
      report = run_scanners(dir)

      assert_equal %w[other], report[:scanners]
      assert_equal %w[b.other], paths(report)
    end
  end

  def test_only_overrides_the_configuration
    with_repo(".parrot" => "scanners:\n  other:\n", "a.debt" => "", "b.other" => "") do |dir|
      report = run_scanners(dir, only: %w[fake])

      assert_equal %w[fake], report[:scanners]
      assert_equal %w[a.debt], paths(report)
    end
  end

  def test_each_scanner_receives_only_its_own_settings
    config = "scanners:\n  fake:\n    mode: incomplete\n  other:\n"
    with_repo(".parrot" => config, "service.yaml" => "id: s\n") do |dir|
      assert_raises(Parrot::ScannerError) { run_scanners(dir) }
      assert_equal %w[other], run_scanners(dir, only: %w[other])[:scanners]
    end
  end

  def test_scanners_only_see_tracked_files
    with_repo("service.yaml" => "id: s\n", "tracked.debt" => "") do |dir|
      File.write(File.join(dir, "untracked.debt"), "")

      assert_equal %w[tracked.debt], paths(run_scanners(dir, only: %w[fake]))
    end
  end

  def test_an_empty_scanners_section_runs_nothing_and_fails
    with_repo(".parrot" => "scanners: {}\n") do |dir|
      error = assert_raises(Parrot::ScannerError) { run_scanners(dir) }

      assert_match(/no scanner to run/, error.message)
    end
  end

  def test_unknown_scanner_in_the_configuration_raises
    with_repo(".parrot" => "scanners:\n  nope:\n") do |dir|
      assert_raises(Parrot::ScannerError) { run_scanners(dir) }
    end
  end

  def test_unknown_scanner_in_only_raises
    with_repo do |dir|
      assert_raises(Parrot::ScannerError) { run_scanners(dir, only: %w[nope]) }
    end
  end
end
