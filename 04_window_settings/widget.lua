local M = {}

local DIALOG_NAME = "window_settings"
local active_tab = "geom"
local draft = {}

local function find_win(id)
    for _, w in ipairs(wm:windows() or {}) do
        if w.id == id then
            return w
        end
    end
    return nil
end

local function init_draft(win, rule)
    draft = {
        win_id = win.id,
        x = tostring(rule.x or win.x),
        y = tostring(rule.y or win.y),
        w = tostring(rule.w or win.w),
        h = tostring(rule.h or win.h),
        min_w = rule.min_w and tostring(rule.min_w) or "",
        min_h = rule.min_h and tostring(rule.min_h) or "",
        max_w = rule.max_w and tostring(rule.max_w) or "",
        max_h = rule.max_h and tostring(rule.max_h) or "",
    }
end

local function parse_int_or_nil(str)
    if not str then return nil end
    local trimmed = str:match("^%s*(%-?%d+)%s*$")
    if not trimmed then return nil end
    return tonumber(trimmed)
end

local function apply_geometry_draft(win_id)
    local nx = parse_int_or_nil(draft.x)
    local ny = parse_int_or_nil(draft.y)
    local nw = parse_int_or_nil(draft.w)
    local nh = parse_int_or_nil(draft.h)
    local min_w = parse_int_or_nil(draft.min_w)
    local min_h = parse_int_or_nil(draft.min_h)
    local max_w = parse_int_or_nil(draft.max_w)
    local max_h = parse_int_or_nil(draft.max_h)

    wm:set_rule(win_id, "x", nx)
    wm:set_rule(win_id, "y", ny)
    wm:set_rule(win_id, "w", nw)
    wm:set_rule(win_id, "h", nh)
    wm:set_rule(win_id, "min_w", min_w)
    wm:set_rule(win_id, "min_h", min_h)
    wm:set_rule(win_id, "max_w", max_w)
    wm:set_rule(win_id, "max_h", max_h)
end

