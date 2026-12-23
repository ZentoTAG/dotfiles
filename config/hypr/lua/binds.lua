-- ============================================================
--  ПЕРЕМЕННЫЕ
-- ============================================================

local mainMod     = "SUPER"
local home        = os.getenv("HOME")
local terminal    = home .. "/.config/hypr/term"
local fileManager = home .. "/.config/hypr/file-manager"

local scripts = home .. "/data/dotfiles/scripts"
local timer   = scripts .. "/timer.sh"
local winrule = scripts .. "/winrule.sh"
local ocr     = scripts .. "/ocr"
local scratchpad_script = home .. "/.config/hypr/scratchpad.sh"

local OBS = "class:^(com\\.obsproject\\.Studio)$"

-- ============================================================
--  ХЕЛПЕРЫ
-- ============================================================

-- Текущий рабочий стол (special имеет приоритет)
local function active_ws()
    return hl.get_active_special_workspace() or hl.get_active_workspace()
end

local function toggle_float_centered()
    local window = hl.get_active_window()
    if not window then return end

    local was_floating = window.floating
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))

    -- При переводе в floating окно сразу оказывается по центру.
    if not was_floating then
        hl.dispatch(hl.dsp.window.center())
    end
end

-- Плавающий терминал, который выполняет команду и ждёт нажатия клавиши
local function float_term_pause(cmd)
    return hl.dsp.exec_cmd(
        terminal .. " --class term-float -e sh -c '" .. cmd ..
        "; echo; read -n 1 -s -r -p \"Нажми любую клавишу для выхода...\"'"
    )
end

-- Alt+<key> -> отправить Ctrl+<ctrl_key> в окно OBS
local function obs_bind(key, ctrl_key)
    hl.bind("ALT + " .. key, hl.dsp.send_shortcut({ mods = "CTRL", key = ctrl_key, window = OBS }))
end

-- Выбор действия по текущей раскладке (scrolling / dwindle)
local function layout_bind(dispatchers)
    return function()
        local ws = active_ws()
        local dispatcher = ws and dispatchers[ws.tiled_layout]
        if dispatcher then hl.dispatch(dispatcher) end
    end
end

-- ============================================================
--  ПРИЛОЖЕНИЯ
-- ============================================================

hl.bind(mainMod .. " + Return",        hl.dsp.exec_cmd(terminal .. " --directory " .. home))
-- hl.bind(mainMod .. " + SHIFT + Return", hl.dsp.exec_cmd(terminal .. " --class term-float"))
hl.bind(mainMod .. " + SHIFT + Return", hl.dsp.exec_cmd("zen-browser"))
hl.bind(mainMod .. " + E",             hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + SHIFT + E",     hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + B",             hl.dsp.exec_cmd(terminal .. " --title btop -e btop"))
hl.bind(mainMod .. " + P",             hl.dsp.exec_cmd("libreoffice " .. home .. "/data/docs/расписание.xlsx"))

-- ============================================================
--  NOCTALIA (лаунчер, панели, блокировка)
-- ============================================================

hl.bind(mainMod .. " + R",         hl.dsp.exec_cmd("noctalia msg panel-toggle launcher"))
hl.bind(mainMod .. " + F1",        hl.dsp.exec_cmd(
    "noctalia msg panel-toggle kenn/keybind-cheatsheet:cheatsheet"
), { description = "Помощь: показать cheatsheet биндов" })
hl.bind(mainMod .. " + N",         hl.dsp.exec_cmd("noctalia msg panel-toggle control-center"))
hl.bind(mainMod .. " + W",         hl.dsp.exec_cmd("noctalia msg panel-toggle session"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("noctalia msg panel-toggle clipboard"))
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("noctalia msg panel-toggle wallpaper"))
hl.bind(mainMod .. " + slash",     hl.dsp.exec_cmd("noctalia msg settings-toggle"))
hl.bind(mainMod .. " + L",         hl.dsp.exec_cmd("noctalia msg session lock"))

-- ============================================================
--  УТИЛИТЫ (OCR, таймеры, правила окон)
-- ============================================================

hl.bind(mainMod .. " + ALT + C", hl.dsp.exec_cmd(ocr))
hl.bind(mainMod .. " + ALT + W", hl.dsp.exec_cmd("hyprwrc"))

-- Таймер: T — запустить, Y — список, S — отмена
hl.bind(mainMod .. " + ALT + T", hl.dsp.exec_cmd(terminal .. " --class term-float --directory " .. home .. " -e " .. timer))
hl.bind(mainMod .. " + ALT + Y", float_term_pause(timer .. " ls"))
hl.bind(mainMod .. " + ALT + S", float_term_pause(timer .. " cancel"))

