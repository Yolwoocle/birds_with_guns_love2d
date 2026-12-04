local bit = require "bit"

local _default_menu_line_spacing = 2
local _max_menu_line_spacing = 5
local _menu_padding = 6
local _menu_width = 82

local Options = require "lib.options.options"

function _init_menus()
    __paused = false

    __menus = {}
    __menu_stack = {}
    __reset_menus()

    __current_menu_name = nil
    __current_menu = nil
    __current_menu_width = _menu_width

    __current_selection_index = 1

    __last_mx = -1
    __last_my = -1

    __menu_mouse_enabled = true
end

function _new_menu(params)
    params = params or {}

    local menu = {}
    menu.items = {}
    menu.override_line_spacing = params.override_line_spacing

    return menu
end

function _new_menu_item(label, callback, params)
    params = params or {}

    local label_func
    local label_str
    if type(label) == "string" then
        label_func = function() return label end
        label_str = label
    elseif type(label) == "function" then
        label_func = label
        label_str = label()
    else
        assert(false, "Label param is neither string nor function")
    end

    local item = {
        original_label = label_str,
        label = label_str,
        label_func = label_func,
        callback = callback,
        init = params.init or label_func,

        x = 0,
        y = 0,
        w = 0,
        h = 0
    }
    item.permanent = param(params.permanent, false)

    return item
end

function __menu_back()
    if #__menu_stack <= 1 then
        _unpause()
        return
    end
    local menu = table.remove(__menu_stack)
    _set_menu(menu, {is_back = true})
end

function on_click_callback(callback)
    return function(bitfield)
        if bit.band(bit.lshift(1, BTN_O), bitfield) > 0 then
            callback(bitfield)
        end
    end
end

