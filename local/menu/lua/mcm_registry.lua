-- Mod Configuration Menu (MCM) Registry
-- Declarative list of mods and their cam_user.cfg / user.bnd settings.
-- External mods can register pages dynamically via:
--   1. Self-contained mods/<mod>.kpf: mcm.rml (+ optional mcm.lua) calling mcm_registry.register({...})
--   2. Per-mod -local script: local/luamod/mcm_<mod>.lua calling mcm_registry.register({...})
--   3. Legacy shared script: luamod/mcm_addons.lua calling mcm_registry.register({...})

mcm_registry = {
    mods = {},
    _loading_mod = nil
}

function mcm_registry.sanitize_id(id)
    local clean = string.gsub(tostring(id or ""), "[^A-Za-z0-9_%-]", "_")
    return clean
end

function mcm_registry.register(mod_def)
    if type(mod_def) ~= "table"
        or type(mod_def.id) ~= "string" or mod_def.id == ""
        or type(mod_def.title) ~= "string" or mod_def.title == "" then
        return
    end
    mod_def.id = mcm_registry.sanitize_id(mod_def.id)
    if mod_def.id == "" then
        return
    end
    if mcm_registry._loading_mod ~= nil and mod_def.mod_kpf == nil and mod_def.always_visible ~= true then
        mod_def.mod_kpf = mcm_registry._loading_mod
    end
    for i, existing in ipairs(mcm_registry.mods) do
        if existing.id == mod_def.id then
            mcm_registry.mods[i] = mod_def
            return
        end
    end
    table.insert(mcm_registry.mods, mod_def)
end

mcm_registry.register({
    id = "commitment_issues",
    mod_kpf = "commitment_issues",
    title = "Commitment Issues",
    subtitle = "Quicksave & quickload restrictions based on HP and enemy alert state",
    items = {
        { type = "header", label = "Keybinds (user.bnd)" },
        {
            type = "bind",
            filter = "kbm",
            label = "Guarded Quicksave",
            command = "eval qs_hook %squick_save",
            desc = "Quicksave keybind routed through Commitment Issues restrictions (default Alt+S)."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Guarded Quickload",
            command = "eval qs_hook %squick_load",
            desc = "Quickload keybind routed through Commitment Issues restrictions (default Alt+L)."
        },

        { type = "header", label = "Restrictions (cam_user.cfg)" },
        {
            type = "bool",
            var = "qs_block_enabled",
            label = "Block Quicksave",
            default = 1,
            desc = "Enable or disable quicksave restrictions when low HP or in danger."
        },
        {
            type = "bool",
            var = "ql_block_enabled",
            label = "Block Quickload",
            default = 1,
            desc = "Enable or disable quickload restrictions while alive."
        },
        {
            type = "bool",
            var = "qs_show_alert_level",
            label = "Show Alert Level in Notice",
            default = 0,
            desc = "Append the searching guard alert level (N) to [CAUTION] notices."
        },

        { type = "header", label = "Thresholds (cam_user.cfg)" },
        {
            type = "int",
            var = "qs_min_hp_pct",
            label = "Quicksave Min HP %",
            default = 50,
            min = 0,
            max = 100,
            step = 5,
            suffix = "%",
            zero_label = "Disabled (0%)",
            desc = "Block quicksave below this % of difficulty max HP. Shared with Safe Autosave."
        },
        {
            type = "int",
            var = "ql_min_hp_pct",
            label = "Quickload Min HP %",
            default = 50,
            min = 0,
            max = 100,
            step = 5,
            suffix = "%",
            zero_label = "Disabled (0%)",
            desc = "Block quickload (while alive) below this % of difficulty max HP."
        },
        {
            type = "enum",
            var = "qs_block_alert_level",
            label = "Quicksave Alert Threshold",
            default = 2,
            options = {
                { 0, "Off" },
                { 1, "1: Suspicious" },
                { 2, "2: Searching" },
                { 3, "3: Combat Only" }
            },
            desc = "Minimum enemy threat level that blocks quicksaving. Shared with Safe Autosave."
        },
        {
            type = "enum",
            var = "ql_block_alert_level",
            label = "Quickload Alert Threshold",
            default = 2,
            options = {
                { 0, "Off" },
                { 1, "1: Suspicious" },
                { 2, "2: Searching" },
                { 3, "3: Combat Only" }
            },
            desc = "Minimum enemy threat level that blocks quickloading while alive."
        }
    }
})

