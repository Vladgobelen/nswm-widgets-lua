local M = {}

local TITLE_H = 26
local BORDER_W = 1
local SETTINGS_PATH = (os.getenv("HOME") or "") .. "/.config/nswm/settings.json"
local move_state = nil
local cached_side = nil

local function get_buttons_side()
    if cached_side then
        return cached_side
    end
    local f = io.open(SETTINGS_PATH, "r")
    if not f then
        cached_side = "left"
        return cached_side
    end
    local content = f:read("*a") or ""
    f:close()
    local side = content:match('"buttons_side"%s*:%s*"([^"]+)"')
    cached_side = (side == "right") and "right" or "left"
    return cached_side
end

local function find_win(id)
    for _, w in ipairs(wm:windows()) do
        if w.id == id then
            return w
        end
    end
    return nil
end

function M.on_event(name, side)
    if name == "wm_settings_changed" then
        if side == "right" or side == "left" then
            cached_side = side
        else
            cached_side = nil
        end
    end
end

function M.on_window_open(win)
    if not win.fullscreen and not win.borderless then
        local p = win.padding
        wm:set_padding(win.id, p.left, p.top + TITLE_H, p.right, p.bottom)
    end
end

function M.on_pointer_motion(rx, ry)
    if not move_state then return end
    local dx = rx - move_state.cx
    local dy = ry - move_state.cy
    wm:move_resize(
        move_state.id,
        move_state.x + dx,
        move_state.y + dy,
        move_state.w,
        move_state.h
    )
end

function M.on_pointer_release(_rx, _ry, _btn)
    if not move_state then return end
    local id = move_state.id
    move_state = nil
    wm:ungrab_pointer()
    wm:save_geometry(id)
end

function M.render_window(win)
    if win.fullscreen or win.borderless then
        return nil
    end

    local th = wm:theme() or {}
    local active_bg = th.titlebar_active or 0xFF323644
    local inactive_bg = th.titlebar_inactive or 0xFF262832
    local fg_active = th.panel_fg or 0xFFFFFFFF
    local fg_inactive = th.panel_fg or 0xFFB0B0B8
    local btn_bg = th.button_bg or 0xFF3C4050
    local btn_hover = th.button_hover or 0xFF52586E

    local side_pad = win.maximized and 0 or BORDER_W
    local bar_w = math.max(1, win.w - side_pad * 2)
    local bar_bg = win.focused and active_bg or inactive_bg
    local txt_col = win.focused and fg_active or fg_inactive

    local btn_w = 22
    local btn_h = 18
    local btn_y = math.floor((TITLE_H - btn_h) / 2)
    local buttons_side = get_buttons_side()

    local children
    local text_pad

    if buttons_side == "left" then
        local function btn_left(slot_idx, label, hover_col, action)
            return field {
                x = 6 + (btn_w + 4) * (slot_idx - 1),
                y = btn_y,
                w = btn_w,
                h = btn_h,
                bg = btn_bg,
                bg_hover = hover_col,
                text = label,
                text_color = fg_active,
                text_size = 12,
                text_anchor = "center",
                text_one_line = true,
                radius = 4,
                on_press = action
            }
        end

        children = {
            btn_left(1, "×", 0xFFC04040, function() wm:close(win.id) end),
            btn_left(2, "□", btn_hover, function() wm:toggle_maximize(win.id) end),
            btn_left(3, "_", btn_hover, function() wm:minimize(win.id) end),
        }
        text_pad = 6 + (btn_w + 4) * 3 + 6
    else
        local function btn_right(offset_idx, label, hover_col, action)
            return field {
                x = bar_w - (btn_w + 4) * offset_idx - 4,
                y = btn_y,
                w = btn_w,
                h = btn_h,
                bg = btn_bg,
                bg_hover = hover_col,
                text = label,
                text_color = fg_active,
                text_size = 12,
                text_anchor = "center",
                text_one_line = true,
                radius = 4,
                on_press = action
            }
        end

        children = {
            btn_right(3, "_", btn_hover, function() wm:minimize(win.id) end),
            btn_right(2, "□", btn_hover, function() wm:toggle_maximize(win.id) end),
            btn_right(1, "×", 0xFFC04040, function() wm:close(win.id) end),
        }
        text_pad = 8
    end

    return field {
        x = side_pad,
        y = side_pad,
        w = bar_w,
        h = TITLE_H,
        bg = bar_bg,
        text = win.title,
        text_color = txt_col,
        text_size = 12,
        text_padding = text_pad,
        on_press = function()
            local cur = find_win(win.id) or win
            if cur.maximized or cur.fullscreen then return end
            local cx, cy = wm:cursor_pos()
            move_state = {
                id = win.id,
                cx = cx,
                cy = cy,
                x = cur.x,
                y = cur.y,
                w = cur.w,
                h = cur.h,
            }
            wm:grab_pointer("normal")
        end,
        on_right_click = function()
            local cx, cy = wm:cursor_pos()
            wm:emit("open_window_menu", win.id, cx, cy)
        end,
        children = children
    }
end

return M
