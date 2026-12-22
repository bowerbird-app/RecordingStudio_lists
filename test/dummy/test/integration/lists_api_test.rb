# frozen_string_literal: true

require "test_helper"

class ListsApiTest < ActionDispatch::IntegrationTest
  RECORDING_FIELDS = %w[id type root_id parent_id created_at updated_at name description contains editable].freeze

  setup do
    @user = User.create!(
      email: "lists-api-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
    @root = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "Lists API #{SecureRandom.hex(4)}"),
      actor: @user
    )
    grant_owner_access!(actor: @user, recording: @root)
    @page = record_page(@root, "Member")
    @list = RecordingStudio::Lists.create(parent: @root, name: "Reading", description: "Magazines", actor: @user)
    @edit_token, @edit_client = issue_token(role: :edit)
    @view_token, = issue_token(role: :view)
  end

  test "edit token can create show update list items and delete" do
    post "/recording_studio_api/api/v1/lists",
         headers: json_headers(@edit_token),
         params: { parent_id: @root.id, name: "Shelf", description: "Notes" },
         as: :json
    assert_response :created
    created_id = response.parsed_body.fetch("id")
    assert_equal "Shelf", response.parsed_body.fetch("name")

    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id }
    assert_response :success
    names = response.parsed_body.fetch("records").map { |record| record.fetch("name") }
    assert_includes names, "Reading"
    assert_includes names, "Shelf"

    get "/recording_studio_api/api/v1/lists/#{created_id}", headers: json_headers(@edit_token)
    assert_response :success
    assert_equal "Shelf", response.parsed_body.fetch("name")

    patch "/recording_studio_api/api/v1/lists/#{created_id}",
          headers: json_headers(@edit_token),
          params: { name: "Edited", description: "Kept" },
          as: :json
    assert_response :success
    assert_equal "Edited", response.parsed_body.fetch("name")

    post "/recording_studio_api/api/v1/lists/#{created_id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: @page.id },
         as: :json
    assert_response :success

    get "/recording_studio_api/api/v1/lists/#{created_id}/actions/list_items", headers: json_headers(@edit_token)
    assert_response :success
    item_ids = response.parsed_body.fetch("records").map { |record| record.fetch("id") }
    assert_includes item_ids, @page.id

    post "/recording_studio_api/api/v1/lists/#{created_id}/actions/list_remove",
         headers: json_headers(@edit_token),
         params: { recording_id: @page.id },
         as: :json
    assert_response :success
    refute_includes RecordingStudio::Lists.items(created_id).map(&:id), @page.id

    delete "/recording_studio_api/api/v1/lists/#{created_id}", headers: json_headers(@edit_token)
    assert_response :success
    refute RecordingStudio::Recording.exists?(created_id)
  end

  test "view token can show and is forbidden from writes" do
    get "/recording_studio_api/api/v1/lists/#{@list.id}", headers: json_headers(@view_token)
    assert_response :success

    get "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_items", headers: json_headers(@view_token)
    assert_response :success

    post "/recording_studio_api/api/v1/lists",
         headers: json_headers(@view_token),
         params: { parent_id: @root.id, name: "Denied" },
         as: :json
    assert_response :forbidden

    patch "/recording_studio_api/api/v1/lists/#{@list.id}",
          headers: json_headers(@view_token),
          params: { name: "Taken" },
          as: :json
    assert_response :forbidden
    assert_equal "Reading", @list.reload.name

    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_add",
         headers: json_headers(@view_token),
         params: { recording_id: @page.id },
         as: :json
    assert_response :forbidden

    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_remove",
         headers: json_headers(@view_token),
         params: { recording_id: @page.id },
         as: :json
    assert_response :forbidden

    delete "/recording_studio_api/api/v1/lists/#{@list.id}", headers: json_headers(@view_token)
    assert_response :forbidden
    assert RecordingStudio::Recording.exists?(@list.id)
  end

  test "a list in another workspace is not found" do
    other_root = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "Other #{SecureRandom.hex(4)}"),
      actor: @user
    )
    other_user = User.create!(
      email: "lists-api-other-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
    grant_owner_access!(actor: other_user, recording: other_root)
    other_list = RecordingStudio::Lists.create(parent: other_root, name: "Elsewhere", actor: other_user)

    get "/recording_studio_api/api/v1/lists/#{other_list.id}", headers: json_headers(@edit_token)
    assert_response :not_found

    patch "/recording_studio_api/api/v1/lists/#{other_list.id}",
          headers: json_headers(@edit_token),
          params: { name: "Stolen" },
          as: :json
    assert_response :not_found
    assert_equal "Elsewhere", other_list.reload.name

    post "/recording_studio_api/api/v1/lists/#{other_list.id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: @page.id },
         as: :json
    assert_response :not_found
  end

  test "add enforces readable no-self and lock through the gem" do
    foreign = unreadable_foreign_page

    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: @list.id },
         as: :json
    assert_response :unprocessable_entity
    assert_includes response.body, "A list can't contain itself."

    missing_id = SecureRandom.uuid
    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: missing_id },
         as: :json
    assert_response :unprocessable_entity
    missing_status = response.status
    missing_body = response.body
    assert_includes missing_body, RecordingStudio::Lists::MissingTarget.new.message
    refute_includes missing_body, "You can't add that."

    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: foreign.id },
         as: :json
    assert_equal missing_status, response.status
    assert_equal missing_body, response.body
    assert_includes response.body, RecordingStudio::Lists::MissingTarget.new.message
    refute_includes response.body, "You can't add that."

    readable = readable_foreign_page
    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: readable.id },
         as: :json
    assert_response :success
    assert_includes RecordingStudio::Lists.items(@list, actor: @edit_client).map(&:id), readable.id
    rows = list_rows(recording_id: readable.id)
    assert_equal true, rows.fetch(@list.id).fetch("contains")

    first = record_page(@root, "First")
    second = record_page(@root, "Second")
    threads = [
      Thread.new { add_member(@list.id, first.id, @edit_token) },
      Thread.new { add_member(@list.id, second.id, @edit_token) }
    ]
    statuses = threads.map(&:value)
    assert(statuses.all? { |status| status == 200 })
    ids = RecordingStudio::Lists.items(@list, actor: @edit_client).map(&:id)
    assert_includes ids, first.id
    assert_includes ids, second.id
    assert_includes ids, readable.id
  end

  test "create with a list parent returns 422 ParentNotAllowed" do
    post "/recording_studio_api/api/v1/lists",
         headers: json_headers(@edit_token),
         params: { parent_id: @list.id, name: "Nested" },
         as: :json
    assert_response :unprocessable_entity
    assert_includes response.body, RecordingStudio::Lists::ParentNotAllowed.new.message
  end

  test "index without parent_id lists lists under the connected workspace" do
    get "/recording_studio_api/api/v1/lists", headers: json_headers(@edit_token)
    assert_response :success
    ids = response.parsed_body.fetch("records").map { |record| record.fetch("id") }
    assert_includes ids, @list.id
  end

  test "index with an explicit parent_id still lists that parent" do
    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id }
    assert_response :success
    ids = response.parsed_body.fetch("records").map { |record| record.fetch("id") }
    assert_includes ids, @list.id

    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: SecureRandom.uuid }
    assert_response :not_found
    assert_includes response.body, "Parent resource was not found"
  end

  test "create without parent_id puts the list under the connected workspace" do
    post "/recording_studio_api/api/v1/lists",
         headers: json_headers(@edit_token),
         params: { name: "From workspace" },
         as: :json
    assert_response :created
    assert_equal @root.id, response.parsed_body.fetch("parent_id")
    assert_equal @root.id, response.parsed_body.fetch("root_id")

    post "/recording_studio_api/api/v1/lists",
         headers: json_headers(@edit_token),
         params: { parent_id: "", name: "Blank parent" },
         as: :json
    assert_response :created
    assert_equal @root.id, response.parsed_body.fetch("parent_id")

    post "/recording_studio_api/api/v1/lists",
         headers: json_headers(@edit_token),
         params: { parent_id: @root.id, name: "Explicit parent" },
         as: :json
    assert_response :created
    assert_equal @root.id, response.parsed_body.fetch("parent_id")

    elsewhere = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "Other lists #{SecureRandom.hex(4)}"),
      actor: @user
    )
    post "/recording_studio_api/api/v1/lists",
         headers: json_headers(@edit_token),
         params: { parent_id: elsewhere.id, name: "Cross root" },
         as: :json
    assert_response :not_found
    assert_includes response.body, "Parent resource was not found"
  end

  test "index without parent_id still requires parent_id when the connected workspace is missing" do
    context = Object.new
    def context.parent_id
      nil
    end

    def context.request_params
      {}
    end

    def context.params
      {}
    end

    def context.scoped_recordings
      RecordingStudio::Recording.none
    end

    def context.root_recording
      nil
    end

    error = assert_raises(RecordingStudioApi::InvalidActionInputError) do
      RecordingStudioLists::Api::ListResource.parent_recording(context, default_id: nil)
    end
    assert_includes error.message, "parent_id is required"

    error = assert_raises(RecordingStudioApi::InvalidActionInputError) do
      RecordingStudioLists::Api::ListResource.connected_parent_recording(context)
    end
    assert_includes error.message, "parent_id is required"
  end

  test "index recording_id sets contains and rejects a target add would reject" do
    shelf = RecordingStudio::Lists.create(parent: @root, name: "Shelf", actor: @user)

    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id }
    assert_response :success
    assert(response.parsed_body.fetch("records").none? { |row| row.key?("contains") })
    assert(response.parsed_body.fetch("records").none? { |row| row.key?("editable") })

    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: @page.id },
         as: :json
    assert_response :success
    assert_equal true, response.parsed_body.fetch("contains")

    rows = list_rows(recording_id: @page.id)
    assert_equal true, rows.fetch(@list.id).fetch("contains")
    assert_equal false, rows.fetch(shelf.id).fetch("contains")
    rows.each_value { |row| assert_includes [true, false], row.fetch("contains") }
    rows.each_value { |row| assert_equal true, row.fetch("editable") }

    get "/recording_studio_api/api/v1/lists/#{@list.id}", headers: json_headers(@edit_token)
    assert_response :success
    refute response.parsed_body.key?("contains")
    refute response.parsed_body.key?("editable")

    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id, recording_id: @list.id }
    assert_response :unprocessable_entity
    assert_includes response.body, "A list can't contain itself."

    child = @list.child_recordings.find { |recording| recording.recordable.item_recording_id == @page.id }
    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id, recording_id: child.id }
    assert_response :unprocessable_entity
    assert_includes response.body, "That can't go on a list."

    missing_id = SecureRandom.uuid
    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id, recording_id: missing_id }
    assert_response :not_found
    missing_status = response.status
    missing_body = response.body
    assert_includes missing_body, "Resource was not found"
    refute_includes missing_body, "You can't add that."

    foreign = unreadable_foreign_page
    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id, recording_id: foreign.id }
    assert_equal missing_status, response.status
    assert_equal missing_body, response.body
    assert_includes response.body, "Resource was not found"
    refute_includes response.body, "You can't add that."
  end

  test "index contains is a boolean for a view-only list" do
    shelf = RecordingStudio::Lists.create(parent: @root, name: "Shelf", actor: @user)
    RecordingStudio::Lists.add(@list, @page, actor: @user)
    rows = list_rows(recording_id: @page.id, token: @view_token)

    assert_equal true, rows.fetch(@list.id).fetch("contains")
    assert_equal false, rows.fetch(shelf.id).fetch("contains")
    rows.each_value { |row| assert_includes [true, false], row.fetch("contains") }
    rows.each_value { |row| assert_equal false, row.fetch("editable") }

    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_add",
         headers: json_headers(@view_token),
         params: { recording_id: @page.id },
         as: :json
    assert_response :forbidden
  end

  test "index editable is true only for lists the actor can edit" do
    shelf = RecordingStudio::Lists.create(parent: @root, name: "Shelf", actor: @user)
    view_rows = list_rows(recording_id: @page.id, token: @view_token)
    edit_rows = list_rows(recording_id: @page.id, token: @edit_token)

    assert_equal false, view_rows.fetch(@list.id).fetch("editable")
    assert_equal false, view_rows.fetch(shelf.id).fetch("editable")
    assert_equal true, edit_rows.fetch(@list.id).fetch("editable")
    assert_equal true, edit_rows.fetch(shelf.id).fetch("editable")
  end

  test "generated openapi keeps list_items and list_addable as records and shows contains" do
    document = RecordingStudioApi.openapi_document(version: "v1")
    assert_records_only(document, "/recording_studio_api/api/v1/lists/{id}/actions/list_items")

    index = document.dig(:paths, "/recording_studio_api/api/v1/lists", "get")
    assert index_record_properties(index).key?("contains")
    assert index_record_properties(index).key?("editable")

    register_operations_lists!
    operations = RecordingStudioApi.openapi_document(version: "v1", api: :operations)
    assert_records_only(operations, "/recording_studio_api/apis/operations/v1/lists/{id}/actions/list_addable")
  end

  test "list index contract publishes recording_id and contains" do
    lookup = RecordingStudioApi.lookup(
      api: :public,
      recordable_type: "RecordingStudio::Lists::List",
      operation: :index
    )
    field = lookup.input_contract[:recording_id] || lookup.input_contract["recording_id"]
    assert field
    refute field[:required] || field["required"]
    assert_includes field[:description] || field["description"], "contains"
    assert_includes field[:description] || field["description"], "editable"

    show = RecordingStudioApi.lookup(
      api: :public,
      recordable_type: "RecordingStudio::Lists::List",
      operation: :show
    )
    refute show.input_contract.key?(:recording_id)
    refute show.input_contract.key?("recording_id")

    contains_field = index_lookup_record_properties(lookup.output_schema).fetch("contains")
    assert_includes schema_value(contains_field, "description"), "recording_id"

    document = RecordingStudioApi.openapi_document(version: "v1")
    index = document.dig(:paths, "/recording_studio_api/api/v1/lists", "get")
    names = index.fetch(:parameters).map { |parameter| parameter["name"] || parameter[:name] }
    assert_includes names, "recording_id"
    contains = index_record_properties(index).fetch("contains")
    assert_includes contains["description"] || contains[:description], "recording_id"
    editable = index_record_properties(index).fetch("editable")
    assert_includes editable["description"] || editable[:description], "recording_id"
    refute_includes contains["description"] || contains[:description], "null"
    refute_equal true, contains["nullable"] || contains[:nullable]
    refute_equal true, contains["required"] || contains[:required]
  end

  test "list responses match the declared output schema" do
    type = "RecordingStudio::Lists::List"
    blank = RecordingStudio::Lists.create(parent: @root, name: "Untitled", description: nil, actor: @user)

    get "/recording_studio_api/api/v1/lists/#{@list.id}", headers: json_headers(@edit_token)
    assert_response :success
    assert_output_schema(type, :show)

    get "/recording_studio_api/api/v1/lists/#{blank.id}", headers: json_headers(@edit_token)
    assert_response :success
    assert_nil response.parsed_body.fetch("description")
    assert_output_schema(type, :show)

    post "/recording_studio_api/api/v1/lists",
         headers: json_headers(@edit_token),
         params: { parent_id: @root.id, name: "Shelf", description: "Notes" },
         as: :json
    assert_response :created
    created_id = response.parsed_body.fetch("id")
    assert_output_schema(type, :create)

    patch "/recording_studio_api/api/v1/lists/#{created_id}",
          headers: json_headers(@edit_token),
          params: { name: "Edited", description: "Kept" },
          as: :json
    assert_response :success
    assert_output_schema(type, :update)

    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id }
    assert_response :success
    untitled = response.parsed_body.fetch("records").find { |row| row.fetch("id") == blank.id }
    assert_nil untitled.fetch("description")
    refute untitled.key?("contains")
    refute untitled.key?("editable")
    assert_output_schema(type, :index)

    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id, recording_id: @page.id }
    assert_response :success
    member = response.parsed_body.fetch("records").find { |row| row.fetch("id") == @list.id }
    assert_includes [ true, false ], member.fetch("contains")
    assert_includes [ true, false ], member.fetch("editable")
    assert_output_schema(type, :index)

    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id, count: true }
    assert_response :success
    assert_kind_of Integer, response.parsed_body.fetch("total_count")
    assert_output_schema(type, :index, count: true)
  end

  test "index excludes a list the actor cannot view" do
    other_root = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "Hidden #{SecureRandom.hex(4)}"),
      actor: @user
    )
    other_user = User.create!(
      email: "lists-api-hidden-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
    grant_owner_access!(actor: other_user, recording: other_root)
    hidden = RecordingStudio::Lists.create(parent: other_root, name: "Hidden #{SecureRandom.hex(4)}", actor: other_user)

    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id }
    assert_response :success
    ids = response.parsed_body.fetch("records").map { |record| record.fetch("id") }
    assert_includes ids, @list.id
    refute_includes ids, hidden.id
    assert_includes RecordingStudio::Lists.lists(other_root).map(&:id), hidden.id
    assert_empty RecordingStudioLists::AccessibleLists.for(
      actor: @user, parent: other_root, minimum_role: :view
    )
  end

  test "another orderable type does not get list membership actions" do
    page = record_page(@root, "Orderable page")

    assert_nil RecordingStudioApi.capability_action(:list_addable)

    RecordingStudioLists::Api::CAPABILITY_ACTIONS.each do |action|
      registration = RecordingStudioApi.capability_action(action)
      refute registration.applicable_to?("Page"), "#{action} leaked to Page"
      refute RecordingStudioApi.capability_action_enabled_for?(registration, "Page"),
             "#{action} enabled for Page"
      assert registration.applicable_to?("RecordingStudio::Lists::List")
    end

    post "/recording_studio_api/api/v1/pages/#{page.id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: @list.id },
         as: :json
    assert_response :unprocessable_entity
  end

  test "writes reject a missing parent, a blank name, and a missing member" do
    post "/recording_studio_api/api/v1/lists",
         headers: json_headers(@edit_token),
         params: { parent_id: @root.id, name: "   " },
         as: :json
    assert_response :unprocessable_entity
    assert_includes response.body, "Name can't be blank."

    patch "/recording_studio_api/api/v1/lists/#{@list.id}",
          headers: json_headers(@edit_token),
          params: { name: "" },
          as: :json
    assert_response :unprocessable_entity
    assert_equal "Reading", @list.reload.name

    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: SecureRandom.uuid },
         as: :json
    assert_response :unprocessable_entity
    assert_includes response.body, "Pick something to add."

    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_remove",
         headers: json_headers(@edit_token),
         params: { recording_id: @page.id },
         as: :json
    assert_response :unprocessable_entity
    assert_includes response.body, "That isn't on this list."
    assert_empty RecordingStudio::Lists.items(@list)

    item = RecordingStudio::Lists.add(@list, @page, actor: @user)
    child = @list.child_recordings.find { |recording| recording.recordable.item_recording_id == item.id }
    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: child.id },
         as: :json
    assert_response :unprocessable_entity
    assert_includes response.body, "That can't go on a list."

    post "/recording_studio_api/api/v1/lists",
         headers: json_headers(@edit_token),
         params: { parent_id: SecureRandom.uuid, name: "Lost" },
         as: :json
    assert_response :not_found
    assert_includes response.body, "Parent resource was not found"
  end

  test "registered list tools and inputs keep plain descriptions" do
    catalog = RecordingStudioApi.documentation_catalog(version: "v1")
    section = catalog.fetch(:resources).find { |entry| entry.fetch(:recordable_type) == "RecordingStudio::Lists::List" }
    endpoints = section.fetch(:endpoints)
    texts = []
    endpoints.each { |endpoint| collect_descriptions(endpoint, texts) }

    assert_includes endpoints.map { |endpoint| endpoint.fetch(:action) }, "resources#index"
    assert(endpoints.any? { |endpoint| endpoint.fetch(:path).end_with?("/actions/list_add") })
    assert(endpoints.any? { |endpoint| endpoint.fetch(:path).end_with?("/actions/list_items") })
    texts.each do |text|
      refute_empty text.strip
      refute_includes text, "RecordingStudio::"
      refute_includes text, "Path parameter"
    end
    document = RecordingStudioApi.openapi_document(version: "v1")
    index = document.dig(:paths, "/recording_studio_api/api/v1/lists", "get")
    assert_includes index.fetch(:description), "paged"
    registration = RecordingStudioApi.recordable_registration_for("RecordingStudio::Lists::List")
    assert_equal ["Lists"], registration.openapi.fetch(:tags)
    index_names = registration.openapi.dig(:index, :parameters).map { |parameter| parameter.fetch(:name) }
    assert_includes index_names, "parent_id"
    assert_includes index_names, "recording_id"
    %w[q filter[name] filter[description]].each { |name| refute_includes index_names, name }
    parameters = index.fetch(:parameters)
    assert_includes parameters.map { |parameter| parameter.fetch("name") }, "parent_id"
    assert_includes parameters.map { |parameter| parameter.fetch("name") }, "recording_id"
    count = parameters.find { |parameter| parameter.fetch("name") == "count" }
    refute_includes count.fetch("description"), "not loaded"
    add = document.dig(:paths, "/recording_studio_api/api/v1/lists/{id}/actions/list_add", "post")
    recording_id = add.dig(:requestBody, :content, "application/json", :schema, :properties, "recording_id")
    recording_description = recording_id[:description] || recording_id["description"]
    assert_includes recording_description, "already have"
    refute_includes recording_description, "List addable records"
    list_id = add.fetch(:parameters).find { |parameter| (parameter["name"] || parameter[:name]) == "id" }
    assert_includes list_id["description"] || list_id[:description], "index"
    assert_membership_titles(document)
    assert_resource_titles(document)
    assert_no_type_first_list_copy(document)
  end

  test "index paginates with limit and pagination_token" do
    extra = RecordingStudio::Lists.create(parent: @root, name: "Also #{SecureRandom.hex(4)}", actor: @user)
    expected_ids = [@list.id, extra.id].sort

    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: { parent_id: @root.id, limit: 1 }
    assert_response :success
    first_payload = response.parsed_body
    first_ids = first_payload.fetch("records").map { |record| record.fetch("id") }
    first_meta = first_payload.fetch("meta")
    assert_equal 1, first_ids.size
    refute_nil first_meta.fetch("next_pagination_token")

    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(@edit_token),
        params: {
          parent_id: @root.id,
          limit: 1,
          pagination_token: first_meta.fetch("next_pagination_token")
        }
    assert_response :success
    second_payload = response.parsed_body
    second_ids = second_payload.fetch("records").map { |record| record.fetch("id") }
    assert_equal 1, second_ids.size
    assert_equal expected_ids, (first_ids + second_ids).sort
    assert_nil second_payload.fetch("meta").fetch("next_pagination_token")
  end

  test "public OpenAPI and documentation catalog omit list_addable" do
    document = RecordingStudioApi.openapi_document(version: "v1", api: :public)
    catalog = RecordingStudioApi.documentation_catalog(version: "v1", api: :public)
    registration = RecordingStudioApi.recordable_registration_for("RecordingStudio::Lists::List", api: :public)

    assert_empty paths_named(document, "list_addable")
    refute catalog_paths(catalog).any? { |path| path.include?("list_addable") }
    refute_includes Array(registration.capability_actions).map(&:to_sym), :list_addable
    assert_nil RecordingStudioApi.capability_action(:list_addable, api: :public)

    get "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_addable", headers: json_headers(@edit_token)
    assert_response :unprocessable_entity
    assert_equal "unsupported_action", response.parsed_body.dig("error", "code")
    assert_includes response.parsed_body.dig("error", "message"), "list_addable"
  end

  test "register! skips the operations API and leaves the public API" do
    RecordingStudioApi.configuration.api(:operations)
    before = RecordingStudioApi.recordable_registration_for("RecordingStudio::Lists::List", api: :operations)
    RecordingStudioLists::Api.register!

    assert_same before, RecordingStudioApi.recordable_registration_for("RecordingStudio::Lists::List", api: :operations)
    assert RecordingStudioApi.recordable_registration_for("RecordingStudio::Lists::List", api: :public)
    assert_nil RecordingStudioApi.capability_action(:list_addable, api: :public)
  end

  test "register_api still serves list_addable on operations" do
    register_operations_lists!
    document = RecordingStudioApi.openapi_document(version: "v1", api: :operations)
    catalog = RecordingStudioApi.documentation_catalog(version: "v1", api: :operations)
    registration = RecordingStudioApi.recordable_registration_for("RecordingStudio::Lists::List", api: :operations)
    action = RecordingStudioApi.capability_action(:list_addable, api: :operations)
    addable_paths = paths_named(document, "list_addable")

    assert_includes Array(registration.capability_actions).map(&:to_sym), :list_addable
    assert action.applicable_to?("RecordingStudio::Lists::List")
    refute action.applicable_to?("Page")
    assert_equal [ "List addable records" ], addable_paths.map { |path| path.fetch(:summary) }
    assert catalog_paths(catalog).any? { |path| path.include?("/actions/list_addable") }

    get "/recording_studio_api/apis/operations/v1/lists/#{@list.id}/actions/list_addable",
        headers: json_headers(@view_token)
    assert_response :unauthorized

    get "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_addable", headers: json_headers(@edit_token)
    assert_response :unprocessable_entity
  end

  test "membership actions publish response schemas that match their bodies" do
    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_add",
         headers: json_headers(@edit_token),
         params: { recording_id: @page.id },
         as: :json
    assert_response :success
    assert_equal true, response.parsed_body.fetch("contains")
    assert_membership_schema(:list_add, response.parsed_body)

    get "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_items", headers: json_headers(@edit_token)
    assert_response :success
    assert_membership_schema(:list_items, response.parsed_body)

    post "/recording_studio_api/api/v1/lists/#{@list.id}/actions/list_remove",
         headers: json_headers(@edit_token),
         params: { recording_id: @page.id },
         as: :json
    assert_response :success
    assert_equal false, response.parsed_body.fetch("contains")
    assert_membership_schema(:list_remove, response.parsed_body)

    register_operations_lists!
    document = RecordingStudioApi.openapi_document(version: "v1", api: :operations)
    assert_records_only(document, "/recording_studio_api/apis/operations/v1/lists/{id}/actions/list_addable")
  end

  private

  def assert_membership_schema(action_name, body, api: :public)
    schema = membership_response_schema(action_name, api: api)
    properties = schema_properties(schema)

    assert_equal "object", schema_value(schema, "type")
    refute_empty properties
    assert_equal body.keys.sort, properties.keys.map(&:to_s).sort
    required = Array(schema_value(schema, "required")).map(&:to_s)
    assert_empty required - body.keys

    example = stringify_keys(schema_value(schema, "example"))
    refute_empty example
    assert_equal body.keys.sort, example.keys.sort
    assert_equal example, stringify_keys(membership_response_example(action_name, api: api))
    assert_equal body.fetch("type"), example.fetch("type") if body.key?("type")

    lookup = RecordingStudioApi.lookup(
      api: api,
      recordable_type: "RecordingStudio::Lists::List",
      action: action_name
    )
    assert_equal body.keys.sort, schema_properties(lookup.output_schema).keys.map(&:to_s).sort

    return unless body.key?("records")

    row = body.fetch("records").first
    refute_nil row, "#{action_name} returned no rows"
    item_schema = schema_value(properties.fetch("records"), "items")
    assert_equal row.keys.sort, schema_properties(item_schema).keys.map(&:to_s).sort
    example_row = example.fetch("records").first
    assert_equal row.keys.sort, example_row.keys.sort
    assert_includes body.fetch("records").map { |record| record.fetch("type") }, example_row.fetch("type")
  end

  def membership_response_schema(action_name, api:)
    json = membership_json_content(action_name, api: api)
    schema_value(json, "schema")
  end

  def membership_response_example(action_name, api:)
    json = membership_json_content(action_name, api: api)
    schema_value(json, "example")
  end

  def membership_json_content(action_name, api:)
    action = RecordingStudioApi.capability_action(action_name, api: api)
    responses = schema_value(action.openapi, "responses")
    response = schema_value(responses, "200")
    content = schema_value(response, "content")
    schema_value(content, "application/json")
  end

  def assert_records_only(document, path)
    operation = document.dig(:paths, path, "get")
    properties = schema_properties(action_json_schema(operation))

    assert_equal [ "records" ], properties.keys
    RECORDING_FIELDS.each { |field| refute properties.key?(field), "#{path} merged #{field}" }

    items = schema_properties(schema_value(properties.fetch("records"), "items"))
    assert_equal %w[id type], items.keys.sort
    %w[name description contains editable parent_id root_id created_at updated_at].each do |field|
      refute items.key?(field), "#{path} merged #{field} into a record row"
    end
  end

  def action_json_schema(operation)
    response = operation.dig(:responses, "200") || operation.dig("responses", "200")
    content = response[:content] || response["content"]
    json = content["application/json"] || content[:"application/json"]
    json[:schema] || json["schema"]
  end

  def schema_properties(schema)
    properties = schema_value(schema, "properties")
    properties.transform_keys(&:to_s)
  end

  def schema_value(hash, key)
    hash[key] || hash[key.to_sym]
  end

  def stringify_keys(value)
    case value
    when Hash
      value.to_h { |key, child| [key.to_s, stringify_keys(child)] }
    when Array
      value.map { |child| stringify_keys(child) }
    else
      value
    end
  end

  def register_operations_lists!
    RecordingStudioApi.configuration.api(:operations)
    register_operations_workspace!
    RecordingStudioLists::Api.register_api(:operations)
  end

  def register_operations_workspace!
    return if RecordingStudioApi.recordable_registration_for("Workspace", api: :operations)

    RecordingStudioApi.register_recordable_type_api(
      "Workspace",
      api: :operations,
      operations: %i[show],
      serializer: ->(workspace, **) { { name: workspace.name } },
      output_keys: { name: { type: "string" } }
    )
  end

  def paths_named(document, action_name)
    document.fetch(:paths).filter_map do |path, operations|
      operation = operations["get"] || operations[:get]
      next unless path.include?(action_name) && operation

      { path: path, summary: operation[:summary] || operation["summary"] }
    end
  end

  def catalog_paths(catalog)
    catalog.fetch(:resources).flat_map { |section| section.fetch(:endpoints).map { |endpoint| endpoint.fetch(:path) } }
  end

  def assert_membership_titles(document)
    {
      ["/recording_studio_api/api/v1/lists/{id}/actions/list_add", "post"] => "Add to list",
      ["/recording_studio_api/api/v1/lists/{id}/actions/list_remove", "post"] => "Remove from list",
      ["/recording_studio_api/api/v1/lists/{id}/actions/list_items", "get"] => "List items"
    }.each do |(path, verb), title|
      operation = document.dig(:paths, path, verb)
      assert_equal title, operation.fetch(:summary)
      assert_equal title, operation.fetch(:title)
      assert_equal ["List"], operation.fetch(:tags)
    end
  end

  def assert_resource_titles(document)
    member = "/recording_studio_api/api/v1/lists/{id}"
    {
      ["/recording_studio_api/api/v1/lists", "get"] => "List lists",
      ["/recording_studio_api/api/v1/lists", "post"] => "Create a list",
      [member, "get"] => "Get a list",
      [member, "patch"] => "Update a list",
      [member, "delete"] => "Delete a list"
    }.each do |(path, verb), summary|
      operation = document.dig(:paths, path, verb)
      assert_equal summary, operation.fetch(:summary)
      assert_nil operation[:title]
      assert_equal ["List"], operation.fetch(:tags)
    end
  end

  def assert_no_type_first_list_copy(document)
    texts = []
    document.fetch(:paths).each do |path, operations|
      next unless path.include?("/lists")

      operations.each_value { |operation| collect_descriptions(operation, texts) }
      operations.each_value do |operation|
        texts << operation[:summary].to_s
        texts << operation[:title].to_s
        Array(operation[:tags]).each { |tag| texts << tag.to_s }
      end
    end
    document.fetch(:tags).each do |tag|
      texts << (tag[:name] || tag["name"]).to_s
      texts << (tag[:description] || tag["description"]).to_s
    end

    texts.each { |text| refute_includes text, "List - " }
  end

  def collect_descriptions(value, texts)
    case value
    when Hash
      value.each do |key, child|
        texts << child if key.to_s == "description" && child.is_a?(String)
        collect_descriptions(child, texts)
      end
    when Array
      value.each { |child| collect_descriptions(child, texts) }
    end
  end

  def json_headers(token)
    { "Authorization" => "Bearer #{token}", "Accept" => "application/json" }
  end

  def issue_token(role:, actor: @user)
    result = RecordingStudioApi::Services::IssueTestCredential.call(
      actor: actor,
      access_point_recording: @root,
      role: role,
      name: "lists-api-#{role}-#{SecureRandom.hex(4)}"
    )
    raise result.error if result.failure?

    api_client = result.value.fetch(:api_client)
    api_client.update!(owner: actor) if api_client.owner != actor

    [result.value.fetch(:access_token), api_client]
  end

  def grant_access!(actor:, recording:, role:, manager:)
    result = RecordingStudioAccessible.grant_access(
      recording: recording,
      actor: actor,
      role: role,
      manager_actor: manager
    )
    raise result.error if result.failure?
  end

  def list_rows(recording_id:, token: @edit_token)
    get "/recording_studio_api/api/v1/lists",
        headers: json_headers(token),
        params: { parent_id: @root.id, recording_id: recording_id }
    assert_response :success
    response.parsed_body.fetch("records").index_by { |row| row.fetch("id") }
  end

  def index_lookup_record_properties(schema)
    list_schema = Array(schema[:oneOf] || schema["oneOf"]).find { |entry| schema_properties(entry).key?("records") }
    records = schema_properties(list_schema).fetch("records")
    schema_properties(schema_value(records, "items"))
  end

  def index_record_properties(index)
    response = index.dig(:responses, "200") || index.dig("responses", "200")
    content = response[:content] || response["content"]
    json = content["application/json"] || content[:"application/json"]
    schema = json[:schema] || json["schema"]
    list_schema = Array(schema[:oneOf] || schema["oneOf"]).find { |entry| schema_properties(entry).key?("records") }
    records = schema_properties(list_schema).fetch("records")
    schema_properties(records[:items] || records["items"])
  end

  def grant_owner_access!(actor:, recording:)
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  end

  def record_page(root, title, actor: @user)
    RecordingStudio.record!(
      action: "created",
      recordable: Page.new(title: "#{title} #{SecureRandom.hex(4)}"),
      root_recording: root,
      parent_recording: root,
      actor: actor
    ).recording
  end

  def stranger
    @stranger ||= User.create!(
      email: "lists-api-stranger-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
  end

  def unreadable_foreign_page
    elsewhere = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "Foreign #{SecureRandom.hex(4)}"),
      actor: stranger
    )
    record_page(elsewhere, "Foreign", actor: stranger)
  end

  def readable_foreign_page
    page = unreadable_foreign_page
    grant_owner_access!(actor: stranger, recording: page.root_recording)
    grant_access!(actor: @edit_client, recording: page.root_recording, role: :view, manager: stranger)
    page
  end

  def add_member(list_id, recording_id, token)
    post "/recording_studio_api/api/v1/lists/#{list_id}/actions/list_add",
         headers: json_headers(token),
         params: { recording_id: recording_id },
         as: :json
    response.status
  end
end
