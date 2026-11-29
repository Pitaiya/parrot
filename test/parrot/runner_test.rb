# frozen_string_literal: true

require "test_helper"

class RunnerTest < Minitest::Test
  TODAY = Date.new(2026, 11, 29)

  def with_repo(files)
    Dir.mktmpdir do |dir|
      files.each { |name, content| File.write(File.join(dir, name), content) }
      yield dir
    end
  end

  def run_scanner(dir, id = "fake", env: {}, base: nil)
    Parrot::Runner.new(root: dir, today: TODAY, env: env).run(id, base: base)
  end

  def test_builds_report_with_completed_findings
    files = { "service.yaml" => "id: billing\ncriticality: high\n", "one.debt" => "", "two.debt" => "" }
    with_repo(files) do |dir|
      report = run_scanner(dir)

      assert_equal 1, report[:schema_version]
      assert_equal "fake", report[:scanner]
      assert_equal({ id: "billing", criticality: "high", dependencies: [] }, report[:service])
      paths = report[:findings].map { |f| f[:location][:path] }

      assert_equal %w[one.debt two.debt], paths
      assert_equal "billing", report[:findings].first[:service_id]
      assert_equal "2026-11-29", report[:findings].first[:evidence][:today]
      assert_equal 64, report[:findings].first[:fingerprint].size
    end
  end

  def test_passes_config_section_to_scanner
    with_repo(".parrot" => "debt_analyzer:\n  mode: incomplete\n", "service.yaml" => "id: s\n") do |dir|
      assert_raises(Parrot::ScannerError) { run_scanner(dir) }
    end
  end

  def test_warns_when_service_has_no_id
    with_repo("a.debt" => "") do |dir|
      report = run_scanner(dir)

      assert(report[:warnings].any? { |w| w.include?("no id") })
    end
  end

  def test_includes_config_warnings
    with_repo("service.yaml" => "id: s\n") do |dir|
      report = run_scanner(dir)

      assert(report[:warnings].any? { |w| w.include?("no debt_analyzer configuration") })
    end
  end

  def test_rejects_scanner_that_does_not_return_an_array
    with_repo(".parrot" => "debt_analyzer:\n  mode: bad_return\n", "service.yaml" => "id: s\n") do |dir|
      assert_raises(Parrot::ScannerError) { run_scanner(dir) }
    end
  end

  def test_wraps_errors_raised_by_the_scanner
    with_repo(".parrot" => "debt_analyzer:\n  mode: raise\n", "service.yaml" => "id: s\n") do |dir|
      error = assert_raises(Parrot::ScannerError) { run_scanner(dir) }

      assert_match(/scanner 'fake' failed: boom/, error.message)
    end
  end

  def test_rejects_finding_with_bad_severity
    with_repo(".parrot" => "debt_analyzer:\n  mode: bad_severity\n", "service.yaml" => "id: s\n") do |dir|
      assert_raises(Parrot::ScannerError) { run_scanner(dir) }
    end
  end

  def test_unknown_scanner_raises
    with_repo({}) do |dir|
      assert_raises(Parrot::ScannerError) { run_scanner(dir, "nope") }
    end
  end
end
