# Upgrading

This gem records upgrade notes in [MIGRATION_NOTES.md](MIGRATION_NOTES.md). Each version section lists what changed and the pin to use.

## Upgrading To 0.24.1

No database migration is needed.

### What Changed

- Accessible lists and membership lookups are memoized for the request. A write through `RecordingStudio::Lists` clears that request state.
- `recording_studio_preload_add_to_list(recordings)` loads membership for several recordings in one query.
- The web add-to-list menu loads in a lazy Turbo Frame from `GET /lists/add_to_list_menu`. The first paint is the trigger. A heart fills when the recording is already on a list.
- MCP add-to-list still paints rows on the card.

### Upgrade Steps

Pin `v0.24.1`. No migration is required. Web callers of `recording_studio_add_to_list` stay the same. Hosts that copied `_add_to_list.html.erb` should keep the trigger on the page and load list rows through the frame. Hosts that render a grid of hearts can call `recording_studio_preload_add_to_list(recordings)` before the loop.

See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0241).