mcm_registry.register({
    id = "safe_autosave",
    mod_kpf = "safe_autosave",
    title = "Safe Autosave",
    subtitle = "Periodic autosave when alive, healthy, and out of danger",
    items = {
        { type = "header", label = "Behavior (cam_user.cfg)" },
        {
            type = "bool",
            var = "autosave_on_start",
            label = "Autosave on Mission Start",
            default = 1,
            desc = "Perform an initial autosave shortly after starting a mission."
        },
        {
            type = "bool",
            var = "autosave_notify",
            label = "Autosave HUD Notification",
            default = 1,
            desc = "Show an 'Autosaved (<slot>)' HUD message when an autosave completes."
        },

        { type = "header", label = "Schedule & Slot (cam_user.cfg)" },
        {
            type = "enum",
            var = "autosave_interval",
            label = "Autosave Interval",
            default = 300,
            options = {
                { 0, "Disabled" },
                { 30, "30 sec" },
                { 60, "1 min" },
                { 120, "2 min" },
                { 180, "3 min" },
                { 300, "5 min" },
                { 600, "10 min" },
                { 900, "15 min" }
            },
            desc = "Seconds between periodic safe autosaves."
        },
        {
            type = "int",
            var = "autosave_slot",
            label = "Autosave Slot",
            default = 15,
            min = 0,
            max = 15,
            step = 1,
            prefix = "File ",
            zero_label = "Quicksave (0)",
            desc = "Save menu slot to write to (1-15 = File 1-15, 0 = quick.sav)."
        },

        { type = "header", label = "Shared Safety Thresholds (cam_user.cfg)" },
        {
            type = "int",
            var = "qs_min_hp_pct",
            label = "Min HP % (Shared)",
            default = 50,
            min = 0,
            max = 100,
            step = 5,
            suffix = "%",
            zero_label = "Disabled (0%)",
            desc = "Delays autosaving below this % of difficulty max HP. Shared with Commitment Issues."
        },
        {
            type = "enum",
            var = "qs_block_alert_level",
            label = "Alert Threshold (Shared)",
            default = 2,
            options = {
                { 0, "Off" },
                { 1, "1: Suspicious" },
                { 2, "2: Searching" },
                { 3, "3: Combat Only" }
            },
            desc = "Minimum enemy threat level that delays autosaving. Shared with Commitment Issues."
        }
    }
})

mcm_registry.register({
    id = "detect_notify",
    mod_kpf = "detect_notify",
    title = "Detection Notification",
    subtitle = "On-screen alert when Ghost / undetected status is lost",
    items = {
        { type = "header", label = "Alerts (cam_user.cfg)" },
        {
            type = "bool",
            var = "detect_notify_show_source",
            label = "Show Detector Name",
            default = 0,
            desc = "Show '[DETECTED] by <AI>' instead of just '[DETECTED]'."
        },

        { type = "header", label = "Display (cam_user.cfg)" },
        {
            type = "int",
            var = "detect_notify_duration",
            label = "Notification Duration",
            default = 4000,
            min = 500,
            max = 10000,
            step = 500,
            suffix = " ms",
            desc = "How long the detection notification stays on screen (milliseconds)."
        }
    }
})

