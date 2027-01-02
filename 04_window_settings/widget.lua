local M = {}

local RULES_DIR = (os.getenv("HOME") or "/tmp") .. "/.config/nswm/rules"
local DIALOG_NAME = "window_settings"

local active_tab = "geom"
local draft = {}
local rules_cache = {}

local function key_to_slug(app_key)
    if not app_key or app_key == "" then
        return "window"
    end
    local stripped = app_key:gsub("^class:", "")
    local base = stripped:match("([^/]+)$") or stripped
    local slug = base:lower():gsub("[^%w%-%._]", "_")
    if slug == "" then
        return "window"
    end
    return slug
end

local function default_rule(app_key)
    return {
        app_key = app_key or "",
        x = nil,
        y = nil,
        w = nil,
        h = nil,
        min_w = nil,
        min_h = nil,
        max_w = nil,
        max_h = nil,
        maximized = false,
        fullscreen = false,
        borderless = false,
        above = false,
        below = false,
        skip_taskbar = false,
        remember_geometry = true,
        lock_position = false,
        lock_size = false,
        no_focus_on_open = false,
        focus_stealing_prevention = false,
        focus_follows_mouse = false,
    }
end

local function load_rule_by_slug(slug)
    if not slug or slug == "" then
        return nil
    end
    if rules_cache[slug] ~= nil then
        return rules_cache[slug] or nil
    end
    local path = RULES_DIR .. "/" .. slug .. ".json"
    local f = io.open(path, "r")
    if not f then
        rules_cache[slug] = false
        return nil
    end
    local raw = f:read("*a")
    f:close()
    local ok, data = pcall(json.decode, raw)
    if ok and type(data) == "table" then
        if not data.app_key or data.app_key == "" then
            data.app_key = slug
        end
        if data.remember_geometry == nil then
            data.remember_geometry = true
        end
        rules_cache[slug] = data
        return data
    end
    rules_cache[slug] = false
    return nil
end

local function save_rule_slug(slug, rule)
    if not slug or slug == "" or not rule then
        return
    end
    fs.mkdir(RULES_DIR)
    rules_cache[slug] = rule
    local path = RULES_DIR .. "/" .. slug .. ".json"
    local tmp = path .. ".tmp"
    local f = io.open(tmp, "w")
    if not f then
        return
    end
    local payload = {
        app_key = rule.app_key or slug,
        x = rule.x,
        y = rule.y,
        w = rule.w,
        h = rule.h,
        min_w = rule.min_w,
        min_h = rule.min_h,
        max_w = rule.max_w,
        max_h = rule.max_h,
        maximized = rule.maximized == true,
        fullscreen = rule.fullscreen == true,
        borderless = rule.borderless == true,
        above = rule.above == true,
        below = rule.below == true,
        skip_taskbar = rule.skip_taskbar == true,
        remember_geometry = rule.remember_geometry ~= false,
        lock_position = rule.lock_position == true,
        lock_size = rule.lock_size == true,
        no_focus_on_open = rule.no_focus_on_open == true,
        focus_stealing_prevention = rule.focus_stealing_prevention == true,
        focus_follows_mouse = rule.focus_follows_mouse == true,
    }
    f:write(json.encode(payload) .. "\n")
    f:close()
    os.rename(tmp, path)
end

local function resolve_existing_slug(win)
    local akey = win.app_key or ""
    local cls = win.class or ""
    if akey ~= "" and not akey:match("^id:") then
        local slug = key_to_slug(akey)
        if load_rule_by_slug(slug) then
            return slug
        end
    end
    if cls ~= "" then
        local cls_slug = key_to_slug("class:" .. cls)
        if load_rule_by_slug(cls_slug) then
            return cls_slug
        end
    end
    return nil
end

local function canonical_slug(win)
    local existing = resolve_existing_slug(win)
    if existing then
        return existing
    end
    local akey = win.app_key or ""
    local cls = win.class or ""
    if akey ~= "" and not akey:match("^id:") then
        return key_to_slug(akey)
    end
    if cls ~= "" then
        return key_to_slug("class:" .. cls)
    end
    return nil
