local M = {}

local active = false
local list = {}
local idx = 1

-- X11 keycodes (evdev)
local KEY_ESC = 9
local KEY_TAB = 23
local KEY_RETURN = 36
local KEY_ALT_L = 64
local KEY_ALT_R = 108
local KEY_UP = 111
local KEY_LEFT = 113
local KEY_RIGHT = 114
local KEY_DOWN = 116

local HOME = os.getenv("HOME") or ""
local BRIDGE_CACHE = HOME .. "/.cache/nsbridge/icons"
local PANEL_CACHE = HOME .. "/.config/nspanel/icons_cache"
local CUSTOM_ICONS_FILE = HOME .. "/.config/nspanel/widgets/window_list/custom_icons.json"

local custom_icons_cache = nil

local function log(msg)
    io.stderr:write("[COLOR-TRACE:LUA] " .. tostring(msg) .. "\n")
    io.stderr:flush()
end

local function is_dark_color(argb)
    if type(argb) ~= "number" then
        return true
    end
    local r = (argb >> 16) & 0xFF
    local g = (argb >> 8) & 0xFF
    local b = argb & 0xFF
    local luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
    return luma < 128
end

local function contrast_fg(bg)
    if is_dark_color(bg) then
        return 0xFFF4F6FA
    else
        return 0xFF181A20
    end
end

local function shift_color(argb, delta)
    if type(argb) ~= "number" then
        return 0xFF303440
    end
    local a = (argb >> 24) & 0xFF
    local r = math.max(0, math.min(255, ((argb >> 16) & 0xFF) + delta))
    local g = math.max(0, math.min(255, ((argb >> 8) & 0xFF) + delta))
    local b = math.max(0, math.min(255, (argb & 0xFF) + delta))
    return (a << 24) | (r << 16) | (g << 8) | b
end

local function file_exists(path)
    if not path or path == "" then
        return false
    end
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

local function sanitize_key(key)
    return (key:gsub("[^%w%-%._]", "_"))
end

local function load_custom_icons()
    if custom_icons_cache ~= nil then
        return custom_icons_cache
    end
    custom_icons_cache = {}
    local f = io.open(CUSTOM_ICONS_FILE, "r")
    if not f then
        return custom_icons_cache
    end
    local raw = f:read("*a") or ""
    f:close()
    for k, v in raw:gmatch('"([^"]+)"%s*:%s*"([^"]+)"') do
        custom_icons_cache[k] = v
    end
    return custom_icons_cache
end

local function resolve_win_icon(win)
    local keys = {}
    if win.exe_path and win.exe_path ~= "" then
        table.insert(keys, win.exe_path)
    end
    if win.class and win.class ~= "" then
        table.insert(keys, "class:" .. win.class)
        table.insert(keys, win.class)
        table.insert(keys, win.class:lower())
    end

    local custom = load_custom_icons()
    for _, k in ipairs(keys) do
        if custom[k] and file_exists(custom[k]) then
            return custom[k]
        end
    end

    for _, k in ipairs(keys) do
        local s = sanitize_key(k)
        local p1 = BRIDGE_CACHE .. "/" .. s .. "/icon.png"
        if file_exists(p1) then
            return p1
        end
        local p2 = PANEL_CACHE .. "/" .. s .. ".png"
        if file_exists(p2) then
            return p2
        end
    end

    return nil
end

local function collect_windows()
    local wins = wm:windows() or {}
    local visible = {}
    local hidden = {}

    for _, w in ipairs(wins) do
        if w.hidden then
            table.insert(hidden, w)
        else
            table.insert(visible, w)
        end
    end

    local result = {}
    for _, w in ipairs(visible) do
        table.insert(result, w)
    end
    for _, w in ipairs(hidden) do
        table.insert(result, w)
    end
    return result
end

local function close_switcher(apply_focus, override_target)
    local target = override_target or (apply_focus and list[idx] or nil)
    active = false
    list = {}
    idx = 1

    wm:close_dialog("alt_tab")
    wm:ungrab_keyboard()

    if target and target.id then
        wm:focus(target.id)
    end
end

