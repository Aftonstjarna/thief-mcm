# Mod Configuration Menu (MCM) (`thief-mcm.kpf`)

**Author:** Aftonstjarna

Adds an in-game Mod Configuration Menu to *Thief: The Dark Project Remastered*,
accessible from **Main Menu** → **Extras**. Lets you toggle booleans, adjust
numeric and option settings in `cam_user.cfg`, and rebind mod hotkeys in
`user.bnd` without leaving the game.

https://github.com/user-attachments/assets/36413023-b448-4cb1-9acf-6161fad2a43f



## Built-in Mod Pages

MCM includes **Engine Tweaks** and the bundled **Toggle HUD** script out of the
box. The other pages provide configuration menus for separate mods that you
install individually.

### Included in MCM

- **Engine Tweaks** (pinned at top): UI scale factor/multiples, integer UI
  scaling, status HUD height/margin, item icon height & auto-hide timer, Toggle
  HUD hotkey (KBM & Gamepad, requires `thief-mcm.kpf` enabled) with **Hide
  Crosshair with HUD** option, subtitle font/sizing, texture/lightmap filtering
  & mipmaps, classic model detail, fog/weather/sky/bloom tweaks, `slowframe` min
  frame time, physics rate, jump speed boost, enhanced mantling, rope lengths,
  corpse physics, AI body tracing, and console edit keybind.

### Pre-configured External Mods (Installed Separately)

These mods are **not** bundled with MCM — download and install any you want
to use from their own repositories:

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

- `mods/thief-mcm.kpf`
- `local/menu/mcm.rml`
- `local/menu/main_extras.rml`
- `local/menu/rcss/mcm.rcss`
- `local/menu/lua/mcm.lua`
- `local/menu/lua/mcm_registry.lua`
- `local/menu/lua/modscript.lua`

## Installation

1. Open your *Thief: The Dark Project Remastered* install folder (`$GAME_DIR`)
   (In Steam: right-click the game → **Manage** → **Browse local files**).
2. Copy `thief-mcm.kpf` into `$GAME_DIR/mods/`.
3. Extract or copy the `local/` folder from `thief-mcm-local.zip` into
   `$GAME_DIR/` so the files sit under `$GAME_DIR/local/menu/`.
4. **Add the `-local` launch option in Steam** (required so the game loads the
   menu files in `local/`):
   - In Steam, right-click **Thief: The Dark Project Remastered** → **Properties**
     → **General** → **Launch Options** and add `-local`.
   - *(If launching outside Steam, pass `-local` to `Thief1Remastered.exe`.)*
5. Launch the game, open **Extras** → **Mods**, enable **Mod Configuration
   Menu (MCM)**, and click **Apply** *(required for the bundled Toggle HUD
   hotkey; optional if you only use the config menu)*.

Changes are saved automatically when exiting the Mod Config screen (or via
**Save Now** / `F5`). Dark Engine config overrides persist in `kexengine.cfg`
and are re-applied automatically on Main Menu startup by
`local/menu/lua/modscript.lua`, while keybinds save to `user.bnd`:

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

### Example `local/` folder layout

Place `local/` in the root of your game install folder (alongside the base
`menu/` folder; multiple `-local` mods share `local/menu/`):

```text
Thief The Dark Project Remastered/
└── local/
    └── menu/
        ├── lua/
        │   ├── mcm.lua
        │   ├── mcm_registry.lua
        │   └── modscript.lua
        ├── rcss/
        │   └── mcm.rcss
        ├── main_extras.rml
        └── mcm.rml
```

![Example local folder layout](docs/local-folder-layout.jpg)

## Extending MCM for Other Mods

- Edit `local/menu/lua/mcm_registry.lua` directly, or
- Ship a `luamod/mcm_addons.lua` script inside another `.kpf` mod that calls
  `mcm_registry.register({...})`.

## Changelog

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