end

local function get_or_create_rule(win)
    local slug = canonical_slug(win)
    if not slug then
        return default_rule(""), nil
    end
    local r = load_rule_by_slug(slug)
    if not r then
        local akey = (win.app_key and win.app_key ~= "" and not win.app_key:match("^id:"))
            and win.app_key
            or ("class:" .. (win.class or slug))
        r = default_rule(akey)
        rules_cache[slug] = r
    end
    return r, slug
end

local function find_existing_rule(win)
    local slug = resolve_existing_slug(win)
    if not slug then
        return nil, nil
    end
    return load_rule_by_slug(slug), slug
end

local function push_policy_to_wm(win_id, rule)
    local has_saved_pos = (rule.lock_position == true)
        or (rule.remember_geometry ~= false and rule.x ~= nil and rule.y ~= nil)
    local has_saved_size = (rule.lock_size == true)
        or (rule.remember_geometry ~= false and rule.w ~= nil and rule.h ~= nil)

    wm:set_policy(win_id, "policy", {
        min_w = rule.min_w,
        min_h = rule.min_h,
        max_w = rule.max_w,
        max_h = rule.max_h,
        lock_position = has_saved_pos,
        lock_size = has_saved_size,
        focus_stealing_prevention = rule.focus_stealing_prevention == true,
        focus_follows_mouse = rule.focus_follows_mouse == true,
    })
end

local function apply_rule_to_window(win)
    if not win then
        return
    end
    local rule = find_existing_rule(win)
    if not rule then
        local wa = wm:workarea() or { x = 0, y = 0, w = 1920, h = 1080 }
        local fw = math.min(math.max(win.w, 160), wa.w)
        local fh = math.min(math.max(win.h, 100), wa.h)
        local fx, fy = win.x, win.y
        if fx == 0 and fy == 0 then
            fx = wa.x + math.floor(math.max(0, wa.w - fw) / 2)
            fy = wa.y + math.floor(math.max(0, wa.h - fh) / 2)
        end
        if fx ~= win.x or fy ~= win.y or fw ~= win.w or fh ~= win.h then
            wm:move_resize(win.id, fx, fy, fw, fh)
        end
        return
    end

    push_policy_to_wm(win.id, rule)

    wm:set_borderless(win.id, rule.borderless == true)
    wm:set_fullscreen(win.id, rule.fullscreen == true)

    if not rule.fullscreen then
        if rule.maximized then
            wm:set_maximized(win.id, true)
        else
            wm:set_maximized(win.id, false)
            local tx, ty, tw, th = win.x, win.y, win.w, win.h
            local changed = false

            if rule.remember_geometry ~= false or rule.lock_size then
                if type(rule.w) == "number" and type(rule.h) == "number" and rule.w >= 100 and rule.h >= 80 then
                    tw = math.floor(rule.w)
                    th = math.floor(rule.h)
                    changed = true
                end
            end
            if rule.remember_geometry ~= false or rule.lock_position then
                if type(rule.x) == "number" and type(rule.y) == "number" then
                    tx = math.floor(rule.x)
                    ty = math.floor(rule.y)
                    changed = true
                end
            end

            if changed then
                wm:move_resize(win.id, tx, ty, tw, th)
            end
        end
    end

    if rule.above then
        wm:set_above(win.id, true)
    elseif rule.below then
        wm:set_below(win.id, true)
    else
        wm:set_above(win.id, false)
        wm:set_below(win.id, false)
    end

    wm:set_skip_taskbar(win.id, rule.skip_taskbar == true)
end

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

