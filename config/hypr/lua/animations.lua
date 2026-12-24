-- -- ============================================================
-- ANIMATIONS
-- ============================================================

-- Кастомные кривые
hl.curve("fast", { type = "bezier", points = {{0.05, 0.9}, {0.1, 1.0}} })
hl.curve("overshot", { type = "bezier", points = {{0.13, 0.99}, {0.29, 1.1}} })
hl.curve("wind", { type = "bezier", points = {{0.00, 0.06}, {0.00, 1.03}} })
hl.curve("easeOutQuart", { type = "bezier", points = {{0.25, 1}, {0.5, 1}} })

-- Анимации
hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "fast" })
hl.animation({ leaf = "windows", enabled = true, speed = 2, bezier = "fast", style = "popin" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "easeOutQuart", style = "slide" })
hl.animation({ leaf = "layers", enabled = true, speed = 1, bezier = "fast", style = "popin" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2, bezier = "wind", style = "slide" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "easeOutQuart" })

-- hl.config({
--     misc = { animate_manual_resizes = true },
--     dwindle = { preserve_split = true },
-- })

hl.config({
    general = {
        layout = "scrolling",
    },
    misc = { animate_manual_resizes = true },
    dwindle = { preserve_split = true },
    scrolling = {
        column_width = 0.5,              
        fullscreen_on_one_column = true,
        focus_fit_method = 1,  -- 1 = вписывать активное окно в экран
        follow_focus = true,
        direction = "right",             -- прокручивать ленту при смене фокуса
        explicit_column_widths = "0.333, 0.5, 0.667, 1.0",
    },
})

-- -- ============================================================
-- -- ANIMATIONS (отключены ради быстродействия)
-- -- ============================================================
-- 
-- hl.config({
--     animations = {
--         enabled = false,
--     },
--     general = {
--         layout = "scrolling",
--     },
--     misc = {
--         animate_manual_resizes = false,
--         animate_mouse_windowdragging = false,
--     },
--     dwindle = {
--         preserve_split = true,
--     },
--     scrolling = {
--         column_width = 0.5,
--         fullscreen_on_one_column = true,
--         focus_fit_method = 1,   -- 1 = вписывать активное окно в экран
--         follow_focus = true,    -- прокручивать ленту при смене фокуса
--         direction = "right",
--         explicit_column_widths = "0.333, 0.5, 0.667, 1.0",
--     },
-- })
-- 
-- hl.config({
--     decoration = {
--         blur = { enabled = false },
--         shadow = { enabled = false },
--     },
-- })
-- 
