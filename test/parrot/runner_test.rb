# frozen_string_literal: true

require "test_helper"

class RunnerTest < Minitest::Test
  TODAY = Date.new(2026, 11, 29)

  def run_scanners(dir, only: [], env: {}, base: nil)
    Parrot::Runner.new(root: dir, today: TODAY, env: env).run(only: only, base: base)
  end

  def test_builds_report_with_completed_findings
    files = { "service.yaml" => "id: billing\ncriticality: high\n", "one.debt" => "", "two.debt" => "" }
    with_repo(files) do |dir|
      report = run_scanners(dir, only: %w[fake])

      assert_equal 1, report[:schema_version]
      assert_equal %w[fake], report[:scanners]
      assert_equal({ id: "billing", criticality: "high", dependencies: [] }, report[:service])
      assert_equal %w[one.debt two.debt], paths(report)
      assert_equal "billing", report[:findings].first[:service_id]
      assert_equal "2026-11-29", report[:findings].first[:evidence][:today]
      assert_equal 64, report[:findings].first[:fingerprint].size
    end
  end

  def test_warns_when_service_has_no_id
    with_repo("a.debt" => "") do |dir|
      assert(run_scanners(dir)[:warnings].any? { |w| w.include?("no id") })
    end
  end

  def test_includes_config_warnings
    with_repo("service.yaml" => "id: s\n") do |dir|
      assert(run_scanners(dir)[:warnings].any? { |w| w.include?("no scanners configuration") })
    end
  end

  def test_rejects_scanner_that_does_not_return_an_array
    assert_scanner_error("bad_return")
  end

  def test_rejects_finding_with_bad_severity
    assert_scanner_error("bad_severity")
  end

  def test_rejects_finding_with_missing_fields
    assert_scanner_error("incomplete")
  end

  def test_wraps_errors_raised_by_the_scanner
    with_repo(".parrot" => "scanners:\n  fake:\n    mode: raise\n", "service.yaml" => "id: s\n") do |dir|
      error = assert_raises(Parrot::ScannerError) { run_scanners(dir) }

      assert_match(/scanner 'fake' failed: boom/, error.message)
    end
  end

  def test_fails_clearly_when_the_directory_is_not_a_git_checkout
    Dir.mktmpdir do |dir|
      assert_raises(Parrot::CheckoutError) { run_scanners(dir, only: %w[fake]) }
    end
  end

  private

  def paths(report)
    report[:findings].map { |finding| finding[:location][:path] }
  end

  def assert_scanner_error(mode)
    with_repo(".parrot" => "scanners:\n  fake:\n    mode: #{mode}\n", "service.yaml" => "id: s\n") do |dir|
      assert_raises(Parrot::ScannerError) { run_scanners(dir) }
    end
  end
end
