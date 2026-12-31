# Recording Studio Lists

A list is a child recording under a parent you choose. Each member is a list item recording that points at another recording. That recording may live in another workspace when `target_readable` allows it.

## Mount

Add `recording_studio_lists`, `recording_studio_accessible`, and `recording_studio_orderable` to the host Gemfile.
The gemspec requires Recording Studio `>= 7.0`, `< 8.0`, Accessible `>= 0.44.0`, `< 1.0`, and Orderable `>= 0.10.0`, `< 1.0`. List screens check access on the list recording.
Orderable owns sibling position on recordings; lists opts `List` into that capability
for `ListItem` children. Copy Accessible and Orderable migrations, then lists, and migrate Orderable first.

```bash
bin/rails generate recording_studio_orderable:migrations
bin/rails generate recording_studio_lists:migrations
bin/rails db:migrate
```

The install generator mounts the engine at `/recording_studio_lists` so `/` stays the host home. Pass `--mount-path` to change that prefix.

```ruby
mount RecordingStudioLists::Engine, at: "/recording_studio_lists"
```

The screens are `/recording_studio_lists/lists`, `/recording_studio_lists/lists/new`, `/recording_studio_lists/lists/:id`, and `/recording_studio_lists/lists/:id/edit`. The dummy app mounts at `/` for its own screens.

## Enable

Register both recordable types in the host initializer. Enable `:lists` on the host root type. The dummy app enables it on Workspace.

Dummy credentials (`test/dummy/config/credentials.yml.enc`) are encrypted with the shared RecordingStudio_* development master key. Set `RAILS_MASTER_KEY` or put that key in `test/dummy/config/master.key` (gitignored). Keep the encrypted file; do not generate a per-repo dummy key.

```ruby
config.recordable_types = [
  "Workspace",
  "Folder",
  "Page",
  "RecordingStudio::Lists::List",
  "RecordingStudio::Lists::ListItem"
]

RecordingStudio.enable_capability(:lists, on: Workspace)
```

`RecordingStudio::Lists::List` already includes Orderable for its list-item
children. Hosts do not enable `:orderable` separately for lists.

`RecordingStudio::Lists.add` writes the next Orderable position (`max + 1`) and
does not call Orderable `append!` / reorder. Membership add therefore does not
renumber siblings, log a `reordered` event, or run Orderable's reorder access
check — same as main.

## Ruby

```ruby
list = RecordingStudio::Lists.create(parent: parent, name: "Reading", description: "Magazines")
RecordingStudio::Lists.update(list, name: "Edited", description: "Notes", actor: actor)
RecordingStudio::Lists.add(list, page)
RecordingStudio::Lists.items(list)
RecordingStudio::Lists.remove(list, page)
RecordingStudio::Lists.lists(parent)
RecordingStudio::Lists.addable(list)
RecordingStudio::Lists.find(list.id)
RecordingStudio::Lists.delete(list)
```

`create` accepts `idempotency_key` and `actor`. `add` and `update` accept `actor`. Pass a recording or its id.

When Recording Studio API is loaded, this gem registers `RecordingStudio::Lists::List` on each named API except `operations`. Default API create is not used, because it would skip `RecordingStudio::Lists.create`. When Recording Studio MCP is also loaded, the gem registers named tools onto the public endpoints. MCP is optional.

| Verb | Path | Accessible role |
|---|---|---|
| GET | `/recording_studio_api/api/v1/lists?parent_id=` | `:view` on the parent |
| GET | `/recording_studio_api/api/v1/lists/:id` | `:view` on the list |
| POST | `/recording_studio_api/api/v1/lists` | `:edit` on the parent |
| PATCH | `/recording_studio_api/api/v1/lists/:id` | `:edit` on the list |
| DELETE | `/recording_studio_api/api/v1/lists/:id` | `:edit` on the list |
| POST | `/recording_studio_api/api/v1/lists/:id/actions/list_add` | `:edit` on the list |
| POST | `/recording_studio_api/api/v1/lists/:id/actions/list_remove` | `:edit` on the list |
| GET | `/recording_studio_api/api/v1/lists/:id/actions/list_items` | `:view` on the list |