local function render_switcher()
    local count = #list
    if count == 0 then
        close_switcher(false)
        return
    end

    local th = wm:theme()
    local wa = wm:workarea()

    local panel_bg = th.panel_bg or 0xFF202020
    local dark_panel = is_dark_color(panel_bg)
    local normal_row_bg = shift_color(panel_bg, dark_panel and 18 or -16)
    local hover_row_bg = shift_color(panel_bg, dark_panel and 34 or -30)
    local accent_bg = th.accent or 0xFF2A6AD0

    log(string.format(
        "theme: use_kde=%s panel_bg=0x%08x dark=%s normal_row=0x%08x accent=0x%08x fg_norm=0x%08x fg_acc=0x%08x",
        tostring(th.use_kde),
        panel_bg & 0xFFFFFFFF,
        tostring(dark_panel),
        normal_row_bg & 0xFFFFFFFF,
        accent_bg & 0xFFFFFFFF,
        contrast_fg(normal_row_bg) & 0xFFFFFFFF,
        contrast_fg(accent_bg) & 0xFFFFFFFF
    ))

    local row_h = 38
    local icon_sz = 24
    local pad = 8
    local gap = 4
    local w = math.min(540, math.max(320, wa.w - 80))
    local h = pad * 2 + count * row_h + (count - 1) * gap

    local max_h = wa.h - 80
    local visible_rows = count
    if h > max_h then
        visible_rows = math.max(3, math.floor((max_h - pad * 2 + gap) / (row_h + gap)))
        h = pad * 2 + visible_rows * row_h + (visible_rows - 1) * gap
    end

    local start_i = 1
    if idx > visible_rows then
        start_i = idx - visible_rows + 1
    end
    local end_i = math.min(count, start_i + visible_rows - 1)

    local x = math.max(1, wa.x + math.floor((wa.w - w) / 2))
    local y = math.max(1, wa.y + math.floor((wa.h - h) / 2))

    local row_w = w - pad * 2
    local children = {}
    local row_pos = 0

    for i = start_i, end_i do
        local win = list[i]
        local selected = (i == idx)
        local ry = pad + row_pos * (row_h + gap)
        row_pos = row_pos + 1

        local row_bg = selected and accent_bg or normal_row_bg
        local row_fg = contrast_fg(row_bg)

        local prefix = win.hidden and "[свёрнуто] " or ""
        local title = (win.title ~= "" and win.title) or (win.class ~= "" and win.class) or "Окно"
        local app = (win.class ~= "" and ("  (" .. win.class .. ")")) or ""
        local label = prefix .. title .. app

        local icon_path = resolve_win_icon(win)
        local row_kids = {}

        if icon_path then
            table.insert(row_kids, field {
                x = 8,
                y = math.floor((row_h - icon_sz) / 2),
                w = icon_sz,
                h = icon_sz,
                bg = 0x00000000,
                image = icon_path,
                image_size = icon_sz,
            })
        else
            local letter = "?"
            if win.class and win.class ~= "" then
                letter = win.class:sub(1, 1):upper()
            elseif win.title and win.title ~= "" then
                letter = win.title:sub(1, 1):upper()
            end
            table.insert(row_kids, field {
                x = 8,
                y = math.floor((row_h - icon_sz) / 2),
                w = icon_sz,
                h = icon_sz,
                radius = 4,
                bg = panel_bg,
                text = letter,
                text_anchor = "center",
                text_size = 12,
                text_padding = 2,
                text_color = contrast_fg(panel_bg),
            })
        end

        local text_x = 8 + icon_sz + 8
        table.insert(row_kids, field {
            x = text_x,
            y = 0,
            w = row_w - text_x - 6,
            h = row_h,
            bg = 0x00000000,
            text = label,
            text_size = 12,
            text_padding = 4,
            text_color = row_fg,
        })

        local win_ref = win
        table.insert(children, field {
            x = pad,
            y = ry,
            w = row_w,
            h = row_h,
            radius = 4,
            bg = row_bg,
            bg_hover = hover_row_bg,
            on_click = function()
                close_switcher(true, win_ref)
            end,
            children = row_kids,
        })
    end

    wm:open_dialog("alt_tab", field {
        x = x,
        y = y,
        w = w,
        h = h,
        bg = panel_bg,
        border_color = th.border or 0xFF505050,
        border_width = 1,
        radius = 6,
        children = children,
    })
end

local function step(delta)
    if #list == 0 then
        return
    end
    idx = ((idx - 1 + delta) % #list) + 1
    render_switcher()
end

function M.on_hotkey(name)
    if name ~= "alt_tab" and name ~= "alt_shift_tab" then
        return false
    end

    local delta = (name == "alt_shift_tab") and -1 or 1

    if not active then
        custom_icons_cache = nil
        list = collect_windows()
        if #list == 0 then
            return true
        end
        active = true
        idx = 1
        wm:grab_keyboard()
    end

    step(delta)
    return true
end

function M.on_key_press(keycode, state)
    if not active then
        return false
    end

    local shift = (state & 1) ~= 0

    if keycode == KEY_TAB then
        step(shift and -1 or 1)
        return true
    elseif keycode == KEY_DOWN or keycode == KEY_RIGHT then
        step(1)
        return true
    elseif keycode == KEY_UP or keycode == KEY_LEFT then
        step(-1)
        return true
    elseif keycode == KEY_ESC then
        close_switcher(false)
        return true
    elseif keycode == KEY_RETURN then
        close_switcher(true)
        return true
    end

    return true
end

function M.on_key_release(keycode, _state)
    if not active then
        return false
    end

    if keycode == KEY_ALT_L or keycode == KEY_ALT_R then
        close_switcher(true)
        return true
    end

    return false
end

return M