-- Правила окон: I — по class, P — записать в rules.lua, U — убрать последнее
hl.bind(mainMod .. " + ALT + I", hl.dsp.exec_cmd(winrule .. " stage class"))
hl.bind(mainMod .. " + ALT + P", hl.dsp.exec_cmd(winrule .. " apply"))
hl.bind(mainMod .. " + ALT + U", hl.dsp.exec_cmd(winrule .. " undo"))

-- ============================================================
--  СКРИНШОТЫ
-- ============================================================

hl.bind("ALT + K",             hl.dsp.exec_cmd("hyprshot -m region -o ~/data/media/screenshots"))
hl.bind("ALT + J",             hl.dsp.exec_cmd("hyprshot -m output -o ~/data/media/screenshots"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("hyprshot -m window"))

-- hl.bind("ALT + K",             hl.dsp.exec_cmd("noctalia msg screenshot-region"))
-- hl.bind("ALT + J",             hl.dsp.exec_cmd("noctalia msg screenshot-fullscreen"))
-- hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("noctalia msg screenshot-window"))

-- ============================================================
--  OBS (не менять)
-- ============================================================

obs_bind("1", "F10")
obs_bind("2", "F11")
obs_bind("3", "F1")
obs_bind("4", "F2")

-- ============================================================
--  УПРАВЛЕНИЕ ОКНАМИ
-- ============================================================

hl.bind(mainMod .. " + C", hl.dsp.window.close())
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + V", toggle_float_centered, {
    description = "Окно: переключить floating и центрировать",
})
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd("sh " .. scratchpad_script), {
    description = "Scratchpad: показать/скрыть терминал",
})

-- Переключение фокуса между плавающим и тайловым окном
hl.bind(mainMod .. " + ALT + Space", function()
    local window = hl.get_active_window()
    if not window then return end
    hl.dispatch(hl.dsp.window.cycle_next({
        floating = not window.floating,
        tiled = window.floating,
    }))
end)

-- Ручной resize (для плавающих), повторяется при удержании
for key, size in pairs({
    left  = { x = -20, y = 0 },
    right = { x = 20,  y = 0 },
    up    = { x = 0,   y = -20 },
    down  = { x = 0,   y = 20 },
}) do
    hl.bind(mainMod .. " + CTRL + " .. key,
        hl.dsp.window.resize({ x = size.x, y = size.y, relative = true }),
        { repeating = true })
end

-- ============================================================
--  НАВИГАЦИЯ И ПЕРЕМЕЩЕНИЕ ОКОН (стрелки)
-- ============================================================

for key, direction in pairs({ left = "l", right = "r", up = "u", down = "d" }) do
    -- Фокус
    hl.bind(mainMod .. " + " .. key, layout_bind({
        scrolling = hl.dsp.layout("focus " .. direction),
        dwindle   = hl.dsp.focus({ direction = direction }),
    }))

    -- Перемещение окна
    local move = { dwindle = hl.dsp.window.move({ direction = direction }) }
    if key == "left"  then move.scrolling = hl.dsp.layout("move -col") end
    if key == "right" then move.scrolling = hl.dsp.layout("move +col") end
    hl.bind(mainMod .. " + SHIFT + " .. key, layout_bind(move))
end

-- ============================================================
--  РАСКЛАДКИ
-- ============================================================

-- Переключить раскладку текущего стола: dwindle <-> scrolling
hl.bind(mainMod .. " + G", function()
    local ws = active_ws()
    if not ws then return end

    local layout = ws.tiled_layout == "dwindle" and "scrolling" or "dwindle"
    -- Для обычных столов числовой id надёжнее, чем селектор name:
    local selector = ws.special and tostring(ws.name) or tostring(ws.id)
    hl.workspace_rule({ workspace = selector, layout = layout })
end)

-- ---------- Scrolling: колонки ----------

-- Центрировать активную колонку, как в Niri.
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.layout("center"), {
    description = "Колонка: центрировать активную",
})

-- Цикл ширин: 1/3 -> 1/2 -> 2/3 -> 1.
hl.bind(mainMod .. " + Q", hl.dsp.layout("colresize +conf"), {
    description = "Колонка: следующая ширина",
})

-- Сдвиг окна по колонкам (дубль стрелок)
hl.bind(mainMod .. " + period", hl.dsp.layout("move +col"))
hl.bind(mainMod .. " + comma",  hl.dsp.layout("move -col"))

