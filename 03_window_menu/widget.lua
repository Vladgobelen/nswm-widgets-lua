local M = {}

if wm and wm.bind_hotkeys then
    wm:bind_hotkeys({
        window_menu = "Alt+F3",
        close_active = "Alt+F4",
    })
end

local function find_win(id)
    for _, w in ipairs(wm:windows()) do
        if w.id == id then
            return w
        end
    end
    return nil
end

local function focused_win()
    for _, w in ipairs(wm:windows() or {}) do
        if w.focused then
            return w
        end
    end
    return nil
end

local function show_menu_for_win(win, rx, ry)
    if not win then
        return
    end

    local max_label = win.maximized and "Восстановить" or "Развернуть"
    local above_label = (win.above and "✓ " or "   ") .. "Поверх всех окон"
    local border_label = (win.borderless and "✓ " or "   ") .. "Без рамки"

    wm:open_popup(rx, ry, {
        {
            label = "Свернуть",
            on_click = function()
                wm:minimize(win.id)
            end
        },
        {
            label = max_label,
            on_click = function()
                wm:toggle_maximize(win.id)
            end
        },
        {
            label = above_label,
            on_click = function()
                wm:toggle_above(win.id)
            end
        },
        {
            label = border_label,
            on_click = function()
                wm:set_borderless(win.id, not win.borderless)
            end
        },
        { separator = true },
        {
            label = "Настройки окна...",
            on_click = function()
                wm:emit("open_window_settings", win.id)
            end
        },
        {
            label = "Настройки WM...",
            on_click = function()
                wm:emit("open_wm_settings", win.id)
            end
        },
        { separator = true },
        {
            label = "Закрыть",
            shortcut = "Alt+F4",
            on_click = function()
                wm:close(win.id)
            end
        },
    })
end

function M.on_hotkey(name)
    if name == "window_menu" then
        local win = focused_win()
        if not win then
            return false
        end
        local pad = win.padding or { left = 0, top = 0 }
        local rx = win.x + math.max(8, pad.left + 8)
        local ry = win.y + math.max(8, pad.top)
        show_menu_for_win(win, rx, ry)
        return true
    elseif name == "close_active" then
        local win = focused_win()
        if not win then
            return false
        end
        wm:close(win.id)
        return true
    end
    return false
end

function M.on_event(name, win_id, rx, ry)
    if name ~= "open_window_menu" then
        return
    end
    show_menu_for_win(find_win(win_id), rx, ry)
end

return M