function __reset_menus()
    local function toggle_labeller(label, option_name)
        return function()
            return label .. ":" .. (Options:get(option_name) and "{menu_on}" or "{menu_off}")
        end
    end
    local function toggle_setter(option_name)
        return function()
            Options:set(option_name, not Options:get(option_name))
        end
    end

    local function slider_labeller(label, option_name, steps)
        steps = steps or 8
        return function()
            local v = round(Options:get(option_name) * steps)
            return label .. ": " .. (repeat_string("▮", v) .. repeat_string("-", steps - v))
        end
    end
    local function slider_setter(option_name, steps)
        steps = steps or 8
        return function(bitfield)
            local left = bit.band(1, bitfield) > 0
            local right = (bit.band(2, bitfield) > 0) or (bit.band(bit.lshift(1, BTN_O), bitfield) > 0)
            if left then
                Options:set(option_name, mid(Options:get(option_name) - 1 / steps, 0, 1))
            end
            if right then
                Options:set(option_name, mid(Options:get(option_name) + 1 / steps, 0, 1))
            end
        end
    end

    
    local function enum_labeller(label, option_name, values)
        return function()
            local v = Options:get(option_name)
            local txt = values[v] or ""
            return label .. ": " .. txt .. ""
        end
    end
    local function enum_setter(option_name, max_values)
        return function(bitfield)
            local left = bit.band(1, bitfield) > 0
            local right = (bit.band(2, bitfield) > 0) or (bit.band(bit.lshift(1, BTN_O), bitfield) > 0)
            local v = Options:get(option_name)
            if left then
                v = v-1
            end
            if right then
                v = v+1
            end
            v = (v-1) % max_values + 1
            Options:set(option_name, v)
        end
    end

    local function lang_labeller(lang)
        return function()
            return "{lang_" .. lang .. "} " .. (Options:get("language") == lang and "★" or " ")
        end
    end
    local function lang_setter(lang)
        return function(bitfield)
            Options:set("language", lang)
        end
    end

    local function controls_labeller(label, button_code, keytype)
        return function()
            local map = __btn_map[button_code]
            local btns = ""
            for i=1, #(map or {}) do
                local mapkeytype = sub(map[i], 1, 1)
                if mapkeytype == keytype then
                    btns = btns.."{:"..map[i].."}"
                end
            end

            if __is_in_input_standby and button_code == __standby_button_code then
                btns = "[{menu_press_button}]"
            end

            local text = label .. ": ".. btns
            return text
        end
    end

    local function controls_setter(button_code, inputtype)
        return on_click_callback(function()
            __start_input_standby(button_code, inputtype)
        end)
    end

    __menus = {
        pause = _new_menu(),
        options = _new_menu(),
        language = _new_menu({override_line_spacing = _max_menu_line_spacing}),
        quit_confirm = _new_menu(),
        controls = _new_menu(),
        controls_k_p1 = _new_menu(),
        controls_k_p2 = _new_menu(),
        controls_c_p1 = _new_menu(),
        controls_c_p2 = _new_menu(),
        choose_coop = _new_menu(),
        connect_gamepad = _new_menu(),
    }

    -- Pause
    menuitem(1, "{menu_continue}", on_click_callback(function()
        _unpause()
    end))
    menuitem(2, "{menu_restart}", on_click_callback(function()
        run()
    end))
    menuitem(3, "{menu_options}", on_click_callback(function()
        _set_menu("options")
    end))
    menuitem(4, "{menu_quit}", on_click_callback(function()
        _set_menu("quit_confirm")
    end))

    -- Quit confirm
    menuitem({"quit_confirm", 1}, "{menu_back}", on_click_callback(function()
        __menu_back()
    end))
    menuitem({"quit_confirm", 2}, "{menu_quit_confirm}", on_click_callback(function()
        quit()
    end))

    -- Options
    menuitem({ "options", 1 }, "{menu_back}", on_click_callback(function()
        __menu_back()
    end))
    menuitem({ "options", 2 },
        toggle_labeller("{menu_sound}", "sound_on"),
        toggle_setter("sound_on")
    )
    menuitem({ "options", 3 },
        slider_labeller("{menu_volume}", "volume"),
        slider_setter("volume")
    )
    menuitem({ "options", 4 },
        toggle_labeller("{menu_fullscreen}", "fullscreen"),
        toggle_setter("fullscreen")
    )
    menuitem({ "options", 5 }, "{menu_language}", on_click_callback(function()
        _set_menu("language")
    end))
    menuitem({ "options", 6 }, "{menu_controls}", on_click_callback(function()
        _set_menu("controls")
    end))

    -- Language
    menuitem({ "language", 1 }, "{menu_back}", on_click_callback(function()
        __menu_back()
    end))
    menuitem({ "language", 2 },
        lang_labeller("en"),
        lang_setter("en")
    )
    menuitem({ "language", 3 },
        lang_labeller("fr"),
        lang_setter("fr")
    )
    menuitem({ "language", 4 },
        lang_labeller("zh"),
        lang_setter("zh")
    )
    menuitem({ "language", 5 },
        lang_labeller("ja"),
        lang_setter("ja")
    )
    menuitem({ "language", 6 },
        lang_labeller("ja_Hrkt"),
        lang_setter("ja_Hrkt")
    )
    menuitem({ "language", 7 },
        lang_labeller("ko"),
        lang_setter("ko")
    )

    -- Controls
    menuitem({"controls", 1}, "{menu_back}", on_click_callback(function()
        __menu_back()
    end))
    menuitem({"controls", 2}, "{menu_input_mode_keyboard} 1", on_click_callback(function()
        _set_menu("controls_k_p1")
    end))
    menuitem({"controls", 3}, "{menu_input_mode_keyboard} 2", on_click_callback(function()
        _set_menu("controls_k_p2")
    end))
    menuitem({"controls", 4}, "{menu_input_mode_gamepad} 1", on_click_callback(function()
        _set_menu("controls_c_p1")
    end))
    menuitem({"controls", 5}, "{menu_input_mode_gamepad} 2", on_click_callback(function()
        _set_menu("controls_c_p2")
    end))
    
    -- Controls keyboard P1
    for n=1, 2 do
        menuitem({"controls_k_p"..tostring(n), 1}, "{menu_back}", on_click_callback(function()
            __menu_back()
        end))
        menuitem({"controls_k_p"..tostring(n), 2}, 
            controls_labeller("{action_left}", BTN_LEFT + 6*(n-1), "K"), 
            controls_setter(BTN_LEFT + 6*(n-1), "K")
        )
        menuitem({"controls_k_p"..tostring(n), 3},  
            controls_labeller("{action_right}", BTN_RIGHT + 6*(n-1), "K"), 
            controls_setter(BTN_RIGHT + 6*(n-1), "K")
        )
        menuitem({"controls_k_p"..tostring(n), 4},  
            controls_labeller("{action_up}", BTN_UP + 6*(n-1), "K"), 
            controls_setter(BTN_UP + 6*(n-1), "K")
        )
        menuitem({"controls_k_p"..tostring(n), 5},  
            controls_labeller("{action_down}", BTN_DOWN + 6*(n-1), "K"), 
            controls_setter(BTN_DOWN + 6*(n-1), "K")
        )
        menuitem({"controls_k_p"..tostring(n), 6},  
            controls_labeller("{action_shoot}", BTN_X + 6*(n-1), "K"), 
            controls_setter(BTN_X + 6*(n-1), "K")
        )
        menuitem({"controls_k_p"..tostring(n), 7},  
            controls_labeller("{action_weapon}", BTN_O + 6*(n-1), "K"), 
            controls_setter(BTN_O + 6*(n-1), "K")
        )
    end 
    
    -- Controls controller 
    for n=1, 2 do
        menuitem({"controls_c_p"..tostring(n), 1}, "{menu_back}", on_click_callback(function()
            __menu_back()
        end))

        menuitem({"controls_c_p"..tostring(n), 2}, 
            toggle_labeller("{input_invert_stick}", "p"..tostring(n).."_invert_stick"),
            toggle_setter("p"..tostring(n).."_invert_stick")
        )

        menuitem({"controls_c_p"..tostring(n), 3}, 
            controls_labeller("{action_left}", BTN_LEFT + 6*(n-1), "C"), 
            controls_setter(BTN_LEFT + 6*(n-1), "C")
        )
        menuitem({"controls_c_p"..tostring(n), 4},  
            controls_labeller("{action_right}", BTN_RIGHT + 6*(n-1), "C"), 
            controls_setter(BTN_RIGHT + 6*(n-1), "C")
        )
        menuitem({"controls_c_p"..tostring(n), 5},  
            controls_labeller("{action_up}", BTN_UP + 6*(n-1), "C"), 
            controls_setter(BTN_UP + 6*(n-1), "C")
        )
        menuitem({"controls_c_p"..tostring(n), 6},  
            controls_labeller("{action_down}", BTN_DOWN + 6*(n-1), "C"), 
            controls_setter(BTN_DOWN + 6*(n-1), "C")
        )
        menuitem({"controls_c_p"..tostring(n), 7},  
            controls_labeller("{action_shoot}", BTN_X + 6*(n-1), "C"), 
            controls_setter(BTN_X + 6*(n-1), "C")
        )
        menuitem({"controls_c_p"..tostring(n), 8},  
            controls_labeller("{action_weapon}", BTN_O + 6*(n-1), "C"), 
            controls_setter(BTN_O + 6*(n-1), "C")
        )
    end 

	-- Choose co-op
    menuitem({ "choose_coop", 1 }, "{menu_back}", on_click_callback(function()
        __menu_back()
    end))
    menuitem({"choose_coop", 2}, "{menu_input_mode_split_keyboard}", on_click_callback(function()
        __menu_back()
        if users and users[1] then  users[1].input_type = "k"  end
        if users and users[2] then  users[2].input_type = "k"  end
    end))
    menuitem({"choose_coop", 3}, "p1 {menu_input_mode_keyboard} + p2 {menu_input_mode_gamepad}", on_click_callback(function()
        __menu_back()
        if users and users[1] then  users[1].input_type = "k"  end
        if users and users[2] then  users[2].input_type = "c"  end
    end))
    menuitem({"choose_coop", 4}, "p1 {menu_input_mode_gamepad} + p2 {menu_input_mode_gamepad}", on_click_callback(function()
        _set_menu("connect_gamepad")
        if users and users[1] then  users[1].input_type = "c"  end
        if users and users[2] then  users[2].input_type = "c"  end
    end))

    -- Connect Gamepads
    
    local function connect_gamepad_labeller(player_n)
        return function()
            if users then
                return tostring(users[player_n].joystick)
            end
            return ""
        end
    end
    for n=1, 2 do
        menuitem({"connect_gamepad", n},  
            connect_gamepad_labeller(n), 
            function(bitfield) end
        )
    end
