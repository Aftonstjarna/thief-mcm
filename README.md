# Mod Configuration Menu (MCM) (`ae-mcm.kpf`)

**Author:** Aftonstjarna

Adds an in-game Mod Configuration Menu to *Thief: The Dark Project Remastered*,
accessible from **Main Menu** → **Extras**. Lets you toggle booleans, adjust
numeric and option settings in `cam_user.cfg`, and rebind mod hotkeys in
`user.bnd` without leaving the game.


https://github.com/user-attachments/assets/e872eb00-699f-4877-a199-35954cce7c29


## Built-in Mod Pages

MCM includes **Engine Tweaks** and the bundled **Toggle HUD** script out of the
box. The other pages provide configuration menus for separate mods that you
install individually.

### Included in MCM

- **Engine Tweaks** (pinned at top): live setting search bar (`Ctrl+F`), Default
  Startup FM (Last Played, The Dark Project, or any installed `.kpf` / Steam
  Workshop FM), **Advanced: Show Config & Bind Details** (off by default;
  reveals config/bind filenames in section headers and the live config line in
  the footer), UI scale factor/multiples,
  integer UI scaling, status HUD height/margin, item icon height & auto-hide
  timer, Toggle HUD hotkey (KBM & Gamepad, requires `ae-mcm.kpf` enabled)
  with **Hide Crosshair with HUD** option, subtitle font/sizing,
  texture/lightmap filtering & mipmaps, classic model detail, fog/weather/sky/bloom
  tweaks, `slowframe` min frame time, physics rate, jump speed boost, enhanced
  mantling, rope lengths, corpse physics, AI body tracing, walk/run/creep
  movement keybinds (Thief 2-style walk forward, run hold/toggle, creep
  hold/toggle and forward/backwards), and console edit keybind.

### Pre-configured External Mods (Installed Separately)

These mods are **not** bundled with MCM — download and install any you want
to use from their own repositories. Their config pages appear automatically when
the matching `.kpf` mod is installed and enabled in **Extras** → **Mods**:

- **[Commitment Issues](https://github.com/Aftonstjarna/thief-commitment-issues):**
  guarded quicksave/quickload binds, enable toggles, HP % thresholds, enemy
  alert thresholds, and notice display.
- **[Detection Notification](https://github.com/Aftonstjarna/thief-detect-notify):**
  detector name toggle and display duration.
- **[Mid-Mission Stats](https://github.com/Aftonstjarna/thief-mid-mission-stats):**
  keyboard/mouse and gamepad keybinds.
- **[Safe Autosave](https://github.com/Aftonstjarna/thief-safe-autosave):**
  start/HUD notification toggles, interval, save slot, and shared HP/alert
  safety thresholds.

## Included Files

- `mods/ae-mcm.kpf`
- `local/menu/dialog_mcm_confirm.rml`
- `local/menu/main.rml`
- `local/menu/mcm.rml`
- `local/menu/main_extras.rml`
- `local/menu/rcss/mcm.rcss`
- `local/menu/lua/campaign.lua`
- `local/menu/lua/mcm.lua`
- `local/menu/lua/mcm_registry.lua`
- `local/menu/lua/mcm_store.lua`

## Installation

1. Open your *Thief: The Dark Project Remastered* install folder (`$GAME_DIR`)
   (In Steam: right-click the game → **Manage** → **Browse local files**).
2. Extract `ae-mcm-<version>.zip` directly into `$GAME_DIR/` so
   `mods/ae-mcm.kpf` goes into `$GAME_DIR/mods/` and `local/menu/...`
   goes into `$GAME_DIR/local/menu/`.
3. **Add the `-local` launch option** (required so the game loads the menu files in `local/`):
   - **Steam:** Right-click **Thief: The Dark Project Remastered** → **Properties** → **General** → **Launch Options** and add `-local`.
   - **GOG Galaxy:** Select the game → **Configure** (slider icon) → enable **Custom executables / arguments** → add `-local` to **Arguments** on `Thief1Remastered.exe`.
   - **Standalone GOG (Windows shortcut):** Right-click `Launch Thief - The Dark Project Remastered` → **Properties** → append `-local` to **Target** (outside the closing quote, e.g. `"...\Thief1Remastered.exe" -local`).
   - **Heroic (Linux / SteamOS):** Open game **Settings** → **Advanced** → add `-local` under **Game Arguments**.
4. Launch the game, open **Extras** → **Mods**, enable **Mod Configuration
   Menu (MCM)**, and click **Apply** *(required for the bundled Toggle HUD
   hotkey; optional if you only use the config menu)*.

Changes are saved automatically when exiting the Mod Config screen (or via
**Save Now** / `F5`). Dark Engine config overrides persist in `kexengine.cfg`
and are re-applied automatically on Main Menu startup by
`local/menu/lua/mcm_store.lua`, while keybinds save to `user.bnd`:

- **Windows:**
  ```text
  %USERPROFILE%\Saved Games\Nightdive Studios\Thief Remastered\kexengine.cfg
  %USERPROFILE%\Saved Games\Nightdive Studios\Thief Remastered\user.bnd
  ```
- **Linux / SteamOS (Proton):**
  ```text
  ~/.local/share/Steam/steamapps/compatdata/4200960/pfx/drive_c/users/steamuser/Saved Games/Nightdive Studios/Thief Remastered/kexengine.cfg
  ~/.local/share/Steam/steamapps/compatdata/4200960/pfx/drive_c/users/steamuser/Saved Games/Nightdive Studios/Thief Remastered/user.bnd
  ```

### Example installed folder layout

Extracting `ae-mcm-<version>.zip` into the root of your game install folder
places `local/` alongside the base `menu/` folder (multiple `-local` mods share
`local/menu/`) and `ae-mcm.kpf` inside `mods/`:

```text
Thief The Dark Project Remastered/
├── local/
│   └── menu/
│       ├── lua/
│       │   ├── campaign.lua
│       │   ├── mcm.lua
│       │   ├── mcm_registry.lua
│       │   └── mcm_store.lua
│       ├── rcss/
│       │   └── mcm.rcss
│       ├── dialog_mcm_confirm.rml
│       ├── main.rml
│       ├── main_extras.rml
│       └── mcm.rml
└── mods/
    └── ae-mcm.kpf
```

### Why `local/` and `-local` are required

KEX mounts each archive in `mods/` under a `mods/<name>/` prefix, so a `.kpf` mod cannot override KEX's root menu screens (`menu/main.rml`, `menu/main_extras.rml`, `menu/mcm.rml`, `menu/lua/campaign.lua`). Passing `-local` mounts `<game_dir>/local/` onto the KEX virtual filesystem root at startup, letting MCM update those menu files without modifying `base.kpf`. External mods do not need `-local` files because MCM loads each enabled mod's `mcm.rml` directly from its own `mods/<slug>/` path.

## Extending MCM for Other Mods

MCM discovers enabled `.kpf` mods automatically through KEX's `shock2_mods`
list (`Extras` → `Mods`). External mod authors can register a config page with
no filename collisions using any of the options below:

### 1. Self-contained inside your `.kpf` (Recommended)

Because KEX mounts each enabled `mods/<your_mod>.kpf` archive under
`mods/<your_mod>/`, you can place an `mcm.rml` file directly at the root of
your `.kpf` (no `-local` files needed). When **Mod Config** opens, MCM loads
`mods/<your_mod>/mcm.rml` and runs its script block:

```xml
<!-- mods/my_cool_mod.kpf -> mcm.rml -->
<rml>
    <head>
        <script src="mcm.lua"></script>
    </head>
    <body></body>
</rml>
```

```lua
-- mods/my_cool_mod.kpf -> mcm.lua
if mcm_registry and mcm_registry.register then
    mcm_registry.register({
        id = "my_cool_mod",
        title = "My Cool Mod",
        subtitle = "Short description shown in MCM",
        items = {
            { type = "header", label = "General (cam_user.cfg)" },
            {
                type = "bool",
                var = "my_mod_enabled",
                label = "Enable My Mod",
                default = 1,
                desc = "Toggles my mod on or off."
            },
            { type = "header", label = "Keybinds (user.bnd)" },
            {
                type = "bind",
                filter = "kbm",
                label = "Trigger Action",
                command = "set my_mod_trigger 1",
                desc = "Hotkey written to user.bnd."
            }
        }
    })
end
```

Supported item types:
- `header` (`label`)
- `bool` (`var`, `label`, `default`, `desc`)
- `flag` (`var`, `label`, `default`, `desc` — presence-based flag toggled with `set`/`unset`)
- `int` (`var`, `label`, `default`, `min`, `max`, `step`, `prefix`, `suffix`, `zero_label`, `desc`)
- `enum` (`var`, `label`, `default`, `options = { { value, "Label" }, ... }`, `desc`)
- `choice` (`var`, `label`, `default_idx`, `options = { { value_or_nil, "Label" }, ... }`, `desc`)
- `bind` (`filter = "kbm" | "gamepad"`, `label`, `command`, `desc`)

Toggle, integer, enum, and choice items also accept an optional `confirm` table (`title`, `message`, `confirm_label`, `cancel_label`, `when = "enable" | "nonzero" | "always"`) to display a confirmation prompt before applying a change.

Trailing `(cam_user.cfg)`, `(user.bnd)`, or `(.ini)` suffixes on section headers are hidden by default and displayed when **Advanced: Show Config & Bind Details** is turned on.

If your mod is disabled later in **Extras** → **Mods**, MCM hides its page
automatically. Mods with many settings can also pass `searchable = true` in
`mcm_registry.register({...})` to enable the panel search bar.

### 2. Per-mod `-local` Lua script

For users or authors distributing loose `-local` files, MCM also runs
`require("mcm_<your_mod>")` for each enabled mod `<your_mod>.kpf`. Place your
registration file at `local/luamod/mcm_<your_mod>.lua`.

### 3. Direct / legacy

- Edit `local/menu/lua/mcm_registry.lua` directly, or
- Provide `luamod/mcm_addons.lua` (`local/luamod/mcm_addons.lua` or inside one
  `.kpf` archive).

## Changelog

### v1.5.3
- Added optional Thief 2-style **Walk Forward** (`+walk`), **Run (Hold)** (`+runon`), and **Run (Toggle)** (`runon`) binds under **Engine Tweaks** → **Movement Keybinds**.
- Added built-in compatibility with **VIP Mod Manager Integrated (VMMi)** and external campaign loaders: preserves `vmm_*` profile metadata in shared `kexengine.cfg` storage, adds pre/post campaign-load hooks in `campaign.lua` and `mcm_store.lua`, and re-applies saved `cam_user.cfg` tweaks after external campaign reloads.
- Fixed switching to *The Dark Project* (including via **Default Startup FM** / **Last Played**) pushing the three *Thief Gold* missions (*Thieves' Guild*, *The Mage Towers*, and *Song of the Caverns*) out of their campaign order in Mission Select.
- Fixed apostrophes (`'`) in mod titles, descriptions, and search text displaying literally as `&apos;` in MCM menus.

### v1.5.2
- Removed the 255-character `mod_path` warning banner and the **Always Show Mod Path Limit Banner** toggle, which are no longer needed after *Thief: The Dark Project Remastered* Hotfix #1 (`1.1.2`), and automatically clear any previously saved toggle state on load.
- Fixed switching between Fan Missions and campaigns sometimes carrying over the previous campaign's starting mission or mission map.
- Synced `local/menu/main_extras.rml` with the `1.1.2` base menu template.

### v1.5.1
- Fixed the left mod list sidebar compressing mod tabs vertically when many
  mods are enabled (or when the `mod_path` banner is visible); the sidebar now
  scrolls vertically with a scrollbar so all mod tabs keep their full height
  and spacing.

### v1.5.0
- Added a warning banner inside MCM when `mod_path` nears or reaches
  `Thief1Remastered.exe`'s 255-character `BuildModsList` limit (`215+` / `240+`
  chars) or already contains truncated/unresolved mod entries, naming any
  cut-off fragment matched against available mods and advising how to clean it
  up, plus an optional **Always Show Mod Path Limit Banner** toggle
  (`mcm_show_modpath_status`) under **Engine Tweaks** → **Startup & Campaigns**
  to keep the character counter visible when healthy.
- Added optional confirmation dialog support (`dialog_mcm_confirm.rml`) so mod
  items can prompt the user before enabling or changing a setting.
- Added a **Movement Keybinds (`user.bnd`)** section under **Engine Tweaks**
  exposing `+creepon` / `creepon` (hold/toggle) and `+walkslow` /
  `+backslow` (**Creep Forward** / **Creep Backwards**).
- Packaged combined versioned release archive (`ae-mcm-<version>.zip`) with
  `mods/ae-mcm.kpf` and `local/menu/...` at the archive root for
  single-extract installation.

### v1.4.1
- Restyled MCM to match the native Options and Mods menus: pure black interior
  panels inside a dark cast-iron bezel, green/yellow outlined sidebar tabs,
  outline-only setting and keybind rows with no hover fill, checkbox-only
  toggles without redundant `ON`/`OFF` text, green-bordered stepper and search
  boxes, warm parchment section headers and action bar labels, and native
  Options text sizing.

### v1.4.0
- Added the **Advanced: Show Config & Bind Details** toggle (`mcm_show_cfg_details`, off by default, persisted in `kexengine.cfg`) under **Engine Tweaks** → **Startup & Campaigns**. When enabled, section headers show `(cam_user.cfg)` / `(user.bnd)` filenames and the footer displays the live config or keybind line being modified (for example `cam_user.cfg: qs_min_hp_pct 20 (default 50)` or `user.bnd: bind Alt+S "eval qs_hook %squick_save"`).
- Flattened sidebar items, setting rows, and keybind rows in `local/menu/rcss/mcm.rcss` to divider-separated list rows with hover/focus/active highlights instead of nested rounded cards.
- Cleaned up UI copy: removed idle placeholder text, renamed `"Booleans"` section headers to `"Restrictions"` / `"Behavior"` / `"Alerts"`, shortened the search bar placeholder/help text, and removed duplicate trailing cvar names from setting descriptions.

### v1.3.0
- Added a live setting search bar to **Engine Tweaks** to filter settings by
  name, config variable, description, option value, or section (with `Ctrl+F`
  shortcut, match counter, `Clear` button, and keyboard/controller navigation).
- External mods can enable the same search bar on their own page by setting
  `searchable = true` in `mcm_registry.register({...})`.

### v1.2.0
- Added a **Default Startup FM** setting under **Engine Tweaks** → **Startup & Campaigns**
  to launch into **Last Played (Default)**, **The Dark Project**, or any
  installed `.kpf` or Steam Workshop fan mission.
- Fixed **Last Played** startup for Steam Workshop fan missions and switching
  back to **The Dark Project** across restarts.
- Fixed MCM settings failing to load (and conflicting with custom main menu
  backgrounds) while Fan Missions such as *The Tarnished Mirror*, *The Black
  Parade*, or *Shadows of the Metal Age* are active. *(When upgrading from
  v1.1.0, remove the old `local/menu/lua/modscript.lua` file.)*
- Saved `cam_user.cfg` overrides now stay applied after switching campaigns
  mid-session.
- Matched the bottom-left Back button label spacing to the action buttons on the
  right.

### v1.1.0
- Added dynamic multi-mod registration: external `.kpf` mods can ship a
  self-contained `mcm.rml` (+ optional `mcm.lua`) loaded directly via
  `rmlui.contexts.main:LoadDocument` and `UnloadDocument`, or a per-mod
  `local/luamod/mcm_<mod>.lua` script, without filename collisions. Legacy
  `luamod/mcm_addons.lua` also resets `package.loaded` so repeated opens
  re-run cleanly.
- Added automatic enabled-only filtering using KEX's `shock2_mods` list so
  pre-configured and dynamically registered external mod pages appear only when
  their matching `.kpf` is enabled in **Extras** → **Mods** (**Engine Tweaks**
  remains pinned and always visible).

### v1.0.3
- Bundled a single-key in-game HUD toggle (**Toggle HUD** for KBM and Gamepad)
  under **Engine Tweaks** → **Utility Keybinds**, backed by a Squirrel handler
  (`sq_scripts/mcm_hud_toggle.nut` + `gamesys.dml`) in `thief-mcm.kpf` so the
  hotkey toggles `inv_enabled` both off and back on live mid-mission.
- Added the **Hide Crosshair with HUD** option under **Engine Tweaks** → **HUD
  & Inventory** to optionally hide and restore `reticule_enabled` along with the
  HUD.

### v1.0.2
- Fixed settings displaying as **Off** or **Custom** on fresh game startup by
  reading live Dark Engine config values through RmlUi's `thief_options`
  bindings instead of mission-only quest variables.
- Fixed sliders locking after one change and checkboxes failing to toggle
  (including bare-flag `cam_ext.cfg` options such as `new_mantle` and
  `subtitles_show_volume`).
- Added cross-restart persistence via `local/menu/lua/modscript.lua`: MCM
  stores user-modified Dark Engine config overrides in `kexengine.cfg` and
  re-applies them automatically on Main Menu startup, while per-mod **Revert**
  clears only that mod's saved overrides.

### v1.0.1
- Fixed Back navigation and key handling in the Mod Configuration Menu failing
  with an unsupported RmlUi element check, restoring two-level Back (settings
  panel to mod list, then save and exit) for keyboard and controller.
- Fixed settings panel focus detection so pressing Back inside a mod tab
  reliably returns focus to the active mod in the sidebar.

### v1.0.0
- Initial release: in-game Mod Configuration Menu accessible from **Main Menu**
  → **Extras** for editing `cam_user.cfg` booleans, numbers, floats, and string
  options alongside `user.bnd` keybinds.
- Includes a pinned **Engine Tweaks** page (UI scaling, HUD visibility/sizing,
  subtitle font/options, texture/lightmap filtering, atmosphere/bloom,
  `slowframe`, physics, jump boost, and AI tracing) plus alphabetically sorted
  config pages for external mods:
  **[Commitment Issues](https://github.com/Aftonstjarna/thief-commitment-issues)**,
  **[Detection Notification](https://github.com/Aftonstjarna/thief-detect-notify)**,
  **[Mid-Mission Stats](https://github.com/Aftonstjarna/thief-mid-mission-stats)**,
  and **[Safe Autosave](https://github.com/Aftonstjarna/thief-safe-autosave)**.
- Supports keyboard and controller two-level Back navigation (settings panel to
  mod list, then save and exit) and external mod registration via
  `luamod/mcm_addons.lua`.

## AI Notice

This mod and its documentation were created with AI assistance; the maintainer
reviews and playtests all output.