local function render_settings(win_id)
    local win = find_win(win_id)
    if not win then
        wm:close_dialog(DIALOG_NAME)
        return
    end

    local rule = wm:get_rule(win.id)
    if draft.win_id ~= win.id then
        init_draft(win, rule)
    end

    local th = wm:theme() or {}
    local bg_main = th.panel_bg or 0xFF242630
    local bg_header = th.titlebar_active or 0xFF2E3240
    local fg_main = th.panel_fg or 0xFFFFFFFF
    local btn_bg = th.button_bg or 0xFF323542
    local btn_hover = th.button_hover or 0xFF4A6FA8
    local accent = th.accent or 0xFF3E6098

    local w, h = 470, 440
    local children = {}

    local function add(item)
        table.insert(children, item)
    end

    local function tab_btn(x, tw, id, label)
        local is_act = (active_tab == id)
        return field {
            x = x,
            y = 88,
            w = tw,
            h = 28,
            bg = is_act and accent or btn_bg,
            bg_hover = btn_hover,
            text = label,
            text_anchor = "center",
            text_color = fg_main,
            text_size = 11.5,
            radius = 4,
            on_click = function()
                active_tab = id
                render_settings(win.id)
            end,
        }
    end

    local function checkbox(y, label, checked, on_toggle)
        local mark = checked and "[ ✓ ]" or "[     ]"
        local col = checked and accent or btn_bg
        return field {
            x = 16,
            y = y,
            w = w - 32,
            h = 29,
            bg = col,
            bg_hover = btn_hover,
            text = mark .. "   " .. label,
            text_color = fg_main,
            text_size = 12,
            radius = 5,
            on_click = function()
                on_toggle()
                render_settings(win.id)
            end,
        }
    end

    local function action_btn(x, y, bw, label, bg, hover, cb)
        return field {
            x = x,
            y = y,
            w = bw,
            h = 30,
            bg = bg,
            bg_hover = hover,
            text = label,
            text_anchor = "center",
            text_color = fg_main,
            text_size = 11.5,
            radius = 5,
            on_click = cb,
        }
    end

    local function num_box(x, y, bw, lbl, key, ph)
        add(field {
            x = x,
            y = y,
            w = bw,
            h = 18,
            text = lbl,
            text_color = fg_main,
            text_size = 11,
            text_padding = 0,
        })
        add(input {
            x = x,
            y = y + 20,
            w = bw,
            h = 26,
            value = draft[key] or "",
            placeholder = ph or "",
            on_change = function(txt)
                draft[key] = txt
            end,
            on_submit = function(txt)
                draft[key] = txt
                apply_geometry_draft(win.id)
                render_settings(win.id)
            end,
        })
    end

    local app_label = (win.class ~= "" and win.class or "Окно")
    local geom_info = string.format("Текущая геометрия: %dx%d px  в точке (%d, %d)", win.w, win.h, win.x, win.y)

    add(field {
        x = 0,
        y = 0,
        w = w,
        h = 34,
        bg = bg_header,
        text = "Особые параметры KWin: " .. app_label,
        text_color = fg_main,
        text_size = 13,
        text_padding = 9,
    })
    add(field {
        x = 16,
        y = 40,
        w = w - 32,
        h = 20,
        text = "Идентификатор: " .. (rule.app_key ~= "" and rule.app_key or app_label),
        text_color = fg_main,
        text_size = 11,
        text_padding = 2,
    })
    add(field {
        x = 16,
        y = 60,
        w = w - 32,
        h = 20,
        text = geom_info,
        text_color = accent,
        text_size = 11,
        text_padding = 2,
    })

    add(tab_btn(16, 142, "geom", "Геометрия"))
    add(tab_btn(164, 142, "state", "Вид и слои"))
    add(tab_btn(312, 142, "focus", "Фокус и поведение"))

    if active_tab == "geom" then
        num_box(16, 126, 102, "Позиция X (px):", "x", tostring(win.x))
        num_box(128, 126, 102, "Позиция Y (px):", "y", tostring(win.y))
        num_box(240, 126, 102, "Ширина W (px):", "w", tostring(win.w))
        num_box(352, 126, 102, "Высота H (px):", "h", tostring(win.h))

        num_box(16, 180, 102, "Мин. ширина:", "min_w", "нет")
        num_box(128, 180, 102, "Мин. высота:", "min_h", "нет")
        num_box(240, 180, 102, "Макс. ширина:", "max_w", "нет")
        num_box(352, 180, 102, "Макс. высота:", "max_h", "нет")

        add(action_btn(16, 236, 214, "Взять текущие X/Y/W/H", btn_bg, btn_hover, function()
            local cur = find_win(win.id) or win
            draft.x = tostring(cur.x)
            draft.y = tostring(cur.y)
            draft.w = tostring(cur.w)
            draft.h = tostring(cur.h)
            apply_geometry_draft(win.id)
            render_settings(win.id)
        end))
        add(action_btn(240, 236, 214, "Применить пиксели", accent, btn_hover, function()
            apply_geometry_draft(win.id)
            render_settings(win.id)
        end))

        add(checkbox(276, "Запоминать позицию и размер при перемещении", rule.remember_geometry, function()
            wm:set_rule(win.id, "remember_geometry", not rule.remember_geometry)
        end))
        add(checkbox(312, "Заблокировать позицию (запретить перетаскивание)", rule.lock_position, function()
            wm:set_rule(win.id, "lock_position", not rule.lock_position)
        end))
        add(checkbox(348, "Заблокировать размер (запретить ресайз)", rule.lock_size, function()
            wm:set_rule(win.id, "lock_size", not rule.lock_size)
        end))
    elseif active_tab == "state" then
        add(checkbox(128, "Запускать развёрнутым на весь рабочий стол", win.maximized, function()
            wm:set_rule(win.id, "maximized", not win.maximized)
        end))
        add(checkbox(164, "Полноэкранный режим (Fullscreen)", win.fullscreen, function()
            wm:set_rule(win.id, "fullscreen", not win.fullscreen)
        end))
        add(checkbox(200, "Без рамки и заголовка (Borderless)", win.borderless, function()
            wm:set_rule(win.id, "borderless", not win.borderless)
        end))
        add(checkbox(236, "Держать поверх всех окон (Always on Top)", win.above, function()
            wm:set_rule(win.id, "above", not win.above)
        end))
        add(checkbox(272, "Держать позади всех окон (Always Below)", win.below, function()
            wm:set_rule(win.id, "below", not win.below)
        end))
        add(checkbox(308, "Пропускать в панели задач (Skip Taskbar)", win.skip_taskbar, function()
            wm:set_rule(win.id, "skip_taskbar", not win.skip_taskbar)
        end))
    elseif active_tab == "focus" then
        add(checkbox(128, "Не передавать фокус окну при открытии", rule.no_focus_on_open, function()
            wm:set_rule(win.id, "no_focus_on_open", not rule.no_focus_on_open)
        end))
        add(checkbox(164, "Защита от перехвата фокуса приложением", rule.focus_stealing_prevention, function()
            wm:set_rule(win.id, "focus_stealing_prevention", not rule.focus_stealing_prevention)
        end))
        add(checkbox(200, "Активировать окно при наведении мыши", rule.focus_follows_mouse, function()
            wm:set_rule(win.id, "focus_follows_mouse", not rule.focus_follows_mouse)
        end))
    end

    add(action_btn(16, h - 42, 176, "Сбросить все правила", btn_bg, btn_hover, function()
        wm:reset_rule(win.id)
        draft.win_id = nil
        render_settings(win.id)
    end))
    add(action_btn(200, h - 42, 146, "Сохранить в JSON", btn_bg, btn_hover, function()
        apply_geometry_draft(win.id)
        wm:save_geometry(win.id)
        render_settings(win.id)
    end))
    add(action_btn(w - 116, h - 42, 100, "Закрыть", btn_bg, btn_hover, function()
        wm:close_dialog(DIALOG_NAME)
    end))

    wm:open_dialog(DIALOG_NAME, field {
        w = w,
        h = h,
        bg = bg_main,
        children = children,
    })
end

function M.on_event(name, win_id)
    if name == "open_window_settings" then
        active_tab = "geom"
        draft.win_id = nil
        render_settings(win_id)
    end
end

return M
