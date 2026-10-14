-- prefs.lua : translated from hyprland.conf + userprefs.conf

local CURSOR_THEME = "Sweet-cursors"
local CURSOR_SIZE = 24
local ICON_THEME = "BeautySolar"

------------------------- ENV -------------------------
-- qt5ct only themes Qt5 apps. Dolphin/KDE apps are Qt6: switch to "qt6ct" if they look unthemed.
hl.env("QT_QPA_PLATFORMTHEME", "qt5ct")
hl.env("XCURSOR_THEME", CURSOR_THEME)
hl.env("XCURSOR_SIZE", tostring(CURSOR_SIZE))

-------------------- EXEC (every reload) --------------------
-- old `exec =` ran on each reload; top-level code re-runs on reload, same semantics
hl.exec_cmd("gsettings set org.gnome.desktop.interface icon-theme " .. ICON_THEME)
hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme " .. CURSOR_THEME)
hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-size " .. CURSOR_SIZE)

------------------------- LOOK -------------------------
local active = { colors = { "rgba(90ceaaff)", "rgba(ecd3a0ff)" }, angle = 45 }
local inactive = { colors = { "rgba(86aaeccc)", "rgba(93cee9cc)" }, angle = 45 }

hl.config({
	input = {
		sensitivity = 1.0, -- was 10: valid range is -1.0..1.0, so 10 was silently clamped
		touchpad = { natural_scroll = false },
	},

	general = {
		gaps_in = 2,
		gaps_out = 5,
		border_size = 2,
		col = { active_border = active, inactive_border = inactive },
		resize_on_border = true,
	},

	group = {
		col = {
			border_active = active,
			border_inactive = inactive,
			border_locked_active = active,
			border_locked_inactive = inactive,
		},
	},

	decoration = {
		rounding = 5,
		shadow = { enabled = false },
		blur = {
			enabled = true,
			size = 2,
			passes = 3,
			new_optimizations = true,
			ignore_opacity = true,
			xray = false,
		},
	},
})

-- unlock KWallet with the login password (what Plasma did automatically)
hl.on("hyprland.start", function()
	hl.exec_cmd("/usr/lib/pam_kwallet_init")
end)

-- Dropped on purpose:
--   gestures {} / misc {} / ecosystem {} : everything inside was commented out
--   layerrule = unset,waybar             : Lua rules are named; nothing to "unset"
-- theme.switch.sh skips the whole theme block if this isn't readable
hl.env("HYPRLAND_CONFIG", os.getenv("HOME") .. "/.local/share/hypr/hyde.lua")

-- unset first: the Lua state survives reloads, otherwise each reload stacks a duplicate


-- master layout: new windows go to the stack, the master stays in place
hl.config({ master = { new_status = "slave" } })

-- let root GUI apps (gparted via pkexec, etc.) open on XWayland: local root only
hl.on("hyprland.start", function()
    hl.exec_cmd("xhost +si:localuser:root")
end)

-- apps (kitty...) sometimes ask to open maximized: ignore it, let the layout place them
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})
