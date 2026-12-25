local M = {}

local DIALOG_NAME = "wm_settings"
local SETTINGS_PATH = (os.getenv("HOME") or "") .. "/.config/nswm/settings.json"

local function load_settings()
    local f = io.open(SETTINGS_PATH, "r")
    if not f then
        return { buttons_side = "left" }
    end
    local content = f:read("*a") or ""
    f:close()
    local side = content:match('"buttons_side"%s*:%s*"([^"]+)"')
    return {
        buttons_side = (side == "right") and "right" or "left"
    }
end

local function save_settings(cfg)
    local f = io.open(SETTINGS_PATH, "w")
    if not f then
        return false
    end
    f:write(string.format('{\n  "buttons_side": "%s"\n}\n', cfg.buttons_side))
    f:close()
    return true
end

local function refresh_all_windows()
    for _, w in ipairs(wm:windows() or {}) do
        wm:refresh_decorations(w.id)
    end
end

local function render_wm_settings()
    local cfg = load_settings()
    local th = wm:theme() or {}
    local bg_main = th.panel_bg or 0xFF242630
    local bg_header = th.titlebar_active or 0xFF2E3240
    local fg_main = th.panel_fg or 0xFFFFFFFF
    local btn_bg = th.button_bg or 0xFF323542
    local btn_hover = th.button_hover or 0xFF4A6FA8
    local accent = th.accent or 0xFF3E6098

    local w, h = 380, 220

    local function radio_btn(y, label, selected, on_select)
        local mark = selected and "( ● )" or "(     )"
        local col = selected and accent or btn_bg
        return field {
            x = 16,
            y = y,
            w = w - 32,
            h = 32,
            bg = col,
            bg_hover = btn_hover,
            text = mark .. "   " .. label,
            text_color = fg_main,
            radius = 5,
            on_click = function()
                on_select()
                wm:emit("wm_settings_changed", cfg.buttons_side)
                refresh_all_windows()
                render_wm_settings()
            end
        }
    end

    wm:open_dialog(DIALOG_NAME, field {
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
                text = "Настройки оконного менеджера (nswm)",
                text_color = fg_main,
                text_size = 13,
                text_padding = 9,
            },
            field {
                x = 16,
                y = 46,
                w = w - 32,
                h = 22,
                text = "Расположение кнопок в заголовке окна:",
                text_color = fg_main,
                text_size = 12,
                text_padding = 2,
            },
            radio_btn(76, "Кнопки слева (по умолчанию)", cfg.buttons_side == "left", function()
                cfg.buttons_side = "left"
                save_settings(cfg)
            end),
            radio_btn(116, "Кнопки справа", cfg.buttons_side == "right", function()
                cfg.buttons_side = "right"
                save_settings(cfg)
            end),
            field {
                x = w - 116,
                y = h - 42,
                w = 100,
                h = 32,
                bg = btn_bg,
                bg_hover = btn_hover,
                text = "Закрыть",
                text_anchor = "center",
                text_color = fg_main,
                radius = 5,
                on_click = function()
                    wm:close_dialog(DIALOG_NAME)
                end
            }
        }
    })
end

function M.on_event(name, _win_id)
    if name == "open_wm_settings" then
        render_wm_settings()
    end
end

return M
