# frozen_string_literal: true

require "test_helper"

class ApiToolDescriptionsTest < Minitest::Test
  OPERATIONS = %i[index show create update destroy].freeze
  ACTIONS = %i[add remove items addable].freeze
  TITLES = {
    add: "Add to list",
    remove: "Remove from list",
    items: "List items",
    addable: "List addable records"
  }.freeze
  FORBIDDEN = ["RecordingStudio::", "Path parameter", "List - "].freeze

  def test_every_tool_and_input_has_a_plain_description
    texts = description_texts

    assert_operator texts.size, :>, 10
    texts.each do |text|
      assert_kind_of String, text
      refute_empty text.strip, "blank description"
      FORBIDDEN.each { |phrase| refute_includes text, phrase }
    end
  end

  def test_section_intro_is_not_copied_onto_each_tool
    openapi = RecordingStudioLists::Api.type_openapi
    intro = openapi.dig(:tag, :description)

    assert_equal intro, openapi.fetch(:description)
    assert_includes intro, "Q3 launch coverage"
    refute_includes intro, "Named lists of recordings"
    OPERATIONS.each { |name| refute_includes openapi.dig(name, :description), "Q3 launch coverage" }
    ACTIONS.each do |name|
      docs = membership.public_send("#{name}_docs")
      refute_includes docs.fetch(:description), "Q3 launch coverage"
    end
  end

  def test_required_inputs_say_where_the_value_comes_from
    openapi = RecordingStudioLists::Api.type_openapi

    assert_includes openapi.dig(:details_schema, :properties, :name, :description), "name"
    assert_includes openapi.dig(:details_schema, :properties, :description, :description), "update"
    assert_includes parent_description(openapi), "parent"
    assert_equal ["Lists"], openapi.fetch(:tags)
    index_names = openapi.dig(:index, :parameters).map { |parameter| parameter.fetch(:name) }
    assert_includes index_names, "parent_id"
    assert_includes index_names, "recording_id"
    %w[q filter[name] filter[description]].each { |name| refute_includes index_names, name }
    parent_id = openapi.dig(:index, :parameters).find { |parameter| parameter.fetch(:name) == "parent_id" }
    refute parent_id.fetch(:required)
    assert_includes parent_id.fetch(:description), "Optional"
    assert_includes parent_id.fetch(:description), "connected workspace"
    assert_includes openapi.dig(:index, :description), "optional"
    assert_includes openapi.dig(:index, :description), "connected workspace"
    assert_includes openapi.dig(:create, :description), "optional"
    assert_includes openapi.dig(:create, :description), "connected workspace"
    assert_includes parent_description(openapi), "Optional"
    assert_includes parent_description(openapi), "connected workspace"
    %i[show update destroy].each do |name|
      assert_includes openapi.dig(name, :parameters, 0, :description), "index"
    end
    add_recording_id = membership.add_contract.dig(:fields, :recording_id, :description)
    assert_includes add_recording_id, "already have"
    refute_includes add_recording_id, "List addable records"
    refute_includes membership.add_docs.fetch(:description), "List addable records"
    assert_includes membership.remove_contract.dig(:fields, :recording_id, :description), "List items"
    ACTIONS.each do |name|
      assert_includes membership.public_send("#{name}_docs").dig(:parameters, 0, :description), "index"
    end
  end

  def test_membership_titles_are_the_action
    texts = string_values(RecordingStudioLists::Api.type_openapi)

    TITLES.each do |name, title|
      docs = membership.public_send("#{name}_docs")
      assert_equal title, docs.fetch(:title)
      assert_equal title, docs.fetch(:summary)
      texts.concat(string_values(docs))
      next unless %i[add remove].include?(name)

      texts.concat(string_values(membership.public_send("#{name}_contract")))
    end

    texts.each { |text| refute_includes text, "List - " }
    assert_equal ["Lists"], RecordingStudioLists::Api.type_openapi.fetch(:tags)
  end

  private

  def membership
    RecordingStudioLists::Api::MembershipActions
  end

  def parent_description(openapi)
    openapi.dig(:create, :request_body, :content, "application/json", :schema, :properties, :parent_id, :description)
  end

  def description_texts
    texts = []
    collect(RecordingStudioLists::Api.type_openapi, texts)
    ACTIONS.each do |name|
      collect(membership.public_send("#{name}_docs"), texts)
      collect(membership.public_send("#{name}_contract"), texts) if %i[add remove].include?(name)
    end
    texts
  end

  def string_values(value)
    texts = []
    collect_strings(value, texts)
    texts
  end

  def collect_strings(value, texts)
    case value
    when Hash
      value.each_value { |child| collect_strings(child, texts) }
    when Array
      value.each { |child| collect_strings(child, texts) }
    when String
      texts << value
    end
  end

  def collect(value, texts)
    case value
    when Hash
      value.each do |key, child|
        texts << child if key.to_s == "description" && child.is_a?(String)
        collect(child, texts)
      end
    when Array
      value.each { |child| collect(child, texts) }
    end
  end
end