`parent_id` is optional for index (`list_lists`) and create (`create_list`): omit it to list or create under the connected workspace. `recording_id` is optional on that same index. Pass it to learn which lists already contain that record. Each row then includes `contains`: true when the list has the record, false when it does not. That boolean is present for every returned list, including lists the caller can view but cannot change. The same rows include `editable`: true when AccessibleLists `:edit` includes that list, the same lookup add and remove use. False means view only. Leave `recording_id` out and `contains` and `editable` are omitted. The record must be in this API scope and readable. A list, a list item, or an unreadable record is rejected. An unknown id, or an id outside this scope, is not found. `RecordingStudio::Lists.member_list_ids` is the lookup the menu and the index share. Passing `parent_id` still looks that parent up in this API scope. A parent outside the connected workspace is not found. Index uses `AccessibleLists.for` (`:view`) and paginates with `limit` and `pagination_token`. Writes send `name` and `description` at the root of the body. `list_add` and `list_remove` take `recording_id`. Pass a recording id you already have. Call `list_lists` with `recording_id` before add or remove when you need that checked state. `list_add` returns `contains: true`. `list_remove` returns `contains: false`. Removing a record that is not on the list is rejected. Both keep the existing list fields. MCP and OpenAPI titles for the public membership actions are Add to list, Remove from list, and List items. The registration tag is Lists. Published paths use the List tag. List item CRUD and Orderable reorder are not on this resource. `list_add` still rejects a self target, an unreadable target, and a list item. A list cannot be the parent of another list. Public membership actions are `list_add`, `list_remove`, and `list_items`. OpenAPI for `list_items` and `list_addable` is `records` of `id` and `type`. A declared 200 schema replaces the record schema. Hosts need `recording_studio_api` 1.31.0 or newer in the 1.x line. `name` is a string and `description` is a nullable string on `output_keys`. `contains` and `editable` are booleans on the `list_lists` record schema. `contains` is also on the `list_add` / `list_remove` list schema. `list_addable` is not registered on boot. A host that calls `RecordingStudioLists::Api.register_api(:operations)` still gets `list_addable` on that API. Those names do not collide with other gems' `:add`, `:remove`, `:items`, and `:addable` names. Recording Studio API member actions require a capability name and `applicable_to?` checks it, so these actions use `:list_membership` on List. The list type lists them with `auto_capability_actions: false`. List does not enable `:lists`. Other orderable types do not get these actions. A public call to `list_addable` is rejected.

Install Recording Studio API in the host if you want the JSON surface:

```sh
bin/rails generate recording_studio_api:install
bin/rails generate recording_studio_api:migrations
bin/rails db:migrate
```

Turn on `:api_access_point` on roots that should hold API clients, and add `RecordingStudioApi::ApiClient` to `access_actor_types`.

When Recording Studio MCP is loaded, include `RecordingStudioLists::McpCopy.tool_names[:public]` on the public server: `list_lists`, `show_list`, `create_list`, `update_list`, `delete_list`, `add_to_list`, `remove_from_list`, `list_list_members`. Include `tool_names[:operations]` on the operations server: `lists-total`, `lists-over_time`, `list_items-total`, `list_items-over_time`. Those are catalog metric names, not list CRUD tools. Membership listing is `list_list_members` because Presskits already owns `list_items`. A list is a saved workspace collection, not a press kit ListSection. Trash stays with Trashable. Access grants stay with Accessible.

When Recording Studio Metrics is loaded, this gem registers `lists.total`, `lists.over_time`, `list_items.total`, and `list_items.over_time`. MCP catalog names are `lists-total`, `lists-over_time`, `list_items-total`, and `list_items-over_time`. Metrics is optional and staff-only on the operations API. The host still calls `RecordingStudioMetrics::Api.register!(api: :operations)` to publish the catalog. The grant must hold `:view` on the Admin access recording. A workspace token is denied. Metrics deny when Admin is not loaded. `from`, `to`, and `interval` are arguments on the over_time metrics only.

List screens check Accessible on that list recording through `authorize_recording!`. Show needs `:view`. New and create need `:edit` on the current root. Edit, update, destroy, add, and remove need `:edit` on the list. Index and the add-to-list menu use `RecordingStudioAccessible.recording_ids_for` (`:view` on index, `:edit` on the menu). A denial uses the same 404 or missing-list redirect as an unknown id, not 403. `InvalidList` is rescued controller-wide (index included) as 404. Create with no current root still redirects with "Choose a place for this list first." New with no current root still renders the form. Grant on the root covers lists through inheritance. The Ruby helpers do not check access.

`update` requires a list recording. A missing list, or any other recordable, raises `InvalidList`. A blank name raises `BlankName` and writes nothing. Surrounding spaces are removed from the name. A blank `description` is stored as `nil`. If you omit `description`, the description is cleared. The recording id stays the same. Recording Studio stores a new list snapshot and an `updated` event.

