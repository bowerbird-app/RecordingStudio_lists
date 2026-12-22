# Upgrading

This gem records upgrade notes in [MIGRATION_NOTES.md](MIGRATION_NOTES.md). Each version section lists what changed and the pin to use.

## Upgrading To Unreleased

No database migration is needed.

### What Changed

- Index rows are list names. List is a registered page action. On the full page it opens `/lists/new`. Inside a modal it pushes `/lists/new` in that modal.
- Edit and Delete are registered page actions on the list page, including a modal header. Delete sits under More. A view-only actor can still open the list and does not see those controls.
- Item remove on the list page is a trash button. The first click shows Confirm and Cancel. Confirm removes the item.
- The gem requires Flatpack `>= 0.3.14`. Development and dummy apps pin Flatpack `v0.5.26`.

### Upgrade Steps

No migration is required. Hosts need `flat_pack >= 0.3.14`. Hosts that replaced the list views keep those overrides. The list show view uses a trash button for item remove. On the full page, List opens `/lists/new`. The `new-list` dialog, `/lists/new`, and `X-Lists-Menu: 1` stay available.

See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-unreleased).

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
