-- chat/glue: the chat panel. A tab strip of labels and one MiniConsole per tab inside layout slot "chat".
-- Lines are copied from the game window (coloured) into the consoles. See doc/spec/chat.md.
rmgui = rmgui or {}
rmgui.chat = rmgui.chat or {}
local C = rmgui.chat

local NAME = "rmgui.chat"
local STRIP_PX = 80 -- the tab strip is two rows of 40 px tabs (the button height): one row of seven was too narrow for the art

local FONT_MIN, FONT_MAX, FONT_DEFAULT = 6, 24, 10

-- state lives on C so that a re-run of this file (the player saves it in the editor) still sees and tears down the old objects
C.state = C.state or {}
local S = C.state

-- The strip height in percent of the slot, so it follows a resize of the slot.
-- shortcut: Geyser has no "100% minus 32 px" size, so the percent is recalculated on each layout event.
local function stripPct()
    local ok, h = pcall(function() return S.slot:get_height() end)
    if not ok or type(h) ~= "number" or h <= 0 then return 7 end
    return math.min(30, math.max(2, STRIP_PX * 100 / h))
end

-- A slot that was never laid out (compact from the start) is a few pixels wide. Auto wrap would then put one
-- letter on each line for good, so wrap at a fixed width that fits the narrowest column until there is a real one.
local MIN_SLOT_PX, FALLBACK_WRAP = 100, 32
local function setWrapping(c)
    local ok, w = pcall(function() return S.slot:get_width() end)
    if ok and type(w) == "number" and w < MIN_SLOT_PX then
        pcall(c.disableAutoWrap, c)
        pcall(c.setWrap, c, FALLBACK_WRAP)
    else
        pcall(c.enableAutoWrap, c)
    end
end

local function refit() -- the slot may have a new size after a layout change
    if not S.built or not S.strip then return end
    local pct = stripPct()
    pcall(S.strip.resize, S.strip, "100%", pct .. "%")
    for _, c in pairs(S.consoles or {}) do
        setWrapping(c)
        pcall(c.move, c, 0, pct .. "%")
        pcall(c.resize, c, "100%", (100 - pct) .. "%")
    end
end

local function fontSize()
    local f = S.env and S.env.settings and S.env.settings.chat and S.env.settings.chat.fontSize
    if type(f) ~= "number" or f ~= math.floor(f) then return FONT_DEFAULT end
    return math.max(FONT_MIN, math.min(FONT_MAX, f))
end

local function reset(new)
    for k in pairs(S) do S[k] = nil end
    for k, v in pairs(new or {}) do S[k] = v end
end

local function say(msg, level)
    if S.env and type(S.env.say) == "function" then pcall(S.env.say, msg, level) end
end

local function tabDef(id)
    for _, t in ipairs(C.TABS) do if t.id == id then return t end end
end

local function title(id)
    local n = S.unread[id] or 0
    local t = tabDef(id).title
    return n > 0 and ("%s %d"):format(t, n) or t -- no brackets: a tab has about 50 px for its text
end

-- A tab is an image label with a transparent text label over its whole area. The image has 12 px
-- borders, which left only about 27 px for the text and cut the names (seen in a live Mudlet).
local function drawTab(id)
    local label, txt = S.tabs[id], S.tabText and S.tabText[id]
    if not label then return end
    local role = id == S.active and "tabActive" or "tab"
    if S.ctx then pcall(label.setStyleSheet, label, S.ctx.css(role)) end
    local target = txt or label
    if txt and S.ctx then
        local size = tonumber(S.ctx.theme and S.ctx.theme.fonts and S.ctx.theme.fonts.sizeSmall) or 9
        pcall(txt.setStyleSheet, txt, ("QLabel{background-color: transparent; color: %s; font-size: %dpt;}"):format(S.ctx.textColor(role), size))
    end
    pcall(target.echo, target, title(id), S.ctx and S.ctx.textColor(role) or nil, "c") -- centred in the tab
end