end

local function _click_item()
    if not __current_menu or not __current_menu.items then
        return
    end

    local click_func = __current_menu.items[__current_selection_index].callback
    if not click_func then
        return
    end

    local bitfield =
        bit.lshift(1, BTN_LEFT) * tonum(btn(BTN_LEFT)) +
        bit.lshift(1, BTN_RIGHT) * tonum(btn(BTN_RIGHT))
    if btn(BTN_O) or btn(BTN_X) or btn(BTN_PAUSE) then
        bitfield = bitfield +
            bit.lshift(1, BTN_O) +
            bit.lshift(1, BTN_X) +
            bit.lshift(1, BTN_PAUSE)
    end

    click_func(bitfield)
end

local function _get_menu_line_spacing()
    if __current_menu and __current_menu.override_line_spacing then
        return __current_menu.override_line_spacing
    end
    return (get_lang_metadata().menu_spacing or _default_menu_line_spacing)
end

local function _get_menu_height()
    if not __current_menu then
        return 0
    end

    local h = 0
    for i = 1, #__current_menu.items do
        h = h + BASE_TEXT_HEIGHT
        if i > 1 then
            h = h + _get_menu_line_spacing()
        end
    end
    return h + 2 * _menu_padding
end

local function _update_item_pos()
    local x0 = (__width - __current_menu_width) / 2
    local h = _get_menu_height()
    local y0 = flr(__height / 2 - h / 2)
    local y = y0 + _menu_padding + 1
    
    local itemw = __current_menu_width
    local itemh = BASE_TEXT_HEIGHT + _get_menu_line_spacing()
    for i = 1, #__current_menu.items do
        local item = __current_menu.items[i]
        local str = item.label
        -- local selected = (__current_selection_index == i)

        item.x = x0
        item.y = y
        item.w = __current_menu_width
        item.h = itemh

        item.sel_ax = item.x
        item.sel_ay = item.y-TEXT_Y_PRINT_OFFSET/2
        item.sel_bx = item.x + item.w
        item.sel_by = item.y-TEXT_Y_PRINT_OFFSET/2+ item.h

        y = y + itemh
    end
