find_or_record_child = lambda do |recordable, root_recording, parent_recording|
  RecordingStudio::Recording
    .kept
    .find_by(
      root_recording: root_recording,
      parent_recording: parent_recording,
      recordable: recordable
    ) || RecordingStudio.record!(
    action: "created",
    recordable: recordable,
    root_recording: root_recording,
    parent_recording: parent_recording,
    actor: Current.actor
  ).recording
end

user = User.find_or_create_by!(email: "admin@admin.com") do |u|
  u.password = "Password"
  u.password_confirmation = "Password"
end

workspace = Workspace.find_or_create_by!(name: "Studio Workspace")
accessible_workspace = Workspace.find_or_create_by!(name: "Client Workspace")
private_workspace = Workspace.find_or_create_by!(name: "Private Workspace")
folder = Folder.find_or_create_by!(name: "Product Docs")
page = Page.find_or_create_by!(title: "Getting Started")

seed_recent_lists = lambda do |root_recording, page_recording, notes_recording|
  find_list = lambda do |name|
    RecordingStudio::Recording
      .kept
      .where(
        root_recording: root_recording,
        parent_recording: root_recording,
        recordable_type: "RecordingStudio::Lists::List"
      )
      .includes(:recordable)
      .find { |recording| recording.recordable.name == name }
  end

  stamp = lambda do |recording, created_at|
    recording.update_columns(created_at: created_at, updated_at: created_at)
  end

  add_item = lambda do |list, target, created_at|
    existing = list.child_recordings.includes(:recordable).find do |child|
      child.recordable_type == "RecordingStudio::Lists::ListItem" &&
        child.recordable.item_recording_id == target.id
    end
    next existing if existing

    RecordingStudio::Lists.add(list, target, actor: Current.actor)
    child = list.child_recordings.reload.includes(:recordable).find do |candidate|
      candidate.recordable.item_recording_id == target.id
    end
    stamp.call(child, created_at)
    child
  end

  [
    ["Reading list", 0, [page_recording, notes_recording]],
    ["Launch notes", 6, [page_recording]],
    ["Reference shelf", 13, []],
    ["Archive picks", 20, [notes_recording]],
    ["Old shelf", 40, [page_recording]]
  ].each do |name, days_ago, targets|
    created_at = days_ago.days.ago.change(hour: 12)
    list = find_list.call(name)
    unless list
      list = RecordingStudio::Lists.create(parent: root_recording, name: name, actor: Current.actor)
      stamp.call(list, created_at)
    end

    targets.each { |target| add_item.call(list, target, created_at) }
  end
end

previous_actor = Current.actor
Current.actor = user

begin
  root_recording = RecordingStudio.create_root_recording!(workspace, actor: user)
  accessible_root_recording = RecordingStudio.create_root_recording!(accessible_workspace, actor: user)
  private_root_recording = RecordingStudio.create_root_recording!(private_workspace, actor: user)

  unless RecordingStudioAccessible.authorized?(actor: user, recording: root_recording, role: :edit)
    seeder = User.find_or_create_by!(email: "lists-seeder@admin.com") do |u|
      u.password = "Password"
      u.password_confirmation = "Password"
    end
    unless RecordingStudioAccessible.authorized?(actor: seeder, recording: root_recording, role: :admin)
      result = RecordingStudioAccessible.bootstrap_owner_access!(recording: root_recording, actor: seeder)
      raise result.error if result.failure?
    end
    result = RecordingStudioAccessible.grant_access(
      recording: root_recording,
      actor: user,
      role: :edit,
      manager_actor: seeder
    )
    raise result.error if result.failure?
  end

  folder_recording = find_or_record_child.call(folder, root_recording, root_recording)

  page_recording = find_or_record_child.call(page, root_recording, folder_recording)
  notes = Page.find_or_create_by!(title: "Field Notes")
  notes_recording = find_or_record_child.call(notes, root_recording, folder_recording)
  seed_recent_lists.call(root_recording, page_recording, notes_recording)

  ["Dezeen", "ArchDaily", "Design Milk"].each do |title|
    already_on_client = Page.where(title: title).any? do |page|
      RecordingStudio::Recording
        .kept
        .exists?(
          recordable: page,
          root_recording: accessible_root_recording,
          parent_recording: accessible_root_recording
        )
    end
    next if already_on_client

    magazine = Page.create!(title: title)
    find_or_record_child.call(magazine, accessible_root_recording, accessible_root_recording)
  end
ensure
  Current.actor = previous_actor
end

puts "Seeded: admin@admin.com / Password"
puts "Seeded: Workspace '#{workspace.name}' with root recording ##{root_recording.id}"
puts "Seeded: Workspace '#{accessible_workspace.name}' with root recording ##{accessible_root_recording.id}"
puts "Seeded: Workspace '#{private_workspace.name}' with root recording ##{private_root_recording.id}"
puts "Seeded: Folder '#{folder.name}' and page '#{page.title}'"
