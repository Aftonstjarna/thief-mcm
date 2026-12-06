// Mod Configuration Menu (MCM) - In-Game HUD Toggle (mcm_hud_toggle.nut)
// Handles the `set mcm_hud_toggle 1` keybind trigger to toggle `inv_enabled`
// (and optionally `reticule_enabled`) live mid-mission.
// Uses both a SqRootScript simulation timer (which keeps running when the HUD
// is hidden via inv_enabled=0) and IDarkOverlayHandler (for instant hide).

if ("g_McmHudToggleOverlay" in getroottable() && g_McmHudToggleOverlay != null) {
	try {
		DarkOverlay.RemoveHandler(g_McmHudToggleOverlay);
	} catch (e) {
	}
	g_McmHudToggleOverlay = null;
}

g_McmHudPollTimer <- null;

function McmHudToggle_GetConfigInt(name, defaultVal) {
	if (Engine.ConfigIsDefined(name)) {
		local v = int_ref();
		if (Engine.ConfigGetInt(name, v)) {
			return v.tointeger();
		}
	}
	return defaultVal;
}

function McmHudToggle_Poll() {
	try {
		if (!Engine.ConfigIsDefined("mcm_hud_toggle")) {
			return;
		}
		Debug.Command("unset", "mcm_hud_toggle");

		local curEnabled = McmHudToggle_GetConfigInt("inv_enabled", 1);
		local nextVisible = (curEnabled != 0) ? 0 : 1;
		Debug.Command("set", "inv_enabled " + nextVisible);

		if (nextVisible == 0) {
			if (McmHudToggle_GetConfigInt("mcm_hud_hide_reticule", 1) != 0) {
				if (!Engine.ConfigIsDefined("_mcm_hud_prev_reticule")) {
					local prevRet = McmHudToggle_GetConfigInt("reticule_enabled", 1);
					Debug.Command("set", "_mcm_hud_prev_reticule " + prevRet);
				}
				Debug.Command("set", "reticule_enabled 0");
			}
		} else {
			if (Engine.ConfigIsDefined("_mcm_hud_prev_reticule")) {
				local restoreRet = McmHudToggle_GetConfigInt("_mcm_hud_prev_reticule", 1);
				Debug.Command("unset", "_mcm_hud_prev_reticule");
				Debug.Command("set", "reticule_enabled " + restoreRet);
			}
		}
	} catch (e) {
		print("[MCM] Error in McmHudToggle_Poll: " + e);
	}
}

class McmHudToggle extends SqRootScript {
	function ArmPollTimer() {
		if (self != Object.Named("Player")) {
			return;
		}
		if (g_McmHudPollTimer != null) {
			try {
				KillTimer(g_McmHudPollTimer);
			} catch (e) {
			}
			g_McmHudPollTimer = null;
		}
		g_McmHudPollTimer = SetOneShotTimer("McmHudPoll", 0.05);
	}

	function OnBeginScript() {
		ArmPollTimer();
	}

	function OnSim() {
		if (message().starting) {
			ArmPollTimer();
		}
	}

	function OnEndScript() {
		if (self == Object.Named("Player") && g_McmHudPollTimer != null) {
			try {
				KillTimer(g_McmHudPollTimer);
			} catch (e) {
			}
			g_McmHudPollTimer = null;
		}
	}

	function OnTimer() {
		if (message().name == "McmHudPoll") {
			g_McmHudPollTimer = null;
			McmHudToggle_Poll();
			ArmPollTimer();
		}
	}
}

class McmHudToggleOverlay extends IDarkOverlayHandler {
	function DrawHUD() {
		McmHudToggle_Poll();
	}
}

g_McmHudToggleOverlay <- McmHudToggleOverlay();
DarkOverlay.AddHandler(g_McmHudToggleOverlay);
print("[MCM] HUD Toggle handler registered.");