## Admin

When the host loads Recording Studio Admin and Recording Studio Metrics, this gem adds a site section named `lists`. The section shows how many lists exist, how many items are on them, a compact line for each over the last 4 weeks, and a link to List activity.

List activity starts on the last 4 weeks. Change the dates, or group by day, week, or month. The screen shows how many lists were created in that range and how many items were added. Both series are lines on the activity chart. Axis dates come from `RecordingStudioAdmin::DateAxisLabels`.

The section registers from the engine only when Admin is loaded, and only finishes registering when Metrics is loaded too. Hosts that allowlist admin sections on a root add `section :lists`, or the section stays off that root.

```ruby
class Workspace < ApplicationRecord
  include RecordingStudioAdmin::AllowsAdminSections

  recording_studio_admin_sections do
    section :lists
  end
end
```

## Screens

The index lists names. List sits with the page actions. On the full page it opens `/lists/new`. `/lists/new` is the full-page form, including when add-to-list sends someone there for a description. Each index row is the list name. Edit and Delete sit with the page actions on the list page, and only when the actor can edit that list. Delete sits under More. New list and edit list ask for a name and an optional description. Create list stays quiet until a field changes, then turns solid. The list page removes a member. A member name is a link when the host can route that record, and plain text otherwise.

## Open a list screen in a modal

A host can open the index, the new-list form, a list, or the edit form inside a Flatpack navigable modal. Set `navigable: true` and point `src` at that path. Flatpack requests the path with `Turbo-Frame` set to `<modal id>-screen`. The screen comes back in that frame, without the page title or the page back nav.

```erb
<%= render FlatPack::Button::Component.new(
  text: "Lists",
  data: { modal_id: "lists-browser" }
) %>

<%= render FlatPack::Modal::Component.new(
  id: "lists-browser",
  title: "Lists",
  navigable: true,
  src: lists_path
) %>
```

`src` can be `lists_path`, `new_list_path`, `list_path(list)`, or `edit_list_path(list)`. Links from one list screen to another stay in the frame. The modal back button returns to the previous screen. On the full page, List opens `/lists/new`. The index still includes the `new-list` dialog. Saving from that dialog closes it, shows "List created.", and puts the name on the index. Inside any other modal, List sits in the modal header and opens the new-list form in that same modal, and saving stays there.

On the list page, Edit and Delete sit with the page actions on the full page and in the modal header. Delete sits under More. A view-only actor can open the list and does not see those two controls. Delete in a modal stays in that modal and returns to the lists index. Index rows stay names only. Each item row has a trash button. The first click shows Confirm and Cancel. Confirm removes that item.

Use a modal id other than `new-list`. That id belongs to the dialog on the full-page index.

Flatpack modal screens take a title and have no subtitle slot. On the list page, the description and the item count render in the screen body. A member name that can open a record leaves the modal and loads that record on the full page.

A blank name stays on the form with "Name can't be blank." Other create errors stay on the form inside the modal. The same errors on the full page still redirect. `X-Lists-Menu: 1` still returns JSON when a modal frame header is also present. Add to list is unchanged.

Static interface copy on these screens (and the add-to-list menu), controller flashes, error messages, and JS client strings resolve through `RecordingStudio.t` under `recording_studio.lists` at the render site. When the active locale has no value, fallback comes from the loaded English (host overrides included), then a caller `default:`, then the gem-shipped `config/locales/en.yml` registered at boot. Only this gem’s `recording_studio.lists.*` keys use `RecordingStudio.t`; host or other-namespace keys stay on `I18n.t` with their original `default:`. A plain `default:` with no interpolation is returned as a plain (non-html_safe) String, so views will escape it. Interpolating caller `default:` on a missing `_html` key is stricter than view `t` (args escaped, result html_safe). Public model defaults stay English. Hosts can override or translate those keys; there is no dependency on `recording_studio_internationalization`. Requires Recording Studio `>= 7.0`, `< 8.0`. The gemspec requires `flat_pack >= 0.3.14` so a navigable modal screen can draw page-nav actions in the header. The dummy app and the development Gemfile pin Recording Studio `v7.17.0` and Flatpack `v0.5.42`. Create a root with `RecordingStudio.create_root_recording!(recordable, actor:)`. `root_recording_for` only finds one.

## Layout