-- Поменять колонки местами
hl.bind(mainMod .. " + SHIFT + period", hl.dsp.layout("swapcol r"))
hl.bind(mainMod .. " + SHIFT + comma",  hl.dsp.layout("swapcol l"))

-- Ширина колонки
hl.bind(mainMod .. " + equal",         hl.dsp.layout("colresize +0.05"))
hl.bind(mainMod .. " + minus",         hl.dsp.layout("colresize -0.05"))
hl.bind(mainMod .. " + SHIFT + minus", hl.dsp.layout("colresize 0.5"))
hl.bind(mainMod .. " + SHIFT + Space", hl.dsp.layout("colresize 0.5"))

-- Вписать активное окно в экран
hl.bind(mainMod .. " + Space", hl.dsp.layout("fit active"))

-- Вынести активное окно в отдельную колонку
hl.bind(mainMod .. " + ALT + Return", function()
    local window = hl.get_active_window()
    local ws = active_ws()
    if window and not window.floating and ws and ws.tiled_layout == "scrolling" then
        hl.dispatch(hl.dsp.layout("expel"))
    end
end)

-- Super+Alt+стрелки:
--   плавающее окно  — двигать (с повтором при удержании)
--   тайловое окно   — переложить между колонками / вверх-вниз (scrolling)
for key, move in pairs({
    left  = { x = -20, y = 0,   relative = true },
    right = { x = 20,  y = 0,   relative = true },
    up    = { x = 0,   y = -20, relative = true },
    down  = { x = 0,   y = 20,  relative = true },
}) do
    local keys = mainMod .. " + ALT + " .. key

    hl.bind(keys, function()
        local window = hl.get_active_window()
        if window and window.floating then hl.dispatch(hl.dsp.window.move(move)) end
    end, { repeating = true })

    -- Без повтора: иначе колонка прыгала бы туда и обратно
    hl.bind(keys, function()
        local window = hl.get_active_window()
        local ws = active_ws()
        if not window or window.floating or not ws or ws.tiled_layout ~= "scrolling" then return end

        if key == "left" or key == "right" then
            local side = key == "left" and "prev" or "next"
            hl.dispatch(hl.dsp.layout("consume_or_expel " .. side))
        else
            local direction = key == "up" and "u" or "d"
            hl.dispatch(hl.dsp.window.move({ direction = direction }))
        end
    end)
end

-- ============================================================
--  РАБОЧИЕ СТОЛЫ
-- ============================================================

for i = 1, 9 do
    hl.bind(mainMod .. " + " .. i,           hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. i,   hl.dsp.window.move({ workspace = i }))
end

-- Следующий / предыдущий стол на текущем мониторе
hl.bind(mainMod .. " + TAB",         hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + SHIFT + TAB", hl.dsp.focus({ workspace = "e-1" }))

-- Отправить активное окно в scratchpad без переключения на него.
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({
    workspace = "special:scratchpad",
    follow = false,
}), { description = "Scratchpad: убрать активное окно" })

-- Super+D — «чистый» рабочий стол (стол 10) / возврат назад
hl.bind(mainMod .. " + D", function()
    local ws = hl.get_active_workspace()
    if not ws then return end
    hl.dispatch(hl.dsp.focus({ workspace = ws.id == 10 and "previous" or 10 }))
end)

-- Alt+Tab — оверлей переключения окон Noctalia (Shift внутри оверлея он понимает сам)
hl.bind("ALT + code:23", hl.dsp.exec_cmd("noctalia msg window-switcher"))

-- ============================================================
--  ГРОМКОСТЬ
-- ============================================================

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("noctalia msg volume-up"),   { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("noctalia msg volume-down"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("noctalia msg volume-mute"), { locked = true })

-- ============================================================
--  ВЫХОД
-- ============================================================

hl.bind(mainMod .. " + X",         hl.dsp.exec_cmd("notify-send \"Выход\" \"Нажми SUPER+SHIFT+Q для выхода\""))
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.exit())

-- ============================================================
--  СТАРОЕ (отключено, на всякий случай)
-- ============================================================

-- hl.bind(mainMod .. " + D", hl.dsp.workspace.toggle_special("desktop"))
-- hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("hyprlock"))
-- hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("wlogout"))
-- hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("waypaper"))
-- hl.bind("ALT + 4", hl.dsp.exec_cmd("pkill -USR1 -f gpu-screen-recorder"))
-- hl.bind(mainMod .. " + ALT + S", hl.dsp.exec_cmd("pkill -INT -f gpu-screen-recorder"))
-- hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
-- hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
-- hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
