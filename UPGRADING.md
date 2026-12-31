# Upgrading

This gem records upgrade notes in [MIGRATION_NOTES.md](MIGRATION_NOTES.md). Each version section lists what changed and the pin to use.

## Upgrading To 0.26.0

No database migration is needed.

### What Changed

- Development and dummy Gemfiles pin the current Recording Studio GitHub tags: Recording Studio `v7.17.0`, Flatpack `v0.5.42`, Orderable `v0.13.0`, Accessible `v0.71.0`, Trashable `v1.4.0`, Metrics `v0.12.0`, MCP UI `v0.16.0`, Admin `v2.34.1`, API `v1.33.0`, Icons `v0.6.0`, Logs `v0.10.0`, and Moveable `v6.2.0`. The dummy also pins Root Switchable `v0.23.0` and Cache `v0.11.0`.
- Gemspec runtime floors are unchanged. Hosts that install this gem from RubyGems keep the same dependency ranges.
- Hosts on API `>= 1.26` still need `config.root_type` (the dummy uses `"Workspace"`).
- Hosts that render `recording_studio/default_layout` without calling `recording_studio_layout` need `helper RecordingStudio::LayoutHelper`. The dummy ApplicationController now includes that helper.

### Upgrade Steps

Pin `v0.26.0`. No migration is required. Hosts that copy the dummy or development pins should move those GitHub tags with this release.

See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0260).

## Upgrading To 0.25.1

No database migration is needed.

### What Changed

- List items may point at a recording in another workspace when `target_readable` allows it. The default is Accessible `:view` on that recording. Omit `actor:` and add and items use `Current.actor` when it is defined. With no actor, add rejects a different workspace and items return only same-workspace members.
- Hosts set `RecordingStudioLists.configuration.target_readable` for published-visibility. Lists does not call Presskits, Publishable, or Users.
- Add, remove, and create still need `:edit` on the list and on the current workspace. Lists are still created under `current_root_recording`.
- `RecordingStudio::Lists.items(list, actor:)` omits items that actor cannot read. The list page passes `current_actor`.
- `recording_studio_add_to_list(..., presentation: :modal, sign_in_url:)` paints a cache-safe heart. The first HTML has no auth check and no frame `src`. Click loads `GET /lists/add_to_list_modal`.
- `sign_in_url` and `return_to` drop `javascript:` and other unsafe schemes. `return_to` stays a same-origin path. `sign_in_url` may be a path or a same-host `http`/`https` URL. Signed-out modal loads do not look up `recording_id`. Signed-in `GET /lists/add_to_list_modal`, `POST /lists`, `POST /lists/:id/items`, `list_add`, and list index `recording_id` treat an unreadable `recording_id` the same as a missing one.
- If the host authenticates every engine request, skip that check for `GET /lists/add_to_list_modal` so a signed-out visitor still receives the prompt.

### Upgrade Steps

Pin `v0.25.1`. No migration is required. Dropdown callers stay the same. For a cached or embedded heart, pass `presentation: :modal` and a sign-in URL. If guests should save published records, set `config.target_readable`.

See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0251).

## Upgrading To 0.25.0

No database migration is needed.

### What Changed

- Index rows are list names. List is a registered page action. On the full page it opens `/lists/new`. Inside a modal it pushes `/lists/new` in that modal.
- Edit and Delete are registered page actions on the list page, including a modal header. Delete sits under More. A view-only actor can still open the list and does not see those controls.
- Item remove on the list page is a trash button. The first click shows Confirm and Cancel. Confirm removes the item.
- The gem requires Flatpack `>= 0.3.14`. Development and dummy apps pin Flatpack `v0.5.26`.

### Upgrade Steps

No migration is required. Hosts need `flat_pack >= 0.3.14`. Hosts that replaced the list views keep those overrides. The list show view uses a trash button for item remove. On the full page, List opens `/lists/new`. The `new-list` dialog, `/lists/new`, and `X-Lists-Menu: 1` stay available.

See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0250).

## Upgrading To 0.24.1


No database migration is needed.

### What Changed

- Accessible lists and membership lookups are memoized for the request. A write through `RecordingStudio::Lists` clears that request state.
- `recording_studio_preload_add_to_list(recordings)` loads membership for several recordings in one query.
- The web add-to-list menu loads in a lazy Turbo Frame from `GET /lists/add_to_list_menu`. The first paint is the same trigger as before.
- MCP add-to-list still paints rows on the card.

### Upgrade Steps

Pin `v0.24.1`. No migration is required. Web callers of `recording_studio_add_to_list` stay the same. Hosts that copied `_add_to_list.html.erb` should keep the trigger on the page and load list rows through the frame. Hosts that render a grid of hearts can call `recording_studio_preload_add_to_list(recordings)` before the loop.

See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0241).
