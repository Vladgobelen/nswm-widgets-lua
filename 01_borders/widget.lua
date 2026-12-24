local M = {}

local BORDER = 1
local MIN_W = 200
local MIN_H = 120
local resize_state = nil

local function find_win(id)
    for _, w in ipairs(wm:windows()) do
        if w.id == id then
            return w
        end
    end
    return nil
end

function M.on_window_open(win)
    if not win.fullscreen and not win.borderless then
        local p = win.padding
        wm:set_padding(
            win.id,
            p.left + BORDER,
            p.top + BORDER,
            p.right + BORDER,
            p.bottom + BORDER
        )
    end
end

function M.on_pointer_motion(rx, ry)
    if not resize_state then return end
    local s = resize_state
    local dx = rx - s.cx
    local dy = ry - s.cy

    local x, y, w, h = s.x, s.y, s.w, s.h

    if s.edge:find("left") then
        local nx = math.min(s.x + dx, s.x + s.w - MIN_W)
        w = s.w + (s.x - nx)
        x = nx
    elseif s.edge:find("right") then
        w = math.max(MIN_W, s.w + dx)
    end

    if s.edge:find("top") then
        local ny = math.min(s.y + dy, s.y + s.h - MIN_H)
        h = s.h + (s.y - ny)
        y = ny
    elseif s.edge:find("bottom") then
        h = math.max(MIN_H, s.h + dy)
    end

    wm:move_resize(s.id, x, y, w, h)
end

function M.on_pointer_release(_rx, _ry, _btn)
    if not resize_state then return end
    local id = resize_state.id
    resize_state = nil
    wm:ungrab_pointer()
    wm:save_geometry(id)
end

function M.render_window(win)
    if win.maximized or win.fullscreen or win.borderless then
        return nil
    end

    local th = wm:theme() or {}
    local col_active = th.accent or 0xFF5A8DEE
    local col_inactive = th.border or 0xFF3A3D4A
    local col = win.focused and col_active or col_inactive

    local w, h = win.w, win.h
    local c = 8

    local function zone(x, y, zw, zh, edge)
        return field {
            x = x,
            y = y,
            w = zw,
            h = zh,
            bg = col,
            cursor = edge,
            on_press = function()
                local cur = find_win(win.id) or win
                if cur.maximized or cur.fullscreen then return end
                local cx, cy = wm:cursor_pos()
                resize_state = {
                    id = win.id,
                    edge = edge,
                    cx = cx,
                    cy = cy,
                    x = cur.x,
                    y = cur.y,
                    w = cur.w,
                    h = cur.h,
                }
                wm:grab_pointer(edge)
            end
        }
    end

    return field {
        x = 0,
        y = 0,
        w = w,
        h = h,
        children = {
            zone(c, 0, math.max(1, w - 2 * c), BORDER, "top"),
            zone(c, h - BORDER, math.max(1, w - 2 * c), BORDER, "bottom"),
            zone(0, c, BORDER, math.max(1, h - 2 * c), "left"),
            zone(w - BORDER, c, BORDER, math.max(1, h - 2 * c), "right"),
            zone(0, 0, c, BORDER, "top_left"),
            zone(0, 0, BORDER, c, "top_left"),
            zone(w - c, 0, c, BORDER, "top_right"),
            zone(w - BORDER, 0, BORDER, c, "top_right"),
            zone(0, h - BORDER, c, BORDER, "bottom_left"),
            zone(0, h - c, BORDER, c, "bottom_left"),
            zone(w - c, h - BORDER, c, BORDER, "bottom_right"),
            zone(w - BORDER, h - c, BORDER, c, "bottom_right"),
        }
    }
end

return M
