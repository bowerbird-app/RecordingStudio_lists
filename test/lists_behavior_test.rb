# frozen_string_literal: true

ENV["RAILS_ENV"] = "test"
require_relative "test_helper"
require_relative "dummy/config/environment"

require "rails/test_help"

class ListsBehaviorTest < ActiveSupport::TestCase
  setup do
    Current.actor = user_for("lists-writer")
  end

  test "list and list item declarations validate" do
    assert RecordingStudio.validate_recordable_declarations!

    list_declaration = RecordingStudio.recordable_declaration_for("RecordingStudio::Lists::List")
    item_declaration = RecordingStudio.recordable_declaration_for("RecordingStudio::Lists::ListItem")

    refute list_declaration.root?
    assert_empty RecordingStudio.declared_allowed_parent_types_for("RecordingStudio::Lists::List")
    assert_equal ["Workspace"], RecordingStudio.allowed_parent_types_for("RecordingStudio::Lists::List")
    refute item_declaration.root?
    assert_equal ["RecordingStudio::Lists::List"], item_declaration.allowed_parent_types
    assert RecordingStudio.capability_enabled?(:lists, for: Workspace)
    assert RecordingStudio.capability_enabled?(:orderable, for: "RecordingStudio::Lists::List")
    assert RecordingStudio.capability_enabled?(:list_membership, for: "RecordingStudio::Lists::List")
    assert_equal(
      { allows: ["RecordingStudio::Lists::ListItem"] },
      RecordingStudio.capability_options(:orderable, for: "RecordingStudio::Lists::List")
    )
  end

  test "list is not a root and a list item cannot sit under a workspace" do
    list = RecordingStudio::Lists::List.create!(name: unique_name("Loose List"))
    assert_raises(RecordingStudio::RootNotAllowed) do
      RecordingStudio.root_recording_for(list)
    end

    root = workspace_root
    error = assert_raises(RecordingStudio::InvalidParent) do
      root.record(RecordingStudio::Lists::ListItem, parent_recording: root, actor: user_for("lists-writer")) do |item|
        item.item_recording = root
      end
    end
    assert_match(/cannot be recorded under/, error.message)
  end

  test "list creation waits for the lists capability and then hangs under the parent" do
    root = workspace_root

    without_lists_capability do
      refute RecordingStudio.parent_allowed?(child_type: "RecordingStudio::Lists::List", parent_recording: root)
      assert_raises(RecordingStudio::InvalidParent) do
        RecordingStudio.record!(
          action: "created",
          recordable: RecordingStudio::Lists::List.new(name: "Blocked"),
          root_recording: root,
          parent_recording: root,
          actor: user_for("lists-writer")
        )
      end
      scope = RecordingStudio::Recording.where(recordable_type: "RecordingStudio::Lists::List")
      assert_no_difference -> { scope.count } do
        assert_raises(RecordingStudio::Lists::ParentNotAllowed) do
          RecordingStudio::Lists.create(parent: root, name: "Blocked")
        end
      end
    end

    list = RecordingStudio::Lists.create(parent: root, name: "Shelf", description: "Notes")

    assert_equal root, list.parent_recording
    assert_equal root.id, list.root_recording_id
    assert_instance_of RecordingStudio::Lists::List, list.recordable
    assert_equal "Shelf", list.recordable.name
    assert_equal "Notes", list.recordable.description
    refute RecordingStudio.root_recording?(list)
    assert_equal list, RecordingStudio::Lists.find(list.id)

    nested = assert_raises(RecordingStudio::Lists::ParentNotAllowed) do
      RecordingStudio::Lists.create(parent: list, name: "Nested")
    end
    assert_equal RecordingStudio::Lists::ParentNotAllowed.new.message, nested.message
  end

  test "update revises the list and keeps the earlier snapshot" do
    root = workspace_root
    user = User.create!(
      email: "lists-update-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
    list = RecordingStudio::Lists.create(parent: root, name: "Shelf", description: "Notes", actor: user)
    previous = list.recordable
    page = page_under(root, "Not a list")

    updated = RecordingStudio::Lists.update(list, name: "  Edited  ", description: "  ", actor: user)

    assert_equal list.id, updated.id
    updated.reload
    assert_equal "Edited", updated.name
    assert_nil updated.recordable.description
    assert_equal "Shelf", previous.reload.name
    assert_equal "Notes", previous.description
    refute_equal previous.id, updated.recordable_id

    event = RecordingStudio::Event.where(recording_id: list.id, action: "updated").sole
    assert_equal user, event.actor
    assert_equal previous, event.previous_recordable
    assert_equal updated.recordable, event.recordable

    assert_no_difference -> { RecordingStudio::Lists::List.count } do
      assert_no_difference -> { RecordingStudio::Event.where(action: "updated").count } do
        assert_raises(RecordingStudio::Lists::BlankName) do
          RecordingStudio::Lists.update(list, name: "   ", description: "Ignored")
        end
      end
    end
    assert_equal "Edited", list.reload.name

    assert_raises(RecordingStudio::Lists::InvalidList) { RecordingStudio::Lists.update(page, name: "Nope") }
    assert_raises(RecordingStudio::Lists::InvalidList) do
      RecordingStudio::Lists.update(SecureRandom.uuid, name: "Nope")
    end
    assert_raises(RecordingStudio::Lists::InvalidList) { RecordingStudio::Lists.update(nil, name: "Kept") }
    assert_raises(RecordingStudio::Lists::InvalidList) { RecordingStudio::Lists.update(page, name: "  ") }
  end

  test "blank name is rejected before a list is written" do
    root = workspace_root

    assert_no_difference -> { RecordingStudio::Lists::List.count } do
      assert_raises(RecordingStudio::Lists::BlankName) do
        RecordingStudio::Lists.create(parent: root, name: "  ")
      end
    end
  end

  test "items preloads each target recordable in one query" do
    root = workspace_root
    pages = Array.new(4) { |index| page_under(root, "Member #{index}") }
    list = RecordingStudio::Lists.create(parent: root, name: "Preload")
    pages.each { |page| RecordingStudio::Lists.add(list, page) }

    items = nil
    load_queries = ActiveRecord::Base.uncached do
      sql_during { items = RecordingStudio::Lists.items(list) }
    end

    assert_equal pages, items
    assert(items.all? { |item| item.association(:recordable).loaded? })
    page_loads = load_queries.select { |sql| sql.include?("FROM \"pages\"") }
    assert_equal 1, page_loads.size, page_loads.inspect
    assert_match(/\bIN\s*\(/, page_loads.first)

    read_queries = ActiveRecord::Base.uncached do
      sql_during { items.each(&:recordable) }
    end
    page_reads = read_queries.count { |sql| sql.include?("FROM \"pages\"") }
    assert_equal 0, page_reads

    empty = RecordingStudio::Lists.create(parent: root, name: "Empty preload")
    assert_equal [], RecordingStudio::Lists.items(empty)
  end

  test "add appends list item children in position order and keeps a repeated add still" do
    root = workspace_root
    items_before = RecordingStudio::Recording.where(recordable_type: "RecordingStudio::Lists::ListItem").count
    first = page_under(root, "First")
    second = page_under(root, "Second")
    list = RecordingStudio::Lists.create(parent: root, name: "Order")
    other = RecordingStudio::Lists.create(parent: root, name: "Also")

    assert_equal first, RecordingStudio::Lists.add(list, first.id)
    child = list_item_for(list, first)
    assert_equal "RecordingStudio::Lists::ListItem", child.recordable_type
    assert_equal first.id, child.recordable.item_recording_id
    assert_equal list.id, child.parent_recording_id
    assert_equal 1, child.recording_studio_orderable_position

    assert_no_difference -> { RecordingStudio::Recording.where(parent_recording_id: list.id).count } do
      assert_equal first, RecordingStudio::Lists.add(list, first)
    end
    assert_equal 1, list_item_for(list, first).recording_studio_orderable_position

    RecordingStudio::Lists.add(list, second)
    assert_equal [first, second], RecordingStudio::Lists.items(list)
    assert_equal [1, 2], item_positions(list)
    ordered_item_ids = list.recording_studio_orderable_children.map { |child| child.recordable.item_recording_id }
    assert_equal [first.id, second.id], ordered_item_ids

    RecordingStudio::Lists.add(other, first)
    assert_equal [first], RecordingStudio::Lists.items(other)
    assert_equal [first, second], RecordingStudio::Lists.items(list)
    assert_equal items_before + 3, RecordingStudio::Recording.where(recordable_type: "RecordingStudio::Lists::ListItem").count
  end

  test "add writes max+1 without renumbering siblings or logging reordered" do
    root = workspace_root
    first = page_under(root, "Keep")
    second = page_under(root, "Next")
    list = RecordingStudio::Lists.create(parent: root, name: "No Reorder Event")

    RecordingStudio::Lists.add(list, first)
    existing = list_item_for(list, first)
    existing.update!(recording_studio_orderable_position: 7)
    sibling_updated_at = existing.reload.updated_at

    assert_no_difference -> { reorder_event_count(list) } do
      RecordingStudio::Lists.add(list, second)
    end

    existing.reload
    assert_equal 7, existing.recording_studio_orderable_position
    assert_equal sibling_updated_at.to_i, existing.updated_at.to_i
    assert_equal 8, list_item_for(list, second).recording_studio_orderable_position
    assert_equal [first, second], RecordingStudio::Lists.items(list)
  end

  test "reorder through orderable keeps Lists.items in the new order" do
    root = workspace_root
    first = page_under(root, "Alpha")
    second = page_under(root, "Beta")
    third = page_under(root, "Gamma")
    list = RecordingStudio::Lists.create(parent: root, name: "Reorder")

    RecordingStudio::Lists.add(list, first)
    RecordingStudio::Lists.add(list, second)
    RecordingStudio::Lists.add(list, third)
    assert_equal [first, second, third], RecordingStudio::Lists.items(list)

    editor = User.create!(
      email: "reorder-#{SecureRandom.hex(4)}@example.com",
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
    result = RecordingStudioAccessible.grant_access(
      recording: root,
      actor: editor,
      role: :edit,
      manager_actor: user_for("lists-writer")
    )
    raise result.error if result.failure?

    children = list.recording_studio_orderable_children.to_a
    list.recording_studio_orderable_reorder!(
      ordered_recording_ids: [children[2].id, children[0].id, children[1].id],
      actor: editor
    )

    assert_equal [third, first, second], RecordingStudio::Lists.items(list)
    assert_equal [0, 1, 2], item_positions(list)
  end

  test "remove and delete drop list recordings and leave the target" do
    root = workspace_root
    target = page_under(root, "Kept")
    list = RecordingStudio::Lists.create(parent: root, name: "Temporary")
    RecordingStudio::Lists.add(list, target)
    child = list_item_for(list, target)
    snapshot_id = child.recordable_id

    assert_equal target, RecordingStudio::Lists.remove(list, target.id)
    refute RecordingStudio::Recording.exists?(child.id)
    assert RecordingStudio::Lists::ListItem.exists?(snapshot_id)
    assert RecordingStudio::Recording.exists?(target.id)

    RecordingStudio::Lists.add(list, target)
    child = list_item_for(list, target)
    list_id = list.id
    child_id = child.id
    snapshot_id = child.recordable_id

    assert_equal list, RecordingStudio::Lists.delete(list.id)
    refute RecordingStudio::Recording.exists?(list_id)
    refute RecordingStudio::Recording.exists?(child_id)
    assert RecordingStudio::Lists::ListItem.exists?(snapshot_id)
    assert RecordingStudio::Recording.exists?(target.id)
    assert_nil RecordingStudio::Lists.delete(SecureRandom.uuid)
    assert_raises(RecordingStudio::Lists::InvalidList) { RecordingStudio::Lists.delete(target) }
    assert_raises(RecordingStudio::Lists::InvalidList) { RecordingStudio::Lists.find(target.id) }

    remaining = RecordingStudio::Lists.create(parent: root, name: "Stay")
    assert_equal remaining, RecordingStudio::Lists.delete(remaining.id)
    refute RecordingStudio::Recording.exists?(remaining.id)
  end

  test "keyed create returns the same list recording" do
    root = workspace_root
    key = "list-#{SecureRandom.hex(8)}"

    created = RecordingStudio::Lists.create(parent: root, name: "Once", idempotency_key: key)
    again = RecordingStudio::Lists.create(parent: root, name: "Twice", idempotency_key: key)

    assert_equal created.id, again.id
    assert_equal "Once", created.reload.name
    assert_equal 1, RecordingStudio::Recording.where(parent_recording_id: root.id, recordable_type: "RecordingStudio::Lists::List").count
  end

  test "add rejects the list itself, a list item, a missing target, and an unreadable target" do
    root = workspace_root
    elsewhere = workspace_root("Elsewhere")
    page = page_under(root, "Local")
    foreign = page_under(elsewhere, "Foreign")
    list = RecordingStudio::Lists.create(parent: root, name: "Picky")
    writer = user_for("lists-writer")
    grant_owner_access!(actor: writer, recording: root)

    assert_raises(RecordingStudio::Lists::SelfTarget) { RecordingStudio::Lists.add(list, list) }
    assert_raises(RecordingStudio::Lists::MissingTarget) { RecordingStudio::Lists.add(list, SecureRandom.uuid) }
    assert_raises(RecordingStudio::Lists::UnreadableTarget) do
      RecordingStudio::Lists.add(list, foreign, actor: writer)
    end

    RecordingStudio::Lists.add(list, page)
    item = list_item_for(list, page)
    assert_raises(RecordingStudio::Lists::ListItemTarget) { RecordingStudio::Lists.add(list, item) }
    assert_equal [page], RecordingStudio::Lists.items(list)
  end

  test "add without actor rejects a different workspace" do
    root = workspace_root
    elsewhere = workspace_root("Elsewhere")
    page = page_under(root, "Local")
    foreign = page_under(elsewhere, "Foreign")
    list = RecordingStudio::Lists.create(parent: root, name: "No Actor")
    Current.actor = nil

    assert_raises(RecordingStudio::Lists::DifferentRoot) { RecordingStudio::Lists.add(list, foreign) }
    assert_raises(RecordingStudio::ActorRequired) { RecordingStudio::Lists.add(list, page) }
  end

  test "add uses Current.actor when actor is omitted" do
    root = workspace_root
    elsewhere = workspace_root("Elsewhere")
    foreign = page_under(elsewhere, "Foreign")
    list = RecordingStudio::Lists.create(parent: root, name: "Current Actor")
    writer = user_for("lists-writer")
    grant_owner_access!(actor: writer, recording: root)
    grant_owner_access!(actor: writer, recording: elsewhere)
    Current.actor = writer

    RecordingStudio::Lists.add(list, foreign)

    assert_equal [foreign], RecordingStudio::Lists.items(list)
  end

  test "add keeps a readable recording from another workspace" do
    root = workspace_root
    elsewhere = workspace_root("Elsewhere")
    foreign = page_under(elsewhere, "Foreign")
    list = RecordingStudio::Lists.create(parent: root, name: "Shelf")
    writer = user_for("lists-writer")
    grant_owner_access!(actor: writer, recording: root)
    grant_owner_access!(actor: writer, recording: elsewhere)

    RecordingStudio::Lists.add(list, foreign, actor: writer)

    assert_equal [foreign], RecordingStudio::Lists.items(list)
  end

  test "items hide recordings the viewer cannot read" do
    root = workspace_root
    elsewhere = workspace_root("Elsewhere")
    local = page_under(root, "Local")
    foreign = page_under(elsewhere, "Foreign")
    list = RecordingStudio::Lists.create(parent: root, name: "Mixed")
    writer = user_for("lists-writer")
    owner = user_for("foreign-owner")
    grant_owner_access!(actor: writer, recording: root)
    grant_owner_access!(actor: owner, recording: elsewhere)
    RecordingStudio::Lists.add(list, local, actor: writer)
    RecordingStudio::Lists.add(list, foreign, actor: owner)

    Current.actor = nil
    assert_equal [local], RecordingStudio::Lists.items(list)
    Current.actor = writer
    assert_equal [local], RecordingStudio::Lists.items(list)
    assert_equal [local], RecordingStudio::Lists.items(list, actor: writer)
    assert_equal [foreign], RecordingStudio::Lists.items(list, actor: owner)
  end

  test "items without actor omit members from another workspace" do
    root = workspace_root
    elsewhere = workspace_root("Elsewhere")
    local = page_under(root, "Local")
    foreign = page_under(elsewhere, "Foreign")
    list = RecordingStudio::Lists.create(parent: root, name: "No Actor Items")
    writer = user_for("lists-writer")
    owner = user_for("foreign-owner")
    grant_owner_access!(actor: writer, recording: root)
    grant_owner_access!(actor: owner, recording: elsewhere)
    RecordingStudio::Lists.add(list, local, actor: writer)
    RecordingStudio::Lists.add(list, foreign, actor: owner)
    Current.actor = nil

    assert_equal [local], RecordingStudio::Lists.items(list)
  end

  test "items uses Current.actor when actor is omitted" do
    root = workspace_root
    elsewhere = workspace_root("Elsewhere")
    local = page_under(root, "Local")
    foreign = page_under(elsewhere, "Foreign")
    list = RecordingStudio::Lists.create(parent: root, name: "Current Actor Items")
    writer = user_for("lists-writer")
    owner = user_for("foreign-owner")
    grant_owner_access!(actor: writer, recording: root)
    grant_owner_access!(actor: owner, recording: elsewhere)
    RecordingStudio::Lists.add(list, local, actor: writer)
    RecordingStudio::Lists.add(list, foreign, actor: owner)
    Current.actor = writer

    assert_equal [local], RecordingStudio::Lists.items(list)
  end

  test "member list ids are the given lists that hold the recording" do
    root = workspace_root
    page = page_under(root, "Member")
    holding = RecordingStudio::Lists.create(parent: root, name: "Holding")
    empty = RecordingStudio::Lists.create(parent: root, name: "Empty")
    outside = RecordingStudio::Lists.create(parent: root, name: "Outside")
    RecordingStudio::Lists.add(holding, page)
    RecordingStudio::Lists.add(outside, page)
    second = holding.record(
      RecordingStudio::Lists::ListItem,
      parent_recording: holding,
      actor: user_for("lists-writer")
    ) do |item|
      item.item_recording = page
    end
    second.update!(recording_studio_orderable_position: 2)

    ids = RecordingStudio::Lists.member_list_ids(lists: [holding, empty, holding], recording: page)

    assert_equal Set[holding.id.to_s], ids
    assert_equal Set[holding.id.to_s], RecordingStudio::Lists.member_list_ids(lists: [holding.id], recording: page.id)
    assert_equal Set.new, RecordingStudio::Lists.member_list_ids(lists: [], recording: page)
    refute_includes ids, outside.id.to_s
    refute_includes ids, empty.id.to_s
  end

  test "member list ids skip trashed list items" do
    root = workspace_root
    page = page_under(root, "Trashed member")
    holding = RecordingStudio::Lists.create(parent: root, name: "Holding")
    RecordingStudio::Lists.add(holding, page)
    item = holding.child_recordings.find { |child| child.recordable.item_recording_id == page.id }
    item.update_columns(trashed_at: Time.current)

    assert_equal Set.new, RecordingStudio::Lists.member_list_ids(lists: [holding], recording: page)
    refute_includes RecordingStudio::Lists.items(holding).map(&:id), page.id
  end

  test "accessible lists and membership lookups reuse request state until a write" do
    root = workspace_root
    page = page_under(root, "Cached member")
    other = page_under(root, "Other member")
    holding = RecordingStudio::Lists.create(parent: root, name: "Holding")
    RecordingStudio::Lists.add(holding, page)
    actor = user_for("lists-writer")

    grant_owner_access!(actor:, recording: root)
    first = RecordingStudioLists::AccessibleLists.for(actor:, parent: root, minimum_role: :edit)
    second = RecordingStudioLists::AccessibleLists.for(actor:, parent: root, minimum_role: :edit)
    assert_equal first.map(&:id), second.map(&:id)
    assert_same first, second
    refute_empty first

    RecordingStudio::Lists.preload_memberships(lists: first, recordings: [page, other])
    queries = sql_during do
      assert_equal Set[holding.id.to_s], RecordingStudio::Lists.member_list_ids(lists: first, recording: page)
      assert_equal Set.new, RecordingStudio::Lists.member_list_ids(lists: first, recording: other)
    end
    membership_queries = queries.count { |sql| sql.include?("recording_studio_list_items") }
    assert_equal 0, membership_queries

    RecordingStudio::Lists.add(holding, other)
    third = RecordingStudioLists::AccessibleLists.for(actor:, parent: root, minimum_role: :edit)
    refute_same first, third
    assert_equal Set[holding.id.to_s], RecordingStudio::Lists.member_list_ids(lists: third, recording: other)
  end

  test "batched membership lookup returns each recording's lists" do
    root = workspace_root
    page = page_under(root, "Batch one")
    other = page_under(root, "Batch two")
    holding = RecordingStudio::Lists.create(parent: root, name: "Holding")
    shelf = RecordingStudio::Lists.create(parent: root, name: "Shelf")
    RecordingStudio::Lists.add(holding, page)
    RecordingStudio::Lists.add(shelf, other)

    grouped = RecordingStudio::Lists.member_list_ids_by_recording(
      lists: [holding, shelf],
      recordings: [page, other]
    )

    assert_equal Set[holding.id.to_s], grouped.fetch(page.id.to_s)
    assert_equal Set[shelf.id.to_s], grouped.fetch(other.id.to_s)
  end

  test "lists are ordered by name and addable skips members and list records" do
    root = workspace_root
    kept = page_under(root, "Kept Page")
    open_page = page_under(root, "Open Page")
    RecordingStudio::Lists.create(parent: root, name: "Zed")
    RecordingStudio::Lists.create(parent: root, name: "Amy")
    list = RecordingStudio::Lists.lists(root).find { |candidate| candidate.name == "Amy" }

    assert_equal %w[Amy Zed], RecordingStudio::Lists.lists(root).map(&:name)

    RecordingStudio::Lists.add(list, kept)
    candidates = RecordingStudio::Lists.addable(list)

    assert_includes candidates, open_page
    assert_includes candidates, root
    refute_includes candidates, kept
    refute_includes candidates, list
    refute_includes candidates.map(&:recordable_type), "RecordingStudio::Lists::List"
    refute_includes candidates.map(&:recordable_type), "RecordingStudio::Lists::ListItem"
    expected_ids = RecordingStudio::Recording.where(id: candidates.map(&:id)).order(:created_at, :id).map(&:id)
    assert_equal expected_ids, candidates.map(&:id)
  end

  test "create update and lookup accept an id and reject a missing parent" do
    root = workspace_root
    list = RecordingStudio::Lists.create(parent: root.id, name: "  Shelf  ", description: "   ")

    assert_equal "Shelf", list.name
    assert_nil list.recordable.description

    noted = RecordingStudio::Lists.create(parent: root, name: "Noted", description: "  Notes  ")
    assert_equal "  Notes  ", noted.recordable.description

    renamed = RecordingStudio::Lists.update(list.id, name: "Renamed", description: "Kept")
    assert_equal "Renamed", renamed.reload.name
    assert_equal "Kept", renamed.recordable.description

    cleared = RecordingStudio::Lists.update(list, name: "Renamed")
    assert_nil cleared.reload.recordable.description

    assert_raises(RecordingStudio::Lists::ParentNotAllowed) do
      RecordingStudio::Lists.create(parent: nil, name: "Nope")
    end
    assert_raises(RecordingStudio::Lists::ParentNotAllowed) do
      RecordingStudio::Lists.create(parent: SecureRandom.uuid, name: "Nope")
    end
    assert_raises(RecordingStudio::Lists::ParentNotAllowed) do
      RecordingStudio::Lists.create(parent: Workspace.new(name: "Unsaved"), name: "Nope")
    end
    assert_raises(RecordingStudio::Lists::ParentNotAllowed) { RecordingStudio::Lists.lists(nil) }
    assert_raises(RecordingStudio::Lists::ParentNotAllowed) { RecordingStudio::Lists.lists("") }
    assert_raises(RecordingStudio::Lists::ParentNotAllowed) do
      RecordingStudio::Lists.lists(SecureRandom.uuid)
    end
    assert_raises(RecordingStudio::Lists::InvalidList) { RecordingStudio::Lists.find(nil) }
    assert_raises(RecordingStudio::Lists::InvalidList) { RecordingStudio::Lists.find("") }
    assert_raises(RecordingStudio::Lists::InvalidList) { RecordingStudio::Lists.items(nil) }
    assert_raises(RecordingStudio::Lists::InvalidList) { RecordingStudio::Lists.addable("missing") }
    assert_nil RecordingStudio::Lists.delete(nil)
    assert_nil RecordingStudio::Lists.delete("")
  end

  test "remove rejects a target that is not on the list" do
    root = workspace_root
    page = page_under(root, "Stay")
    other = page_under(root, "Other")
    list = RecordingStudio::Lists.create(parent: root, name: "Members")
    writer = user_for("add-actor")
    result = RecordingStudioAccessible.grant_access(
      recording: root,
      actor: writer,
      role: :edit,
      manager_actor: user_for("lists-writer")
    )
    raise result.error if result.failure?

    RecordingStudio::Lists.add(list, page, actor: writer)

    error = assert_raises(RecordingStudio::Lists::NotOnList) { RecordingStudio::Lists.remove(list, other) }
    assert_equal "That isn't on this list.", error.message
    assert_equal [page], RecordingStudio::Lists.items(list)
    assert_equal user_for("add-actor").id, created_event(list_item_for(list, page)).actor_id

    assert_raises(RecordingStudio::Lists::InvalidList) { RecordingStudio::Lists.remove(nil, page) }
    assert_raises(RecordingStudio::Lists::MissingTarget) { RecordingStudio::Lists.remove(list, nil) }
    assert_raises(RecordingStudio::Lists::MissingTarget) { RecordingStudio::Lists.remove(list, "") }
    assert_raises(RecordingStudio::Lists::MissingTarget) do
      RecordingStudio::Lists.remove(list, SecureRandom.uuid)
    end
    assert_raises(RecordingStudio::Lists::MissingTarget) { RecordingStudio::Lists.add(list, nil) }
    assert_raises(RecordingStudio::Lists::MissingTarget) { RecordingStudio::Lists.add(list, "  ") }
    assert_equal [page], RecordingStudio::Lists.items(list)
  end

  test "addable on an empty list still skips lists and list items" do
    root = workspace_root
    page = page_under(root, "Open")
    list = RecordingStudio::Lists.create(parent: root, name: "Empty Shelf")
    candidates = RecordingStudio::Lists.addable(list)

    assert_includes candidates, page
    assert_includes candidates, root
    refute_includes candidates, list
    refute_includes candidates.map(&:recordable_type), "RecordingStudio::Lists::ListItem"
  end

  test "lists that share a name stay in id order" do
    root = workspace_root
    first = RecordingStudio::Lists.create(parent: root, name: "Same")
    second = RecordingStudio::Lists.create(parent: root, name: "Same")

    assert_equal [first.id, second.id].sort, RecordingStudio::Lists.lists(root).map(&:id)
  end

  test "a blank idempotency key does not collapse two creates" do
    root = workspace_root
    first = RecordingStudio::Lists.create(parent: root, name: "One", idempotency_key: "  ")
    second = RecordingStudio::Lists.create(parent: root, name: "Two", idempotency_key: "")

    refute_equal first.id, second.id
  end

  test "accessible list lookup is empty without an actor or a saved parent" do
    root = workspace_root
    user = user_for("accessible")

    assert_empty RecordingStudioLists::AccessibleLists.for(actor: nil, parent: root, minimum_role: :view)
    assert_empty RecordingStudioLists::AccessibleLists.for(actor: user, parent: nil, minimum_role: :view)
    assert_empty RecordingStudioLists::AccessibleLists.for(
      actor: user, parent: Workspace.new(name: "Unsaved"), minimum_role: :view
    )
  end

  test "return paths stay on this site" do
    assert_equal "/lists", RecordingStudio::Lists::InternalPath.sanitize("/lists")
    assert_equal "/lists?x=1", RecordingStudio::Lists::InternalPath.sanitize("  /lists?x=1  ")
    assert_nil RecordingStudio::Lists::InternalPath.sanitize(nil)
    assert_nil RecordingStudio::Lists::InternalPath.sanitize("lists")
    assert_nil RecordingStudio::Lists::InternalPath.sanitize("https://evil.test/phish")
    assert_nil RecordingStudio::Lists::InternalPath.sanitize("//evil.test")
    assert_nil RecordingStudio::Lists::InternalPath.sanitize("/\\evil.test")
    assert_nil RecordingStudio::Lists::InternalPath.sanitize("/%2f/evil")
    assert_nil RecordingStudio::Lists::InternalPath.sanitize("/%2F/evil")
    assert_nil RecordingStudio::Lists::InternalPath.sanitize("/lists\nSet-Cookie: x")
  end

  test "safe urls keep relative paths and http urls" do
    assert_equal "/users/sign_in", RecordingStudio::Lists::SafeUrl.sanitize("/users/sign_in")
    assert_equal "https://example.test/sign-in", RecordingStudio::Lists::SafeUrl.sanitize("https://example.test/sign-in")
    assert_equal "http://example.test/sign-in", RecordingStudio::Lists::SafeUrl.sanitize("http://example.test/sign-in")
    assert_nil RecordingStudio::Lists::SafeUrl.sanitize("javascript:alert(1)")
    assert_nil RecordingStudio::Lists::SafeUrl.sanitize("data:text/html,hi")
    assert_nil RecordingStudio::Lists::SafeUrl.sanitize("vbscript:msg")
    assert_nil RecordingStudio::Lists::SafeUrl.sanitize("//evil.test")
    assert_nil RecordingStudio::Lists::SafeUrl.sanitize("https://user:pass@example.test/sign-in")
  end

  test "safe urls with an allowed host keep relative paths and same-host http urls" do
    host = "www.example.com"

    assert_equal "/sign-in", RecordingStudio::Lists::SafeUrl.sanitize("/sign-in", allowed_host: host)
    assert_equal "https://www.example.com/sign-in",
                 RecordingStudio::Lists::SafeUrl.sanitize("https://www.example.com/sign-in", allowed_host: host)
    assert_equal "https://WWW.EXAMPLE.COM/sign-in",
                 RecordingStudio::Lists::SafeUrl.sanitize("https://WWW.EXAMPLE.COM/sign-in", allowed_host: host)
    assert_nil RecordingStudio::Lists::SafeUrl.sanitize("https://evil.example/phish", allowed_host: host)
  end

  test "target_readable host hook can allow a recording Accessible would deny" do
    root = workspace_root
    elsewhere = workspace_root("Elsewhere")
    foreign = page_under(elsewhere, "Published")
    list = RecordingStudio::Lists.create(parent: root, name: "Shelf")
    writer = user_for("lists-writer")
    grant_owner_access!(actor: writer, recording: root)
    previous = RecordingStudioLists.configuration.target_readable
    RecordingStudioLists.configuration.target_readable = lambda do |recording:, **|
      recording.id == foreign.id
    end

    RecordingStudio::Lists.add(list, foreign, actor: writer)

    assert_equal [foreign], RecordingStudio::Lists.items(list, actor: writer)
  ensure
    RecordingStudioLists.configuration.target_readable = previous
  end

  private

  def without_lists_capability
    RecordingStudio.configuration.instance_variable_get(:@capabilities)["Workspace"].delete(:lists)
    yield
  ensure
    RecordingStudio.enable_capability(:lists, on: Workspace)
  end

  def workspace_root(prefix = "Lists Workspace")
    root = RecordingStudio.create_root_recording!(
      Workspace.create!(name: unique_name(prefix)),
      actor: user_for("lists-writer")
    )
    grant_owner_access!(actor: user_for("lists-writer"), recording: root) if prefix == "Lists Workspace"
    root
  end

  def page_under(root, title)
    RecordingStudio.record!(
      action: "created",
      recordable: Page.new(title: unique_name(title)),
      root_recording: root,
      parent_recording: root,
      actor: user_for("lists-writer")
    ).recording
  end

  def list_item_for(list, target)
    list.child_recordings.reload.find { |child| child.recordable.item_recording_id == target.id }
  end

  def item_positions(list)
    list.recording_studio_orderable_children.reload.map(&:recording_studio_orderable_position)
  end

  def reorder_event_count(list)
    RecordingStudio::Event.where(recording_id: list.id, action: "reordered").count
  end

  def unique_name(prefix)
    "#{prefix} #{SecureRandom.hex(4)}"
  end

  def grant_owner_access!(actor:, recording:)
    return if RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: :admin)

    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  end

  def user_for(label)
    email = "#{label}@example.com"
    User.find_by(email: email) || User.create!(
      email: email,
      password: "ListsTestPassword!2026",
      password_confirmation: "ListsTestPassword!2026"
    )
  end

  def created_event(recording)
    RecordingStudio::Event.where(recording_id: recording.id, action: "created").sole
  end

  def sql_during
    queries = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      next if payload[:name] == "SCHEMA"

      queries << payload[:sql].to_s
    end
    yield
    queries
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end
end