end

function _update_menu_mouse(dt)
    if not __menu_mouse_enabled then
        return
    end
    if __is_in_input_standby then
        return
    end
    
    local mx, my = stat(32), stat(33)

    if mx ~= __last_mx or my ~= __last_my then
        for i=1, #__current_menu.items do
            local item = __current_menu.items[i]
            if item.sel_ax and item.sel_ax <= mx and mx < item.sel_bx and item.sel_ay <= my and my < item.sel_by then
                __current_selection_index = i
            end
        end    
    end

    __last_mx = mx
    __last_my = my
end

function _update_menus(dt)
    if __current_menu then
        _update_menu_mouse(dt)

        if btnp(BTN_UP) then
            __current_selection_index = mod1(__current_selection_index - 1, #__current_menu.items)
        elseif btnp(BTN_DOWN) then
            __current_selection_index = mod1(__current_selection_index + 1, #__current_menu.items)
        elseif btnp(BTN_O) or btnp(BTN_X) or btnp(BTN_LEFT) or btnp(BTN_RIGHT) then
            if __current_menu.items[__current_selection_index] then
                _click_item()
            end
        end
    end
    
    __current_menu_width = _menu_width
    if __current_menu then
        for item in all(__current_menu.items) do
            item.label = item.label_func() or ""
            local w = get_text_width(tr_text(item.label), __font) + 18
            __current_menu_width = max(__current_menu_width, w)
        end
    end
    
end

function _draw_menus()
    if not __paused or not __current_menu then
        return
    end
    
    _update_item_pos()

    local x0 = (__width - __current_menu_width) / 2

    local h = _get_menu_height()
    local y0 = flr(__height / 2 - h / 2)

    darkrect(x0, y0, __width - x0 - 1, y0 + h - 1)
    rect(x0 + 1, y0 + 1, __width - x0 - 2, y0 + h - 2, 7)

    local y = y0 + _menu_padding + 1

    local itemh = BASE_TEXT_HEIGHT + _get_menu_line_spacing()
    -- for i = 1, #__current_menu.items do
    --     -- Debug
    --     local item = __current_menu.items[i]
    --     rect(item.sel_ax, item.sel_ay, item.sel_bx-1, item.sel_by-1, 8 + i%2) 
    -- end
    for i = 1, #__current_menu.items do
        local item = __current_menu.items[i]
        local str = item.label
        local selected = (__current_selection_index == i)

        if selected then
            print_("▶", item.x + 4 + (selected and 1 or 0), item.y, 7)
        end
        print_(str, item.x + 11 + (selected and 1 or 0), item.y, 7)
        y = y + itemh
    end
end

function _toggle_pause()
    if __paused then
        _unpause()
    else
        _pause()
    end
end

function _pause()
    _set_menu("pause")
end

function _unpause()
    _set_menu()
end

function _set_menu(name, params)
    params = params or {}
    if not name then
        __menu_stack = {}
        __paused = false
        __current_menu_name = nil
        __current_menu = nil

        sfxeffect("lowpass", __old_lowpass_value)

        return
    end
    if not __menus[name] then
        return
    end

    if not params.is_back then
        table.insert(__menu_stack, __current_menu_name)
    end
    __paused = true
    __current_menu_name = name
    __current_menu = __menus[name]

    __current_selection_index = 1

    for i = 1, #__current_menu.items do
        local val = __current_menu.items[i].init()
        __current_menu.items[i].label = val
    end

    -- Music effects
    __old_lowpass_value = __sfxeffects["lowpass"]
    sfxeffect("lowpass", 0.003)

    _pause_all_sources()

    if __current_music then
        __current_music:play()
    end
end

function menuitem(index, label, callback)
    local menu_name = "pause"
    local i = index
    if type(index) == "table" then
        menu_name = index[1]
        i = index[2]
    end
    if not __menus[menu_name] then
        print("CREATE ", menu_name)
        __menus[menu_name] = _new_menu()
    end
    -- assert(__menus[menu_name], "Menu '" .. tostr(menu_name) .. "' doesn't exist")

    if type(i) == "number" then
        table.insert(__menus[menu_name].items, i, _new_menu_item(
            label, callback or function() end
        ))
    elseif __current_menu and __current_menu.items[__current_selection_index] then
        if label then
            __current_menu.items[__current_selection_index].label = label
        end

        if callback then
            __current_menu.items[__current_selection_index].callback = callback
        end
    end
end