`RecordingStudioLists.configuration.layout` chooses the layout for list screens.

Leave it `nil` to use `RecordingStudio.configuration.layout`, then `"recording_studio/default_layout"`. Set `false` to render with no layout. Set a layout name to force that layout. Set a callable when the layout depends on the request. The callable must take `controller:` as a keyword. A blank name or a positional callable raises `ArgumentError`.

```ruby
RecordingStudioLists.configure do |config|
  config.layout = "application"
end
```

The default layout draws the title and subtitle from `content_for`. List screens do not render a second page title. The back row is Back. List, Edit, and Delete register as page actions, and the default layout draws them beside that row. List opens `/lists/new`. The dialog loads `/lists/new` into a frame. A blank name stays in the dialog. A saved list closes the dialog, shows "List created.", and puts the name on the index. Opening `/lists/new` on its own still uses the page. A request whose `Turbo-Frame` header is `<modal id>-screen` skips this layout and renders that screen in the frame. See [Open a list screen in a modal](#open-a-list-screen-in-a-modal). Index rows are list names. Edit and Delete sit with the page actions on the list page when the actor can edit that list. Delete sits under More. Item remove stays on the row as a trash button. The first click shows Confirm and Cancel. Confirm removes the item.

## Add to a list

`recording_studio_add_to_list` drops a menu on any page that already has a recording. It is not part of the list screens.

```erb
<%= recording_studio_add_to_list(page) %>
<%= recording_studio_add_to_list(page, icon: "heart", icon_only: true, round: true) %>
<%= recording_studio_add_to_list(
  page,
  presentation: :modal,
  sign_in_url: new_user_session_path,
  icon: "heart",
  icon_only: true,
  round: true
) %>
```

`presentation:` defaults to `:dropdown`. `:modal` paints the same heart with a Flatpack modal. The first HTML does not check sign-in and does not set a Turbo Frame `src`, so a cached page can reuse it. Clicking the heart opens the modal and loads `GET /lists/add_to_list_modal`. Signed-in visitors with an editable current workspace see their own lists. Signed-out visitors see Sign in when `sign_in_url` is a safe path or a same-host `http`/`https` URL. A signed-out modal load does not look up `recording_id`. If the host authenticates every engine request, skip that check for `add_to_list_modal` so a signed-out visitor still receives the prompt.

Set `config.target_readable` when a host should treat published records as readable without Accessible `:view`. The callable receives `recording:` and `actor:`. Omit `actor:` and add and items use `Current.actor` when it is defined. With no actor, add rejects a different workspace and items return only same-workspace members. The default is Accessible `:view` when an actor is present. A signed-in modal load and `POST /lists/:id/items` treat an unreadable `recording_id` the same as a missing one.

The dropdown menu lists names under the current root that the actor can edit. It reads that actor from `Current.actor` through `add_to_list_actor`, so a host `current_actor` helper is left alone. The first paint is the trigger. Opening the dropdown loads the names in a lazy Turbo Frame from `GET /lists/add_to_list_menu`. Each name is rendered with a check icon. The check is hidden until the recording is on that list, then it sits to the right of the name so the name stays put. Choosing a name shows or hides that check. The page stays put. List opens a name field in the menu. That field sits in a FlatPack stack aligned to stretch, so Name fills the menu when a long list name widens it. Save stays at the start of a nested stack. Saving creates the list, adds the recording, and shows the check on the new name. The lists page still uses the new-list form when a description is needed.

Accessible lists and membership lookups run once per request and are reused for every heart on the page. A create, rename, add, remove, or delete through `RecordingStudio::Lists` clears that request state. A page that renders several hearts can call `recording_studio_preload_add_to_list(recordings)` first so membership for those recordings loads in one query.

A widget that has no saved recording yet uses the same helper:

```erb
<%= recording_studio_add_to_list(mode: :mcp, icon: "heart", icon_only: true, round: true) %>
```

`mode:` defaults to `:web`. Web mode still requires a recording. `:mcp` skips the recording lookup and renders the same menu markup. Card mode is a Stimulus value from that `mcp:` local. The web path still posts through the lists routes. The card path does not fetch, post, or send a CSRF token.

The host widget must pin mcp_ui `>= 0.15.2`. Lists registers `recording-studio-lists--add-to-list` with `RecordingStudio::MCP_UI.register_controller`. Hosts generate the widget entrypoint and rebuild the IIFE. The controller waits for `window.mcpUI` or the `mcp-ui:ready` event on connect, paints `window.mcpUI.data().lists` when that array is present, then calls `list_lists` with `recording_id` from the Stimulus value, or from the open record when that value is the kit placeholder `$record.id`. On the open record, a non-empty string `list_recording_id` wins; otherwise it uses `id`. Host gems send optional `list_recording_id` when the card's `id` is not the recording a list should hold. `list_lists`, `add_to_list`, and `remove_from_list` all send that same `recording_id`. Opening the dropdown refreshes `list_lists` again. Each row's `contains` is true or false. `editable` is true when the actor can change that list, using the same AccessibleLists `:edit` lookup as add and remove. `editable: false` rows use the same FlatPack disabled item as web and make no add or remove call. The trigger heart is solid when any row has `contains: true`, and outline when none do. An editable row flips its check immediately, then calls `add_to_list` or `remove_from_list`. That row stays disabled until the call finishes. A rejected call, an error result, or `mcp-ui:form-error` rolls the check back and writes the existing error line. Success still refreshes both the rows and the heart from `list_lists`, updating existing rows in place so the FlatPack menu stays open. New lists get a cloned row. Names are set with `textContent`. Create uses the same List control as web. A successful MCP create calls `create_list`, then `add_to_list` with the new list id and the current recording id, clears the name field, and closes that panel. If add fails, the list stays, the error line shows the failure, and the panel stays open. `create_list` does not send `parent_id`. The connected workspace is the default, the same as `list_lists`. Tool names come from `RecordingStudioLists::McpCopy::PUBLIC_TOOL_NAMES`. A tool that is only in the access grant does not run. With no preload and no `rows:`, the first fetch shows "Looking for lists…" instead of "No lists yet."

The component root and the dropdown menu panel set `data-mcp-skip`. MCP UI boot ignores bind and document click delegation inside those nodes. It does not call `preventDefault`. The trigger keeps FlatPack's `data-action` toggle. FlatPack moves the panel to `document.body` when the menu opens, so the panel needs its own skip. The partial also writes a unique id on that panel and `data-recording-studio-lists--add-to-list-menu-id-value` on the root. The Stimulus controller finds its panel with `document.getElementById` after the move. There are no other `data-mcp-*` attributes inside the component. The root also sets `data-recording-studio-lists--add-to-list-recording-id-value`. MCP "New list" is a button so it does not navigate to `#`.

Pass `rows:` to preview membership before the tools run. Each row is a name plus `contains` (`true` or `false`). A preview `contains: nil` still means the row has no add or remove call. Omit `rows:` in the widget. The widget fills the menu from `list_lists` `records`, and from `window.mcpUI.data().lists` when the host already put that array on the open record. `editable: false` rows render unpressable, matching web. A preview row with `contains: true` fills the heart until `list_lists` returns. Web mode still uses `icon_variant:` for a single icon. Card mode with a named icon draws outline and solid hearts and toggles them from membership.

The gemspec depends on mcp_ui `>= 0.15.2`. Development Gemfiles pin mcp_ui `v0.16.0` and do not load the engine. Registration is skipped when mcp_ui is not loaded. The dummy preview at `/mcp-add-to-list` links that gem's widget stylesheet. `/mcp-add-to-list?empty=1` shows the empty menu. That page hosts several pickers. "Not in a list" uses a record that is on no list, so its heart stays empty. "In a list" uses a record that is already on a list.

Pass `text:`, `icon:`, `icon_only:`, `round:`, `style:`, `size:`, `show_chevron:`, `placement:`, `parent:`, or `return_to:` when the defaults are wrong. `text: ""` leaves the label off a labeled trigger. `icon:` is any heroicon name. Omit `show_chevron:` to keep the arrow on a labeled trigger and hide it on an icon-only trigger. `show_chevron: false` hides the arrow. `icon_only: true` with `show_chevron: true` raises `ArgumentError`. `round: true` draws a circle. `round:` must be `true` or `false`. An icon-only trigger with a blank `text:` uses `recording_studio.lists.add_to_list.icon_only` ("Add to list") as its accessible name. A non-blank `text:` is that name instead. `parent:` defaults to the current root. Hosts using the add-to-list menu need the gem's Flatpack floor (`>= 0.3.14`). Flatpack 0.2.0 draws icons on the server and provides the `FlatPack::Button::Dropdown` host hooks (`menu_class:`, `menu_attributes:`, `icon_position:`, `keep_open:`, `menu_form`) plus `icon_only:` and `round:`.
