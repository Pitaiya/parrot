# frozen_string_literal: true

require "test_helper"

class ConfigLoaderTest < Minitest::Test
  PARROT_YAML = <<~YAML
    scanners:
      debt:
        checks:
          - type: overdue-debt
      critic:
  YAML

  SERVICE_YAML = <<~YAML
    schema_version: 1
    id: example
    scanners:
      debt:
        checks:
          - type: missing-ci-workflow
  YAML

  def with_files(files)
    Dir.mktmpdir do |dir|
      files.each { |name, content| File.write(File.join(dir, name), content) }
      yield dir
    end
  end

  def load_config(dir)
    Parrot::Config::Loader.new(dir).load
  end

  def test_reads_parrot_file
    with_files(".parrot" => PARROT_YAML) do |dir|
      result = load_config(dir)

      assert_equal ".parrot", result.source
      assert_equal "overdue-debt", result.settings_for("debt")["checks"].first["type"]
      assert_empty result.warnings
    end
  end

  def test_lists_the_configured_scanners
    with_files(".parrot" => PARROT_YAML) do |dir|
      assert_equal %w[debt critic], load_config(dir).scanner_ids
    end
  end

  def test_a_scanner_listed_without_settings_has_none
    with_files(".parrot" => PARROT_YAML) do |dir|
      result = load_config(dir)

      assert_nil result.settings_for("critic")
      assert_nil result.settings_for("unlisted")
    end
  end

  def test_reads_section_from_service_yaml
    with_files("service.yaml" => SERVICE_YAML) do |dir|
      result = load_config(dir)

      assert_equal "service.yaml", result.source
      assert_equal "missing-ci-workflow", result.settings_for("debt")["checks"].first["type"]
      assert_empty result.warnings
    end
  end

  def test_parrot_file_wins_over_service_yaml_with_warning
    with_files(".parrot" => PARROT_YAML, "service.yaml" => SERVICE_YAML) do |dir|
      result = load_config(dir)

      assert_equal ".parrot", result.source
      assert_equal "overdue-debt", result.settings_for("debt")["checks"].first["type"]
      assert_equal 1, result.warnings.size
      assert_match(/using \.parrot/, result.warnings.first)
    end
  end

  def test_service_yaml_used_when_parrot_file_has_no_section
    with_files(".parrot" => "other: 1\n", "service.yaml" => SERVICE_YAML) do |dir|
      result = load_config(dir)

      assert_equal "service.yaml", result.source
      assert_empty result.warnings
    end
  end

  def test_no_configuration_returns_none_with_warning
    with_files({}) do |dir|
      result = load_config(dir)

      assert_equal :none, result.source
      assert_nil result.scanner_ids
      assert_equal 1, result.warnings.size
    end
  end

  def test_invalid_yaml_raises_config_error
    assert_config_error("scanners: [unclosed\n")
  end

  def test_non_mapping_top_level_raises_config_error
    assert_config_error("- a\n- b\n")
  end

  def test_yaml_aliases_are_rejected
    assert_config_error("base: &b {x: 1}\nscanners: *b\n")
  end

  def test_scanners_must_be_a_mapping
    assert_config_error("scanners:\n  - debt\n")
  end

  def test_scanner_settings_must_be_a_mapping_or_empty
    assert_config_error("scanners:\n  debt: yes please\n")
  end

  private

  def assert_config_error(yaml)
    with_files(".parrot" => yaml) do |dir|
      assert_raises(Parrot::ConfigError) { load_config(dir) }
    end
  end
end
