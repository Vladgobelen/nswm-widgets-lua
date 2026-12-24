local M = {}

local DIALOG_NAME = "window_settings"

local function find_win(id)
    for _, w in ipairs(wm:windows()) do
        if w.id == id then
            return w
        end
    end
    return nil
end

local function render_settings(win_id)
    local win = find_win(win_id)
    if not win then
        wm:close_dialog(DIALOG_NAME)
        return
    end

    local th = wm:theme() or {}
    local bg_main = th.panel_bg or 0xFF242630
    local bg_header = th.titlebar_active or 0xFF2E3240
    local fg_main = th.panel_fg or 0xFFFFFFFF
    local btn_bg = th.button_bg or 0xFF323542
    local btn_hover = th.button_hover or 0xFF4A6FA8
    local accent = th.accent or 0xFF3E6098

    local rule = wm:get_rule(win.id)
    local w, h = 420, 350

    local function checkbox(y, label, checked, on_toggle)
        local mark = checked and "[ ✓ ]" or "[     ]"
        local col = checked and accent or btn_bg
        return field {
            x = 16,
            y = y,
            w = w - 32,
            h = 30,
            bg = col,
            bg_hover = btn_hover,
            text = mark .. "   " .. label,
            text_color = fg_main,
            radius = 5,
            on_click = function()
                on_toggle()
                render_settings(win.id)
            end
        }
    end

    local function action_btn(x, y, bw, label, bg, hover, cb)
        return field {
            x = x,
            y = y,
            w = bw,
            h = 32,
            bg = bg,
            bg_hover = hover,
            text = label,
            text_color = fg_main,
            radius = 5,
            on_click = cb
        }
    end

    local app_label = (win.class ~= "" and win.class or "Окно")
    local geom_info = string.format("Геометрия: %dx%d  (%d, %d)", win.w, win.h, win.x, win.y)

    wm:open_dialog(DIALOG_NAME, field {
        x = 0,
        y = 0,
        w = w,
        h = h,
        bg = bg_main,
        children = {
            field {
                x = 0,
                y = 0,
                w = w,
                h = 34,
                bg = bg_header,
                text = "Особые параметры: " .. app_label,
                text_color = fg_main,
                text_size = 13,
                text_padding = 9,
            },
            field {
                x = 16,
                y = 44,
                w = w - 32,
                h = 22,
                text = "Приложение: " .. (rule.app_key ~= "" and rule.app_key or app_label),
                text_color = fg_main,
                text_size = 11,
                text_padding = 2,
            },
            field {
                x = 16,
                y = 66,
                w = w - 32,
                h = 22,
                text = geom_info,
                text_color = accent,
                text_size = 11,
                text_padding = 2,
            },

            checkbox(100, "Запоминать позицию и размер", rule.remember_geometry, function()
                wm:set_rule(win.id, "remember_geometry", not rule.remember_geometry)
            end),
            checkbox(138, "Запускать развёрнутым на весь экран", win.maximized, function()
                wm:set_rule(win.id, "maximized", not win.maximized)
            end),
            checkbox(176, "Без рамки и заголовка (Borderless)", win.borderless, function()
                wm:set_rule(win.id, "borderless", not win.borderless)
            end),
            checkbox(214, "Держать поверх всех окон", win.above, function()
                wm:set_rule(win.id, "above", not win.above)
            end),

            action_btn(16, 264, 188, "Сбросить и центрировать", btn_bg, btn_hover, function()
                wm:reset_rule(win.id)
                render_settings(win.id)
            end),
            action_btn(214, 264, 190, "Сохранить позицию", btn_bg, btn_hover, function()
                wm:save_geometry(win.id)
                render_settings(win.id)
            end),
            action_btn(w - 116, h - 42, 100, "Закрыть", 0xFF703838, 0xFF964848, function()
                wm:close_dialog(DIALOG_NAME)
            end),
        }
    })
end

function M.on_event(name, win_id)
    if name == "open_window_settings" then
        render_settings(win_id)
    end
end

return M