local function layoutTabs()
    local cols = math.ceil(#S.order / 2)
    for i, id in ipairs(S.order) do
        local l = S.tabs[id]
        pcall(l.move, l, ("%.4f%%"):format(((i - 1) % cols) * 100 / cols), ("%.4f%%"):format(math.floor((i - 1) / cols) * 50))
        pcall(l.resize, l, ("%.4f%%"):format(100 / cols), "50%")
    end
end

-- The console background is the theme's `chat` picture (chat.png), scaled to fill the panel, when the theme has one; else the plain surface
-- colour. The panel is a little narrower than the art is, so the picture is squeezed slightly sideways, never cropped to a blurry middle slice.
-- The colour stays under the picture. Text with a background of its own (chat highlights) keeps it; text on the default background
-- shows the picture. The bottom left button (settings.chat.image) switches the picture off: the plain colour then.
local function imageOn()
    local c = S.env and S.env.settings and S.env.settings.chat
    return not (type(c) == "table" and c.image == false)
end

local function paintConsole(c)
    local s = S.ctx and S.ctx.theme.colors.surface
    if s then pcall(c.setColor, c, s[1], s[2], s[3]) end
    local image = imageOn() and S.ctx and S.ctx.image and S.ctx.image("chat")
    if image and type(setBackgroundImage) == "function" then
        pcall(setBackgroundImage, c.name, image, 1) -- mode 1: scaled to fill the panel (the art is 2:3, the panel about 3:5: a slight squeeze)
    elseif type(resetBackgroundImage) == "function" then
        pcall(resetBackgroundImage, c.name)
    end
end

-- the two font buttons float over the bottom right corner of the consoles
local function drawFontButtons()
    for _, b in ipairs(S.fontBtns or {}) do
        if S.ctx then
            -- plain text, no art or border: the button image looked like a second tab
            local hex = S.ctx.textColor("panel")
            pcall(b.setStyleSheet, b, ("QLabel{background-color: transparent; border: none; color: %s; font-size: 16pt; font-weight: bold;}"):format(hex))
            pcall(b.echo, b, b.rmText, hex, "c")
        else
            pcall(b.echo, b, b.rmText)
        end
        pcall(b.raise, b)
    end
end

local function changeFont(delta)
    local settings = S.env.settings
    local size = math.max(FONT_MIN, math.min(FONT_MAX, fontSize() + delta))
    if type(settings) == "table" then
        settings.chat = type(settings.chat) == "table" and settings.chat or {}
        settings.chat.fontSize = size
        if type(S.env.saveSettings) == "function" then pcall(S.env.saveSettings) end
    end
    for _, c in pairs(S.consoles) do pcall(c.setFontSize, c, size) end
end

local function addFontButtons()
    S.fontBtns = {}
    for i, def in ipairs({ { "-", -1 }, { "+", 1 } }) do
        local b = Geyser.Label:new({ name = NAME .. ".font." .. i, x = (86 + (i - 1) * 7) .. "%", y = "94%", width = "6.5%", height = "4.5%" }, S.slot)
        b.rmText = def[1]
        pcall(b.setClickCallback, b, function() changeFont(def[2]) end)
        S.objs[#S.objs + 1] = b
        S.fontBtns[i] = b
    end
    drawFontButtons()
end

local function drawImageButton()
    local b = S.imageBtn
    if not b then return end
    local on = imageOn()
    -- game-icons art: mountains = the picture is on, paint bucket = plain colour. Text is the fallback if the file is missing.
    local path = ((S.env.homeDir or "") .. "/retromud-gui/chat/" .. (on and "image-on" or "image-off") .. ".png"):gsub("\\", "/")
    local okx, there = pcall(S.env.exists, path)
    if okx and there then
        pcall(b.setStyleSheet, b, ("QLabel{background-color: transparent; border: none; background-image: url('%s'); background-repeat: no-repeat; background-position: center;}"):format(path))
        pcall(b.echo, b, "")
    else
        local hex = S.ctx and S.ctx.textColor("panel")
        pcall(b.echo, b, on and "img" or "col", hex, "c")
    end
    pcall(b.setToolTip, b, on and "Chat background: picture (click for plain colour)" or "Chat background: plain colour (click for picture)")
    pcall(b.raise, b)
end

local function toggleImage()
    local settings = S.env and S.env.settings
    if type(settings) ~= "table" then return end
    settings.chat = type(settings.chat) == "table" and settings.chat or {}
    settings.chat.image = not imageOn()
    if type(S.env.saveSettings) == "function" then pcall(S.env.saveSettings) end
    for _, c in pairs(S.consoles) do paintConsole(c) end
    drawImageButton()
end

local function addImageButton()
    local b = Geyser.Label:new({ name = NAME .. ".imagebtn", x = "1%", y = "94%", width = 14, height = 14 }, S.slot)
    pcall(b.setClickCallback, b, toggleImage)
    S.objs[#S.objs + 1] = b
    S.imageBtn = b
    drawImageButton()
end

local function activate(id)
    if not S.tabs[id] then return end
    S.active = id
    S.unread[id] = 0
    for tid, c in pairs(S.consoles) do
        if tid == id then c:show() else c:hide() end
    end
    for tid in pairs(S.tabs) do drawTab(tid) end
end

local function addTab(id)
    local def = tabDef(id)
    local label = Geyser.Label:new({ name = NAME .. ".tab." .. id, x = 0, y = 0, width = "10%", height = "100%" }, S.strip)
    S.objs[#S.objs + 1] = label
    S.tabs[id] = label
    S.tabText = S.tabText or {}
    local txt = Geyser.Label:new({ name = NAME .. ".tab." .. id .. ".text", x = 0, y = 0, width = "100%", height = "100%" }, label)
    S.objs[#S.objs + 1] = txt
    S.tabText[id] = txt
    pcall(txt.setClickCallback, txt, function() pcall(activate, id) end)
    S.order[#S.order + 1] = id
    label:setClickCallback(function() pcall(activate, id) end)
    local pct = stripPct()
    local c = Geyser.MiniConsole:new({ name = NAME .. ".console." .. id, x = 0, y = pct .. "%",
        width = "100%", height = (100 - pct) .. "%" }, S.slot)
    S.objs[#S.objs + 1] = c
    S.consoles[id] = c
    pcall(c.setFontSize, c, fontSize())
    setWrapping(c)
    local max = S.env.settings and S.env.settings.chat and S.env.settings.chat.maxLines
    if type(max) ~= "number" or max < 1 or max ~= math.floor(max) or max > 1000000 then max = 2000 end -- Lua 5.1: no math.tointeger
    -- shortcut: batch size 1 is a guess for the real call, check in a live profile
    pcall(c.setBufferSize, c, max, 1)
    paintConsole(c)
    c:hide()
    S.unread[id] = 0
    layoutTabs()
    drawTab(id)
    if def.id == S.active then c:show() end
    drawFontButtons() -- a new console stacks above the buttons: raise them again
    drawImageButton()
end

local function destroyObjects()
    for i = #S.objs, 1, -1 do pcall(S.objs[i].delete, S.objs[i]) end
    S.objs, S.tabs, S.tabText, S.consoles, S.order, S.unread, S.open = {}, {}, {}, {}, {}, {}, {}
    S.strip, S.built, S.fontBtns, S.imageBtn = nil, false, nil, nil
end

local function build()
    if S.built or not S.env then return end
    local ok, slot = pcall(function() return rmgui.layout and rmgui.layout.get("chat") end)
    if not ok or not slot then return end
    S.slot = slot
    S.built = true
    local ok2, err = pcall(function()
        S.strip = Geyser.Container:new({ name = NAME .. ".strip", x = 0, y = 0, width = "100%", height = stripPct() .. "%" }, slot)
        S.objs[#S.objs + 1] = S.strip
        for _, t in ipairs(C.TABS) do if not t.lazy then addTab(t.id) end end
        activate("all")
        addFontButtons()
        addImageButton()
    end)
    if not ok2 then
        say("chat panel failed: " .. tostring(err), "err")
        destroyObjects()
    end
end

local function keep(group)
    local km = S.env.settings and S.env.settings.chat and S.env.settings.chat.keepInMain
    return not (type(km) == "table" and km[group] == false)
end

-- Drop the indent of a wrapped line: the colour tags that copy2decho puts first stay, the spaces after them go.
local function lstrip(dec)
    local pre = ""
    while true do
        local tag = dec:match("^<%d+,%d+,%d+:%d+,%d+,%d+>") or dec:match("^<r>")
        if not tag then break end
        pre, dec = pre .. tag, dec:sub(#tag + 1)
    end
    return pre .. (dec:gsub("^%s+", ""))
end

-- append the current coloured game line to the tabs of msg
-- shortcut: the line is written with decho, which also reads a literal <b>, <i>, <r> or <R,G,B> in the text as a
-- colour tag; upgrade when a chat line with such text matters.
local function route(msg, first)
    if not S.built then return end
    local tabs = C.tabsFor(msg)
    for _, id in ipairs(tabs) do
        if id == "wizard" and not S.tabs.wizard then pcall(addTab, "wizard") end
    end
    pcall(selectCurrentLine)
    local okD, dec = false, nil
    if type(copy2decho) == "function" and type(decho) == "function" then okD, dec = pcall(copy2decho) end
    if not okD or type(dec) ~= "string" then dec = nil; pcall(copy) end
    for _, id in ipairs(tabs) do
        local c = S.consoles[id]
        if c then
            if dec then
                -- a line stays open until the next message starts, so the wrapped rest of a message joins it with one space
                S.open = S.open or {}
                if first then
                    if S.open[id] then pcall(c.echo, c, "\n") end
                    local p = C.prefixFor(msg, id)
                    if p ~= "" then pcall(c.echo, c, p) end
                    S.open[id] = true
                else
                    pcall(c.echo, c, " ")
                end
                pcall(decho, NAME .. ".console." .. id, first and dec or lstrip(dec))
            else
                if first then
                    local p = C.prefixFor(msg, id)
                    if p ~= "" then pcall(c.echo, c, p) end
                end
                pcall(appendBuffer, NAME .. ".console." .. id)
            end
            if id ~= S.active then
                S.unread[id] = S.unread[id] + 1
                drawTab(id)
            end
        end
    end
    if not keep(msg.group) then pcall(deleteLine) end
end

local function onLine(line)
    local e = S.engine
    if not e then return end
    local done = e:feed(line, S.env.isPrompt())
    local p = e.pending
    if p and p ~= S.cur then
        S.cur, S.seen = p, #p.lines
        route(p, true)
    elseif p and #p.lines > S.seen then
        S.seen = #p.lines
        route(p, false)
    elseif not p then
        S.cur = nil
    end
    if done then S.env.raise("rmgui.onChat", done.channel, done.group, done.speaker, done.rank, done.text) end
end

local function applyTheme(ctx)
    S.ctx = ctx
    for id in pairs(S.tabs) do drawTab(id) end
    for _, c in pairs(S.consoles) do paintConsole(c) end
    drawFontButtons()
end

local function teardown(env)
    env = env or S.env
    if env then
        if S.trigger then pcall(env.killTrigger, S.trigger) end
        if S.handler then pcall(env.killEvent, S.handler) end
    end
    if rmgui.theme and rmgui.theme.unregister then pcall(rmgui.theme.unregister, "chat.tabs") end
    if S.objs then destroyObjects() end
    reset()
end

local function init(env)
    teardown(env) -- a second init must not leave duplicates
    reset({ env = env, objs = {}, tabs = {}, consoles = {}, order = {}, unread = {}, active = "all" })
    local ok, err = pcall(function()
        S.engine = C.newEngine()
        rmgui.theme.register("chat.tabs", applyTheme)
        S.handler = env.registerEvent("rmgui.onLayout", function() build(); refit() end)
        build()
        S.trigger = env.lineTrigger(onLine)
    end)
    if not ok then say("chat failed to start: " .. tostring(err), "err") end
end

C.glue = { init = init, teardown = teardown }
rmgui.core.register("chat", C.glue)
