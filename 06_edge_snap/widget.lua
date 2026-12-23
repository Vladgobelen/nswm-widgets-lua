local M = {}

local CORNER_ZONE = 48   -- зона угла экрана (в пикселях) для тайлинга в четверть
local EDGE_ZONE = 16     -- зона у края экрана для тайлинга на половину / весь экран
local SNAP_DIST = 18     -- порог магнитного прилипания к краю/углу без изменения размера

local track = nil

local function find_win(id)
    for _, w in ipairs(wm:windows()) do
        if w.id == id then
            return w
        end
    end
    return nil
end

local function get_active_win()
    for _, w in ipairs(wm:windows()) do
        if w.focused and not w.hidden and not w.fullscreen and not w.maximized then
            return w
        end
    end
    return nil
end

function M.on_pointer_motion(_rx, _ry)
    local win = get_active_win()
    if not win then
        track = nil
        return
    end

    if not track or track.id ~= win.id then
        track = {
            id = win.id,
            start_x = win.x,
            start_y = win.y,
            start_w = win.w,
            start_h = win.h,
            moved = false,
            resized = false,
        }
        return
    end

    if win.x ~= track.start_x or win.y ~= track.start_y then
        if win.w == track.start_w and win.h == track.start_h then
            track.moved = true
        else
            track.resized = true
        end
    elseif win.w ~= track.start_w or win.h ~= track.start_h then
        track.resized = true
    end
end

function M.on_pointer_release(rx, ry, _btn)
    if not track then
        return
    end

    local t = track
    track = nil

    local win = find_win(t.id)
    if not win or win.maximized or win.fullscreen then
        return
    end

    local wa = wm:workarea()
    local wa_r = wa.x + wa.w
    local wa_b = wa.y + wa.h

    if t.moved then
        local near_left   = (rx <= wa.x + CORNER_ZONE)
        local near_right  = (rx >= wa_r - CORNER_ZONE)
        local near_top    = (ry <= wa.y + CORNER_ZONE)
        local near_bottom = (ry >= wa_b - CORNER_ZONE)

        local half_w = math.floor(wa.w / 2)
        local half_h = math.floor(wa.h / 2)

        -- 1. Приоритет углам (тайлинг в четверть экрана)
        if near_left and near_top then
            wm:move_resize(win.id, wa.x, wa.y, half_w, half_h)
            wm:save_geometry(win.id)
            return
        elseif near_right and near_top then
            wm:move_resize(win.id, wa.x + half_w, wa.y, wa.w - half_w, half_h)
            wm:save_geometry(win.id)
            return
        elseif near_left and near_bottom then
            wm:move_resize(win.id, wa.x, wa.y + half_h, half_w, wa.h - half_h)
            wm:save_geometry(win.id)
            return
        elseif near_right and near_bottom then
            wm:move_resize(win.id, wa.x + half_w, wa.y + half_h, wa.w - half_w, wa.h - half_h)
            wm:save_geometry(win.id)
            return
        end

        -- 2. Края экрана (половина экрана или разворачивание)
        if rx <= wa.x + EDGE_ZONE then
            wm:move_resize(win.id, wa.x, wa.y, half_w, wa.h)
            wm:save_geometry(win.id)
            return
        elseif rx >= wa_r - EDGE_ZONE then
            wm:move_resize(win.id, wa.x + half_w, wa.y, wa.w - half_w, wa.h)
            wm:save_geometry(win.id)
            return
        elseif ry <= wa.y + EDGE_ZONE then
            wm:toggle_maximize(win.id)
            return
        end

        -- 3. Магнитное прилипание при обычном переносе (с приоритетом на оба края сразу для угла)
        local nx, ny = win.x, win.y
        local snapped = false

        if math.abs(nx - wa.x) <= SNAP_DIST then
            nx = wa.x
            snapped = true
        elseif math.abs((nx + win.w) - wa_r) <= SNAP_DIST then
            nx = wa_r - win.w
            snapped = true
        end

        if math.abs(ny - wa.y) <= SNAP_DIST then
            ny = wa.y
            snapped = true
        elseif math.abs((ny + win.h) - wa_b) <= SNAP_DIST then
            ny = wa_b - win.h
            snapped = true
        end

        if snapped and (nx ~= win.x or ny ~= win.y) then
            wm:move_resize(win.id, nx, ny, win.w, win.h)
            wm:save_geometry(win.id)
        end
    elseif t.resized then
        -- Прилипание краёв при изменении размера (одновременно по X и Y для углов)
        local nx, ny, nw, nh = win.x, win.y, win.w, win.h
        local snapped = false

        if nx ~= t.start_x and math.abs(nx - wa.x) <= SNAP_DIST then
            nw = nw + (nx - wa.x)
            nx = wa.x
            snapped = true
        end
        if math.abs((nx + nw) - wa_r) <= SNAP_DIST then
            nw = wa_r - nx
            snapped = true
        end
        if ny ~= t.start_y and math.abs(ny - wa.y) <= SNAP_DIST then
            nh = nh + (ny - wa.y)
            ny = wa.y
            snapped = true
        end
        if math.abs((ny + nh) - wa_b) <= SNAP_DIST then
            nh = wa_b - ny
            snapped = true
        end

        if snapped and (nx ~= win.x or ny ~= win.y or nw ~= win.w or nh ~= win.h) then
            wm:move_resize(win.id, nx, ny, nw, nh)
            wm:save_geometry(win.id)
        end
    end
end

return M
