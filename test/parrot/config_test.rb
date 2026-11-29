# frozen_string_literal: true

require "test_helper"

class ConfigLoaderTest < Minitest::Test
  PITAIYA_YAML = <<~YAML
    debt_analyzer:
      checks:
        - type: todo_age
  YAML

  SERVICE_YAML = <<~YAML
    schema_version: 1
    id: example
    debt_analyzer:
      checks:
        - type: outdated_dependencies
  YAML

  def with_repo(files)
    Dir.mktmpdir do |dir|
      files.each { |name, content| File.write(File.join(dir, name), content) }
      yield dir
    end
  end

  def load_config(dir)
    Parrot::Config::Loader.new(dir).load
  end

  def test_reads_pitaiya_file
    with_repo(".pitaiya" => PITAIYA_YAML) do |dir|
      result = load_config(dir)

      assert_equal ".pitaiya", result.source
      assert_equal "todo_age", result.debt_analyzer["checks"].first["type"]
      assert_empty result.warnings
    end
  end

  def test_reads_section_from_service_yaml
    with_repo("service.yaml" => SERVICE_YAML) do |dir|
      result = load_config(dir)

      assert_equal "service.yaml", result.source
      assert_equal "outdated_dependencies", result.debt_analyzer["checks"].first["type"]
      assert_empty result.warnings
    end
  end

  def test_pitaiya_wins_over_service_yaml_with_warning
    with_repo(".pitaiya" => PITAIYA_YAML, "service.yaml" => SERVICE_YAML) do |dir|
      result = load_config(dir)

      assert_equal ".pitaiya", result.source
      assert_equal "todo_age", result.debt_analyzer["checks"].first["type"]
      assert_equal 1, result.warnings.size
      assert_match(/using \.pitaiya/, result.warnings.first)
    end
  end

  def test_service_yaml_used_when_pitaiya_has_no_section
    with_repo(".pitaiya" => "other: 1\n", "service.yaml" => SERVICE_YAML) do |dir|
      result = load_config(dir)

      assert_equal "service.yaml", result.source
      assert_empty result.warnings
    end
  end

  def test_no_configuration_returns_none_with_warning
    with_repo({}) do |dir|
      result = load_config(dir)

      assert_equal :none, result.source
      assert_nil result.debt_analyzer
      assert_equal 1, result.warnings.size
    end
  end

  def test_invalid_yaml_raises_config_error
    with_repo(".pitaiya" => "debt_analyzer: [unclosed\n") do |dir|
      assert_raises(Parrot::ConfigError) { load_config(dir) }
    end
  end

  def test_non_mapping_top_level_raises_config_error
    with_repo(".pitaiya" => "- a\n- b\n") do |dir|
      assert_raises(Parrot::ConfigError) { load_config(dir) }
    end
  end

  def test_yaml_aliases_are_rejected
    yaml = "base: &b {x: 1}\ndebt_analyzer: *b\n"
    with_repo(".pitaiya" => yaml) do |dir|
      assert_raises(Parrot::ConfigError) { load_config(dir) }
    end
  end
end
