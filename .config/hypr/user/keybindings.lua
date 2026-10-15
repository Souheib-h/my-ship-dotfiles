-- keybindings.lua : ONLY my differences from HyDE defaults.
-- HyDE defaults: ~/.local/share/hypr/lua/key_binds.lua (HyDE-managed, never edit).
-- Load order (hyde.lua): key_binds (l.66) -> this file via hyprland.lua (l.76) => mine win.

local failed = {}
local function M(k) return "SUPER + " .. k end
local sh = hl.dsp.exec_cmd

local function bind(keys, action, desc, flags)
    local opts = { description = desc }
    for k, v in pairs(flags or {}) do opts[k] = v end
    pcall(hl.unbind, keys)
    local ok, err = pcall(hl.bind, keys, action, opts)
    if not ok then failed[#failed + 1] = keys .. " -> " .. tostring(err) end
end
local function drop(keys) pcall(hl.unbind, keys) end

-- use HyDE's own command builders when available, plain command otherwise
local function hyde_cmd(getter, fallback)
    local ok, cmd = pcall(getter)
    return (ok and type(cmd) == "string") and cmd or fallback
end

------------------------------------------------------------------
-- 1. HyDE defaults I remove
------------------------------------------------------------------
drop("ALT + P")       -- pseudo-tile: steals Alt+P from apps
drop("SHIFT + F11")   -- fullscreen moved to SUPER+F
-- -- Dwindle layout binds on bare Alt (steal Alt+h/j/k/l from nvim/tmux): moved to SUPER+ALT below
-- for _, k in ipairs({ "J", "K", "H", "L", "U", "Y", "I" }) do drop("ALT + " .. k) end

------------------------------------------------------------------
-- 2. Launchers
------------------------------------------------------------------
local d = "[Launcher|Apps] "
bind(M("E"),         sh("dolphin"),            d .. "file explorer")
bind(M("B"),         sh("vivaldi"),            d .. "browser")
bind(M("C"),         sh("code"),               d .. "editor")
bind(M("X"),         sh("kitty"),              d .. "terminal")
bind(M("F"),         sh("firefox"),            d .. "web browser")
bind(M("Z"),         sh("zen-browser"),            d .. "web browser")
bind(M("D"),         sh("deadbeef"),            d .. "music player")
bind(M("T"),         sh("timeshift-launcher"), d .. "Timeshift")
bind(M("N"),         sh("kitty -e nvim"),      d .. "nvim")
bind(M("A"),         sh("elisa"),              d .. "music player")
bind("ALT + SPACE",  sh("virt-manager"),       d .. "virt-manager")
bind(M("Space"),sh(hyde_cmd(function() return hyde.sh.menu.apps() end, "pkill -x rofi || hyde-shell rofilaunch.sh d")),"[Launcher|Rofi menus] application finder")

------------------------------------------------------------------
-- 3. Window / capture
------------------------------------------------------------------
-- bind(M("F"),     hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), "[Window Management] toggle fullscreen")

------------------------------------------------------------------
-- 4. Dwindle controls, moved from ALT to SUPER+ALT (SUPER+J togglesplit stays HyDE's)
------------------------------------------------------------------
-- d = "[Dwindle] "
-- bind(M("ALT + K"), hl.dsp.layout("swapsplit"),         d .. "swap split halves")
-- bind(M("ALT + H"), hl.dsp.layout("splitratio -0.1"),   d .. "decrease split ratio", { repeating = true })
-- bind(M("ALT + L"), hl.dsp.layout("splitratio +0.1"),   d .. "increase split ratio", { repeating = true })
-- bind(M("ALT + U"), hl.dsp.layout("movetoroot"),        d .. "move window to root")
-- bind(M("ALT + Y"), hl.dsp.layout("preselect l"),       d .. "preselect left/top")
-- bind(M("ALT + I"), hl.dsp.layout("preselect r"),       d .. "preselect right/bottom")

------------------------------------------------------------------

-- -- 5. master layout: HyDE binds it on bare Alt (steals Alt+arrows, Alt+F...), moved to SUPER+ALT
-- for _, key in ipairs({ "M", "F", "period", "comma", "K", "J", "A", "SHIFT + A", "LEFT", "RIGHT", "UP", "DOWN","C", "N", "SHIFT + N", "T", "EQUAL", "MINUS", "U", "I" }) do drop("ALT + " .. key) end
-- d = "[Master] "
-- bind(M("ALT + M"),         hl.dsp.layout("swapwithmaster auto"), d .. "swap with master")
-- bind(M("ALT + period"),    hl.dsp.layout("cyclenext"),           d .. "focus next")
-- bind(M("ALT + comma"),     hl.dsp.layout("cycleprev"),           d .. "focus previous")
-- bind(M("ALT + equal"),     hl.dsp.layout("mfact +0.05"),         d .. "grow master",  { repeating = true })
-- bind(M("ALT + minus"),     hl.dsp.layout("mfact -0.05"),         d .. "shrink master", { repeating = true })
-- bind(M("ALT + N"),         hl.dsp.layout("orientationnext"),     d .. "next orientation")
-- bind(M("ALT + A"),         hl.dsp.layout("addmaster"),           d .. "add to master")
-- bind(M("ALT + SHIFT + A"), hl.dsp.layout("removemaster"),        d .. "remove from master")

-- 6. layout selector (HyDE rofi menu: master / dwindle / scrolling / monocle)
bind(M("SHIFT + L"), sh("pkill -x rofi || hyde-shell layouts --select"), "[Layout] select layout")
if #failed > 0 then
    hl.notification.create({ text = "keybindings.lua: " .. #failed .. " failure(s)\n" .. table.concat(failed, "\n"),duration = 15000, icon = "error" })
end

-- Super+J: master layout has no togglesplit, toggle orientation left <-> top instead
bind(M("J"), hl.dsp.layout("orientationcycle left top"), "[Layout Management|Master] toggle orientation left/top")

-- Super+J: layout-aware split/orientation toggle, decided at keypress
local split_msg = {
    dwindle = "togglesplit",
    master  = "orientationcycle left top",
}

local function current_layout()
    for _, key in ipairs({ "general.layout", "general:layout" }) do
        local ok, v = pcall(hl.get_config, key)
        if ok and v ~= nil then
            if type(v) == "table" then v = v.value or v.str or v[1] end
            return tostring(v)
        end
    end
end

local function smart_split()
    local layout = current_layout()
    local msg = split_msg[layout]
    if msg then
        hl.dispatch(hl.dsp.layout(msg))
    else
        hl.notification.create({ text = "Super+J: no split action for layout " .. tostring(layout), duration = 2000, icon = "info" })
    end
end

bind(M("J"), smart_split, "[Layout Management] toggle split / orientation (any layout)")