mcm_registry.register({
    id = "mid_mission_stats",
    mod_kpf = "mid_mission_stats",
    title = "Mid-Mission Stats",
    subtitle = "View live Mission & Campaign stats mid-level",
    items = {
        { type = "header", label = "Keybinds (user.bnd)" },
        {
            type = "bind",
            filter = "kbm",
            label = "Open Mission Stats (KBM)",
            command = "set mid_stats_open 1",
            desc = "Keyboard/mouse hotkey to open live Mission & Campaign Stats (default I)."
        },
        {
            type = "bind",
            filter = "gamepad",
            label = "Open Mission Stats (Gamepad)",
            command = "set mid_stats_open 1",
            desc = "Optional gamepad binding to open live Mission & Campaign Stats."
        }
    }
})

mcm_registry.register({
    id = "engine_tweaks",
    title = "Engine Tweaks",
    subtitle = "UI scaling, HUD, subtitles, graphics, frame pacing, movement, keybinds, and AI tracing",
    pinned = true,
    pin_order = 1,
    always_visible = true,
    searchable = true,
    items = {
        { type = "header", label = "Startup & Campaigns" },
        {
            type = "default_fm",
            var = "mcm_default_fm",
            label = "Default Startup FM",
            default_idx = 1,
            options = {
                { nil, "Last Played (Default)" }
            },
            desc = "Campaign or Fan Mission to load automatically on game startup (applies on next launch; Last Played keeps your previous session)."
        },
        {
            type = "bool",
            var = "mcm_show_cfg_details",
            label = "Advanced: Show Config & Bind Details",
            default = 0,
            non_cfg = true,
            desc = "Show config/bind filenames in section headers and the active config line in the footer."
        },

        { type = "header", label = "UI Scaling (cam_user.cfg)" },
        {
            type = "bool",
            var = "ui_scale_integral",
            label = "Integer UI Scaling",
            default = 0,
            desc = "Snap HUD scale to integer multiples (disable to allow fractional UI Scale Factor)."
        },
        {
            type = "choice",
            var = "ui_scale_factor",
            label = "UI Scale Factor",
            default_idx = 1,
            options = {
                { nil, "Default (Auto)" },
                { "1.0", "1.0x", aliases = { "1", "1.00" } },
                { "1.25", "1.25x" },
                { "1.5", "1.5x", aliases = { "1.50" } },
                { "1.75", "1.75x" },
                { "2.0", "2.0x", aliases = { "2", "2.00" } },
                { "2.5", "2.5x", aliases = { "2.50" } },
                { "3.0", "3.0x", aliases = { "3", "3.00" } },
                { "4.0", "4.0x", aliases = { "4", "4.00" } }
            },
            desc = "Scale factor for the HUD/UI (e.g. 2.0 shrinks oversized HUD at 1440p; disable Integer UI Scaling for fractions)."
        },
        {
            type = "choice",
            var = "ui_scale_multiples_of",
            label = "UI Scale Multiples",
            default_idx = 1,
            options = {
                { nil, "Default (Off)" },
                { "2", "2x" },
                { "3", "3x" },
                { "4", "4x" }
            },
            desc = "Snap UI scaling to multiples of this integer factor."
        },

        { type = "header", label = "HUD & Inventory (cam_user.cfg)" },
        {
            type = "choice",
            var = "inv_status_height",
            label = "Status HUD Height",
            default_idx = 1,
            options = {
                { nil, "Default (0.06)" },
                { "0", "Hidden (0)", aliases = { "0.0", "0.00" } },
                { "0.03", "0.03" },
                { "0.04", "0.04" },
                { "0.05", "0.05" },
                { "0.06", "0.06" },
                { "0.08", "0.08" },
                { "0.10", "0.10", aliases = { "0.1" } },
                { "0.12", "0.12" }
            },
            desc = "Height of HP shield and light gem HUD; set to Hidden (0) to disable the always-on HUD."
        },
        {
            type = "choice",
            var = "inv_status_margin",
            label = "Status HUD Margin",
            default_idx = 3,
            options = {
                { "0", "0.0", aliases = { "0.0" } },
                { "-0.004", "-0.004" },
                { "-0.008", "-0.008 (Default)" },
                { "-0.015", "-0.015" },
                { "-0.025", "-0.025" }
            },
            desc = "Vertical and edge margin around the status HUD elements."
        },
        {
            type = "choice",
            var = "inv_obj_height",
            label = "Item Icon Height",
            default_idx = 1,
            options = {
                { nil, "Default" },
                { "0", "Hidden (0)", aliases = { "0.0" } },
                { "0.08", "0.08" },
                { "0.10", "0.10", aliases = { "0.1" } },
                { "0.12", "0.12" },
                { "0.15", "0.15" },
                { "0.18", "0.18" }
            },
            desc = "Height of the equipped inventory and weapon icon overlay."
        },
        {
            type = "enum",
            var = "inv_item_timeout",
            label = "Item Auto-Hide Timer",
            default = 15000,
            options = {
                { 0, "Never" },
                { 3000, "3 sec" },
                { 5000, "5 sec" },
                { 10000, "10 sec" },
                { 15000, "15 sec" },
                { 30000, "30 sec" },
                { 45000, "45 sec" },
                { 60000, "60 sec" }
            },
            desc = "How long the equipped item HUD stays visible before fading out (milliseconds)."
        },
        {
            type = "bool",
            var = "mcm_hud_hide_reticule",
            label = "Hide Crosshair with HUD",
            default = 1,
            desc = "Also hide the center crosshair when using the Toggle HUD hotkey (requires Mod Config Menu enabled in Extras -> Mods)."
        },

        { type = "header", label = "Subtitles (cam_user.cfg)" },
        {
            type = "choice",
            var = "subtitles_font_name",
            label = "Subtitle Font",
            default_idx = 1,
            options = {
                { nil, "Default (Vector)" },
                { "smalfont", "Small (smalfont)" },
                { "textfont", "Book (textfont)" },
                { "fontaa12", "Font 12 (fontaa12)" },
                { "fontaa16", "Font 16 (fontaa16)" },
                { "fontaa20", "Font 20 (fontaa20)" }
            },
            desc = "Font resource for subtitles (smalfont makes subtitles much smaller than default)."
        },
        {
            type = "bool",
            var = "subtitles_show_volume",
            label = "Show Subtitle Volume",
            default = 1,
            desc = "Show loudness indicator next to spoken subtitles."
        },
        {
            type = "bool",
            var = "subtitles_bg_textwidth",
            label = "Fit Subtitle Box to Text",
            default = 0,
            desc = "Size subtitle background box to text width instead of full screen width."
        },
        {
            type = "int",
            var = "subtitles_max_dist_bark",
            label = "Max Bark Distance",
            default = 50,
            min = 10,
            max = 150,
            step = 10,
            desc = "Maximum distance at which AI bark subtitles are displayed."
        },
        {
            type = "int",
            var = "subtitles_extra_time",
            label = "Extra Subtitle Time",
            default = 0,
            min = 0,
            max = 5000,
            step = 250,
            suffix = " ms",
            zero_label = "None (0 ms)",
            desc = "Extra milliseconds subtitles remain visible after audio ends."
        },
        {
            type = "int",
            var = "subtitles_max_count",
            label = "Max Subtitle Lines",
            default = 4,
            min = 1,
            max = 12,
            step = 1,
            desc = "Maximum simultaneous subtitles shown on screen."
        },

        { type = "header", label = "Textures & Models (cam_user.cfg)" },
        {
            type = "enum",
            var = "tex_filter_mode",
            label = "Texture Filtering",
            default = 16,
            options = {
                { 0, "0: Nearest (Crisp)" },
                { 1, "1: Bilinear" },
                { 2, "2: Trilinear" },
                { 4, "4: 4x Aniso" },
                { 8, "8: 8x Aniso" },
                { 16, "16: 16x Aniso" }
            },
            desc = "Texture filtering mode (0 = crisp unfiltered pixels, disables anisotropic filtering)."
        },
        {
            type = "enum",
            var = "lm_filter_mode",
            label = "Lightmap Filtering",
            default = 1,
            options = {
                { 0, "0: Nearest" },
                { 1, "1: Linear" }
            },
            desc = "Lightmap filtering mode (0 = crisp blocky lighting, 1 = smooth)."
        },
        {
            type = "bool",
            var = "mipmap_mode",
            label = "Texture Mipmaps",
            default = 1,
            desc = "Use mipmaps for distant world and object textures."
        },
        {
            type = "bool",
            var = "lm_mipmap_mode",
            label = "Lightmap Mipmaps",
            default = 0,
            desc = "Use mipmaps for surface lightmaps."
        },
        {
            type = "bool",
            var = "character_detail",
            label = "High-Detail Classic Models",
            default = 0,
            desc = "Use higher-detail original character models when Remastered Graphics is disabled."
        },

        { type = "header", label = "Atmosphere & Bloom (cam_user.cfg)" },
        {
            type = "bool",
            var = "fogging",
            label = "Distance Fog",
            default = 1,
            desc = "Render distance fog in outdoor and large areas."
        },
        {
            type = "bool",
            var = "render_weather",
            label = "Weather Effects",
            default = 1,
            desc = "Render rain and snow weather particles."
        },
        {
            type = "bool",
            var = "enhanced_sky",
            label = "Enhanced Sky",
            default = 1,
            desc = "Render the enhanced layered sky."
        },
        {
            type = "choice",
            var = "bloomscale",
            label = "Bloom Scale",
            default_idx = 4,
            options = {
                { "0.0", "0.0", aliases = { "0" } },
                { "1.0", "1.0", aliases = { "1" } },
                { "2.5", "2.5" },
                { "5.0", "5.0 (Default)", aliases = { "5" } },
                { "7.5", "7.5" },
                { "10.0", "10.0", aliases = { "10" } }
            },
            desc = "Intensity multiplier for post-processing bloom."
        },
        {
            type = "choice",
            var = "bloom_threshold",
            label = "Bloom Threshold",
            default_idx = 3,
            options = {
                { "0.3", "0.3" },
                { "0.5", "0.5" },
                { "0.7", "0.7 (Default)" },
                { "0.9", "0.9" },
                { "1.0", "1.0", aliases = { "1" } }
            },
            desc = "Brightness cutoff above which pixels contribute to bloom."
        },
        {
            type = "choice",
            var = "bloom_saturation",
            label = "Bloom Saturation",
            default_idx = 4,
            options = {
                { "0.0", "0.0", aliases = { "0" } },
                { "0.3", "0.3" },
                { "0.5", "0.5" },
                { "0.7", "0.7 (Default)" },
                { "1.0", "1.0", aliases = { "1" } }
            },
            desc = "Color saturation of the bloom glow effect."
        },

        { type = "header", label = "Frame Pacing & Physics (cam_user.cfg)" },
        {
            type = "choice",
            var = "slowframe",
            label = "Min Frame Time",
            default_idx = 1,
            options = {
                { nil, "Default (Unset)" },
                { "1", "1 ms (1000 FPS)" },
                { "2", "2 ms (500 FPS)" },
                { "4", "4 ms (250 FPS)" },
                { "8", "8 ms (125 FPS)" }
            },
            desc = "Minimum frame time in ms (1 ms fixes >480 Hz monitors capped at 480 FPS)."
        },
        {
            type = "bool",
            var = "phys_interpolate",
            label = "Physics Interpolation",
            default = 1,
            desc = "Interpolate physics motion between fixed simulation ticks."
        },
        {
            type = "enum",
            var = "phys_freq",
            label = "Physics Tick Rate",
            default = 60,
            options = {
                { 30, "30 Hz" },
                { 60, "60 Hz" },
                { 120, "120 Hz" }
            },
            desc = "Fixed physics simulation rate in Hz."
        },

        { type = "header", label = "Movement & Physics (cam_user.cfg)" },
        {
            type = "choice",
            var = "jump_speed_boost",
            label = "Jump Speed Boost",
            default_idx = 1,
            options = {
                { nil, "Default (1.4)" },
                { "1.05", "Thief 2 (1.05)" },
                { "1.0", "None (1.0)", aliases = { "1" } },
                { "1.2", "1.2" },
                { "1.4", "Thief 1 (1.4)" }
            },
            desc = "Forward speed boost on jump (set Thief 2 / 1.05 to disable bunnyhopping)."
        },
        {
            type = "bool",
            var = "new_mantle",
            label = "Enhanced Mantling",
            default = 1,
            desc = "Use NewDark enhanced mantling."
        },
        {
            type = "bool",
            var = "force_correct_rope_lengths",
            label = "Correct Rope Lengths",
            default = 1,
            desc = "Match physical rope and vine length to their defined length."
        },
        {
            type = "bool",
            var = "ai_death_keep_phys",
            label = "Keep Corpse Physics",
            default = 0,
            desc = "Retain physics on corpses (0 = Thief 2 style, 1 = classic Thief 1)."
        },

        { type = "header", label = "AI Tracing (cam_user.cfg)" },
        {
            type = "bool",
            var = "enhanced_aidetect_trace",
            label = "Enhanced AI Body Trace",
            default = 1,
            desc = "Prevent AIs from seeing bodies through closed doors."
        },

        { type = "header", label = "Movement Keybinds (user.bnd)" },
        {
            type = "bind",
            filter = "kbm",
            label = "Walk Forward",
            command = "+walk",
            desc = "Move forward at normal walking speed (bind W here with Run Hold on Shift for Thief 2-style controls)."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Walk Backwards",
            command = "+back",
            desc = "Move backwards at walking speed instead of run speed."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Walk Sidestep Left",
            command = "+moveleft",
            desc = "Sidestep left at walking speed instead of run speed."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Walk Sidestep Right",
            command = "+moveright",
            desc = "Sidestep right at walking speed instead of run speed."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Run (Hold)",
            command = "+runon",
            desc = "Hold to run while walking by default (pair with Walk Forward on W for Thief 2-style Shift-to-run)."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Run (Toggle)",
            command = "runon",
            desc = "Toggle run mode on or off without holding the key."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Creep (Hold)",
            command = "+creepon",
            desc = "Hold to creep quietly (same command as the native Walk modifier bind)."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Creep (Toggle)",
            command = "creepon",
            desc = "Toggle creep mode on or off without holding the key."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Creep Forward",
            command = "+walkslow",
            desc = "Move forward directly at creep speed without holding a modifier."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Creep Backwards",
            command = "+backslow",
            desc = "Move backwards directly at creep speed without holding a modifier."
        },

        { type = "header", label = "Utility Keybinds (user.bnd)" },
        {
            type = "bind",
            filter = "kbm",
            label = "Toggle HUD (KBM)",
            command = "set mcm_hud_toggle 1",
            desc = "Show or hide the in-game HUD mid-mission (requires Mod Config Menu enabled in Extras -> Mods)."
        },
        {
            type = "bind",
            filter = "gamepad",
            label = "Toggle HUD (Gamepad)",
            command = "set mcm_hud_toggle 1",
            desc = "Optional gamepad binding to show or hide the in-game HUD (requires Mod Config Menu enabled in Extras -> Mods)."
        },
        {
            type = "bind",
            filter = "kbm",
            label = "Edit Console Command",
            command = "edit_command",
            desc = "Opens the Dark Engine command prompt (default :)."
        }
    }
})

-- Allow external .kpf mods to append/override pages via luamod/mcm_addons.lua
if package and package.loaded then
    package.loaded["mcm_addons"] = nil
end
pcall(require, "mcm_addons")
