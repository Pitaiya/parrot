# frozen_string_literal: true

require "test_helper"

class ServiceTest < Minitest::Test
  def with_service_yaml(content)
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "service.yaml"), content) if content
      yield dir
    end
  end

  def test_reads_id_criticality_and_dependencies
    yaml = "id: billing\ncriticality: critical\ndependencies: [auth, ledger]\n"
    with_service_yaml(yaml) do |dir|
      service = Parrot::Service.load(dir)

      assert_equal "billing", service.id
      assert_equal "critical", service.criticality
      assert_equal %w[auth ledger], service.dependencies
    end
  end

  def test_defaults_when_file_is_missing
    with_service_yaml(nil) do |dir|
      service = Parrot::Service.load(dir)

      assert_nil service.id
      assert_equal "medium", service.criticality
      assert_empty service.dependencies
    end
  end

  def test_defaults_when_fields_are_absent
    with_service_yaml("schema_version: 1\n") do |dir|
      service = Parrot::Service.load(dir)

      assert_equal "medium", service.criticality
      assert_empty service.dependencies
    end
  end

  def test_rejects_unknown_criticality
    with_service_yaml("criticality: extreme\n") do |dir|
      assert_raises(Parrot::ConfigError) { Parrot::Service.load(dir) }
    end
  end

  def test_rejects_non_list_dependencies
    with_service_yaml("dependencies: auth\n") do |dir|
      assert_raises(Parrot::ConfigError) { Parrot::Service.load(dir) }
    end
  end

  def test_rejects_non_string_id
    with_service_yaml("id: 42\n") do |dir|
      assert_raises(Parrot::ConfigError) { Parrot::Service.load(dir) }
    end
  end
end
