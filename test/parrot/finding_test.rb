# frozen_string_literal: true

require "test_helper"

class FindingTest < Minitest::Test
  SERVICE = Parrot::Service.new("billing", "high", ["auth"])

  def raw(overrides = {})
    {
      check: "overdue-debt",
      severity: "medium",
      title: "Debt past due",
      message: "Due on 2026-01-30",
      location: { path: "src/a.rb", line: 10 },
      key: "Remove the legacy adapter",
      evidence: { due_on: "2026-01-30" }
    }.merge(overrides)
  end

  def complete_all(*raw_findings, service: SERVICE)
    Parrot::Finding.complete_all(raw_findings, scanner_id: "debt", service: service)
  end

  def complete(raw_finding, service: SERVICE)
    complete_all(raw_finding, service: service).first
  end

  def test_adds_service_facts_and_source
    finding = complete(raw)

    assert_equal "billing", finding[:service_id]
    assert_equal "high", finding[:criticality]
    assert_equal ["auth"], finding[:dependencies]
    assert_equal({ scanner: "debt" }, finding[:source])
    assert_equal({ path: "src/a.rb", line: 10 }, finding[:location])
  end

  def test_fingerprint_ignores_line_number
    first = complete(raw)
    moved = complete(raw(location: { path: "src/a.rb", line: 99 }))

    assert_equal first[:fingerprint], moved[:fingerprint]
  end

  def test_fingerprint_changes_with_path_key_check_and_service
    base = complete(raw)[:fingerprint]

    refute_equal base, complete(raw(location: { path: "src/b.rb" }))[:fingerprint]
    refute_equal base, complete(raw(key: "other"))[:fingerprint]
    refute_equal base, complete(raw(check: "other"))[:fingerprint]
    refute_equal base, complete(raw, service: Parrot::Service.new("ledger", "high", []))[:fingerprint]
  end

  def test_repeated_findings_get_distinct_fingerprints
    first, second, third = complete_all(raw, raw, raw)

    assert_equal complete(raw)[:fingerprint], first[:fingerprint]
    assert_equal 3, [first, second, third].map { |finding| finding[:fingerprint] }.uniq.size
  end

  def test_repetitions_do_not_change_findings_that_were_already_there
    other = raw(key: "other")
    before = complete_all(raw, other).map { |finding| finding[:fingerprint] }
    after = complete_all(raw, raw, other).map { |finding| finding[:fingerprint] }

    assert_equal before.first, after.first
    assert_equal before.last, after.last
  end

  def test_accepts_string_keys
    finding = complete(raw.transform_keys(&:to_s).merge("location" => { "path" => "x.rb", "line" => 1 }))

    assert_equal "x.rb", finding[:location][:path]
  end

  def test_rejects_missing_fields
    error = assert_raises(Parrot::ScannerError) { complete(raw.except(:key, :title)) }

    assert_match(/missing: title, key/, error.message)
  end

  def test_rejects_invalid_severity
    assert_raises(Parrot::ScannerError) { complete(raw(severity: "urgent")) }
  end

  def test_rejects_location_without_path
    assert_raises(Parrot::ScannerError) { complete(raw(location: { line: 3 })) }
  end

  def test_rejects_non_hash_finding
    assert_raises(Parrot::ScannerError) { complete("nope") }
  end
end
