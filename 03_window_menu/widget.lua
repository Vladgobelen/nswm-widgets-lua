local M = {}

local function find_win(id)
    for _, w in ipairs(wm:windows()) do
        if w.id == id then
            return w
        end
    end
    return nil
end

function M.on_event(name, win_id, rx, ry)
    if name ~= "open_window_menu" then
        return
    end

    local win = find_win(win_id)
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

return M