local function apply_geometry_draft(win)
    local rule, slug = get_or_create_rule(win)
    rule.x = parse_int_or_nil(draft.x)
    rule.y = parse_int_or_nil(draft.y)
    rule.w = parse_int_or_nil(draft.w)
    rule.h = parse_int_or_nil(draft.h)
    rule.min_w = parse_int_or_nil(draft.min_w)
    rule.min_h = parse_int_or_nil(draft.min_h)
    rule.max_w = parse_int_or_nil(draft.max_w)
    rule.max_h = parse_int_or_nil(draft.max_h)

    if slug then
        save_rule_slug(slug, rule)
    end
    push_policy_to_wm(win.id, rule)

    local tx = rule.x or win.x
    local ty = rule.y or win.y
    local tw = rule.w or win.w
    local th = rule.h or win.h
    wm:move_resize(win.id, tx, ty, tw, th)
end

local function render_settings(win_id)
    local win = find_win(win_id)
    if not win then
        wm:close_dialog(DIALOG_NAME)
        return
    end

    local existing = find_existing_rule(win)
    local rule = existing or default_rule(win.app_key)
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

    local function set_flag(key, val)
        local r, slug = get_or_create_rule(win)
        r[key] = val
        if key == "above" and val then r.below = false end
        if key == "below" and val then r.above = false end
        if slug then
            save_rule_slug(slug, r)
        end
        push_policy_to_wm(win.id, r)
        if key == "maximized" then
            wm:set_maximized(win.id, val)
        elseif key == "fullscreen" then
            wm:set_fullscreen(win.id, val)
        elseif key == "borderless" then
            wm:set_borderless(win.id, val)
        elseif key == "above" then
            wm:set_above(win.id, val)
        elseif key == "below" then
            wm:set_below(win.id, val)
        elseif key == "skip_taskbar" then
            wm:set_skip_taskbar(win.id, val)
        end
        wm:refresh_decorations(win.id)
    end

    local function tab_btn(x, tw, id, label)
        local is_act = (active_tab == id)
        return field {
            x = x, y = 88, w = tw, h = 28,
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
            x = 16, y = y, w = w - 32, h = 29,
            bg = col, bg_hover = btn_hover,
            text = mark .. "   " .. label,
            text_color = fg_main, text_size = 12, radius = 5,
            on_click = function()
                on_toggle()
                render_settings(win.id)
            end,
        }
    end

    local function action_btn(x, y, bw, label, bg, hover, cb)
        return field {
            x = x, y = y, w = bw, h = 30,
            bg = bg, bg_hover = hover,
            text = label, text_anchor = "center",
            text_color = fg_main, text_size = 11.5, radius = 5,
            on_click = cb,
        }
    end

    local function num_box(x, y, bw, lbl, key, ph)
        add(field {
            x = x, y = y, w = bw, h = 18,
            text = lbl, text_color = fg_main, text_size = 11, text_padding = 0,
        })
        add(input {
            x = x, y = y + 20, w = bw, h = 26,
            value = draft[key] or "",
            placeholder = ph or "",
            on_change = function(txt)
                draft[key] = txt
            end,
            on_submit = function(txt)
                draft[key] = txt
                local cur = find_win(win.id) or win
                apply_geometry_draft(cur)
                render_settings(win.id)
            end,
        })
    end

    local app_label = (win.class ~= "" and win.class or "Окно")
    local geom_info = string.format("Текущая геометрия: %dx%d px  в точке (%d, %d)", win.w, win.h, win.x, win.y)

    add(field {
        x = 0, y = 0, w = w, h = 34,
        bg = bg_header,
        text = "Особые параметры nswm: " .. app_label,
        text_color = fg_main, text_size = 13, text_padding = 9,
    })
    add(field {
        x = 16, y = 40, w = w - 32, h = 20,
        text = "Идентификатор: " .. (rule.app_key ~= "" and rule.app_key or app_label),
        text_color = fg_main, text_size = 11, text_padding = 2,
    })
    add(field {
        x = 16, y = 60, w = w - 32, h = 20,
        text = geom_info,
        text_color = accent, text_size = 11, text_padding = 2,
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
            apply_geometry_draft(cur)
            render_settings(win.id)
        end))
        add(action_btn(240, 236, 214, "Применить пиксели", accent, btn_hover, function()
            local cur = find_win(win.id) or win
            apply_geometry_draft(cur)
            render_settings(win.id)
        end))

        add(checkbox(276, "Запоминать позицию и размер при перемещении", rule.remember_geometry ~= false, function()
            set_flag("remember_geometry", not (rule.remember_geometry ~= false))
        end))
        add(checkbox(312, "Заблокировать позицию (запретить перетаскивание)", rule.lock_position == true, function()
            set_flag("lock_position", not (rule.lock_position == true))
        end))
        add(checkbox(348, "Заблокировать размер (запретить ресайз)", rule.lock_size == true, function()
            set_flag("lock_size", not (rule.lock_size == true))
        end))
    elseif active_tab == "state" then
        add(checkbox(128, "Запускать развёрнутым на весь рабочий стол", win.maximized, function()
            set_flag("maximized", not win.maximized)
        end))
        add(checkbox(164, "Полноэкранный режим (Fullscreen)", win.fullscreen, function()
            set_flag("fullscreen", not win.fullscreen)
        end))
        add(checkbox(200, "Без рамки и заголовка (Borderless)", win.borderless, function()
            set_flag("borderless", not win.borderless)
        end))
        add(checkbox(236, "Держать поверх всех окон (Always on Top)", win.above, function()
            set_flag("above", not win.above)
        end))
        add(checkbox(272, "Держать позади всех окон (Always Below)", win.below, function()
            set_flag("below", not win.below)
        end))
        add(checkbox(308, "Пропускать в панели задач (Skip Taskbar)", win.skip_taskbar, function()
            set_flag("skip_taskbar", not win.skip_taskbar)
        end))
    elseif active_tab == "focus" then
        add(checkbox(128, "Не передавать фокус окну при открытии", rule.no_focus_on_open == true, function()
            set_flag("no_focus_on_open", not (rule.no_focus_on_open == true))
        end))
        add(checkbox(164, "Защита от перехвата фокуса приложением", rule.focus_stealing_prevention == true, function()
            set_flag("focus_stealing_prevention", not (rule.focus_stealing_prevention == true))
        end))
        add(checkbox(200, "Активировать окно при наведении мыши", rule.focus_follows_mouse == true, function()
            set_flag("focus_follows_mouse", not (rule.focus_follows_mouse == true))
        end))
    end

    add(action_btn(16, h - 42, 176, "Сбросить все правила", btn_bg, btn_hover, function()
        local slug = resolve_existing_slug(win)
        if slug then
            rules_cache[slug] = false
            fs.remove(RULES_DIR .. "/" .. slug .. ".json")
        end
        wm:set_policy(win.id, "policy", {})
        wm:set_above(win.id, false)
        wm:set_below(win.id, false)
        wm:set_skip_taskbar(win.id, false)
        wm:set_borderless(win.id, false)
        wm:set_fullscreen(win.id, false)
        wm:set_maximized(win.id, false)
        wm:refresh_decorations(win.id)
        draft.win_id = nil
        render_settings(win.id)
    end))
    add(action_btn(200, h - 42, 146, "Сохранить в JSON", btn_bg, btn_hover, function()
        local cur = find_win(win.id) or win
        draft.x = tostring(cur.x)
        draft.y = tostring(cur.y)
        draft.w = tostring(cur.w)
        draft.h = tostring(cur.h)
        apply_geometry_draft(cur)
        render_settings(win.id)
    end))
    add(action_btn(w - 116, h - 42, 100, "Закрыть", btn_bg, btn_hover, function()
        wm:close_dialog(DIALOG_NAME)
    end))

    wm:open_dialog(DIALOG_NAME, field {
        w = w, h = h, bg = bg_main, children = children,
    })
end

function M.on_window_open(win)
    apply_rule_to_window(win)
end

function M.on_window_updated(win)
    apply_rule_to_window(win)
end

function M.on_event(name, win_id)
    if name == "open_window_settings" then
        active_tab = "geom"
        draft.win_id = nil
        render_settings(win_id)
    end
end

return M
