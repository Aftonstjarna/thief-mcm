Mod Configuration Menu (MCM) (thief-mcm.kpf)
===========================================
Author: Aftonstjarna

Adds an in-game Mod Configuration Menu to Thief: The Dark Project Remastered,
accessible from the Main Menu -> Extras screen. Lets you toggle booleans,
adjust numeric/option settings in cam_user.cfg, and rebind mod hotkeys in
user.bnd without leaving the game.

Built-in Mod Pages
------------------
- Engine Tweaks (pinned at top): UI scale factor/multiples, integer UI
  scaling, status HUD height/margin, item icon height & auto-hide timer,
  subtitle font/sizing, texture/lightmap filtering & mipmaps, classic model
  detail, fog/weather/sky/bloom tweaks, slowframe min frame time, physics rate,
  jump speed boost, enhanced mantling, rope lengths, corpse physics, AI body
  tracing, and console edit keybind.
- Commitment Issues: guarded quicksave/quickload binds, enable toggles, HP %
  thresholds, enemy alert thresholds, and notice display.
- Detection Notification: detector name toggle and display duration.
- Mid-Mission Stats: keyboard/mouse and gamepad keybinds.
- Safe Autosave: start/HUD notification toggles, interval, save slot, and
  shared HP/alert safety thresholds.

Included Files
--------------
- mods/thief-mcm.kpf
- local/menu/mcm.rml
- local/menu/main_extras.rml
- local/menu/rcss/mcm.rcss
- local/menu/lua/mcm.lua
- local/menu/lua/mcm_registry.lua

Installation
------------
1. Open your Thief: The Dark Project Remastered install folder ($GAME_DIR)
   (In Steam: right-click the game -> Manage -> Browse local files).
2. Copy thief-mcm.kpf into $GAME_DIR/mods/.
3. Extract or copy the local/ folder from thief-mcm-local.zip into $GAME_DIR/
   so the files sit under $GAME_DIR/local/menu/.
4. (Optional) Launch the game, open Extras -> Mods, enable "Mod Configuration
   Menu (MCM)", and click Apply.

Changes are saved automatically when exiting the Mod Config screen (or via
Save Now / F5) to:

  Windows:
    %USERPROFILE%\Saved Games\Nightdive Studios\Thief Remastered\cam_user.cfg
    %USERPROFILE%\Saved Games\Nightdive Studios\Thief Remastered\user.bnd

  Linux / SteamOS (Proton):
    ~/.local/share/Steam/steamapps/compatdata/4200960/pfx/drive_c/users/steamuser/Saved Games/Nightdive Studios/Thief Remastered/cam_user.cfg
    ~/.local/share/Steam/steamapps/compatdata/4200960/pfx/drive_c/users/steamuser/Saved Games/Nightdive Studios/Thief Remastered/user.bnd

Extending MCM for Other Mods
----------------------------
- Edit local/menu/lua/mcm_registry.lua directly, or
- Ship a luamod/mcm_addons.lua script inside another .kpf mod that calls
  mcm_registry.register({...}).

Changelog
---------
v1.0.1
  - Fixed Back navigation and key handling in the Mod Configuration Menu
    failing with an unsupported RmlUi element check, restoring two-level
    Back (settings panel to mod list, then save and exit) for keyboard and
    controller.
  - Fixed settings panel focus detection so pressing Back inside a mod tab
    reliably returns focus to the active mod in the sidebar.

v1.0.0
  - Initial release: in-game Mod Configuration Menu accessible from
    Main Menu -> Extras for editing cam_user.cfg booleans, numbers, floats,
    and string options alongside user.bnd keybinds.
  - Includes a pinned Engine Tweaks page (UI scaling, HUD visibility/sizing,
    subtitle font/options, texture/lightmap filtering, atmosphere/bloom,
    slowframe, physics, jump boost, and AI tracing) plus alphabetically sorted
    pages for Commitment Issues, Detection Notification, Mid-Mission Stats,
    and Safe Autosave.
  - Supports keyboard and controller two-level Back navigation (settings panel
    to mod list, then save and exit) and external mod registration via
    luamod/mcm_addons.lua.

AI Notice
---------
This mod and its documentation were created with AI assistance; the maintainer
reviews and playtests all output.
