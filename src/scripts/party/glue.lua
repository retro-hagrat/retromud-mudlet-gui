-- party/glue: one row per party member (name plus hp, sp, ep bars) in the party panel, fed by pssa output.
-- With P.setTiles(true) (the prots module) the panel gets a header line on top whose click calls P.onHeader,
-- and each person gets one line with the name, three thin bars whose numbers are in their hover text, and
-- row.strip, a container for protection tiles (PROT-010). P.onChange runs after each redraw.
rmgui = rmgui or {}
rmgui.party = rmgui.party or {}

local P = rmgui.party
local PREFIX = "rmgui.party."
local KEYS = { "hp", "sp", "ep" }
local ELEMENT = "party.gauges"
local function lineHeight() return 100 / P.MAX end -- without tiles: P.MAX equal lines, as before
local function rowCount() return P.MAX end

-- With tiles, in px at full size: the header, then for each person a name and tile line, a gap and a thin bar
-- line (PROT-010). Six people fit in a 175 px panel; a bigger party scales everything down to fit.
-- One line per person: the name, three thin bars and the tiles side by side (PROT-010). Widths in percent.
local TILE = { header = 18, line = 20, bar = 5, after = 2 }
local NAME, BARS = 22, 32 -- the tiles take the rest of the width
local function personPx() return TILE.line + TILE.after end
local function people() return math.max(1, math.min(P.MAX, #(P.last or {}))) end
local function panelPx(c)
    local ok, h = pcall(c.get_height, c)
    return (ok and tonumber(h) and h > 0) and h or nil
end
-- What the built layout depends on; a change rebuilds it.
local function layoutKey(c)
    if not P.tiles then return "plain" end
    return people() .. ":" .. tostring(panelPx(c))
end

local function rgb(c) return ("rgb(%d, %d, %d)"):format(c[1], c[2], c[3]) end

-- The theme's capital city picture (party.png) is the first child, so it sits behind the rows. It is scaled to fill the panel (the art is 7:3, the panel nearly so), not cropped (never lower() it: that goes behind the panel too), centred and not scaled (the art is made large, so a small
-- panel crops it evenly). The button at the bottom left switches it off (settings.ui.partyImage).
local ICON_PX = 14
local function imageOn()
    local u = P.env and P.env.settings and P.env.settings.ui
    return not (type(u) == "table" and u.partyImage == false)
end

local function iconPath(on)
    return ((P.env.homeDir or "") .. "/retromud-gui/chat/" .. (on and "image-on" or "image-off") .. ".png"):gsub("\\", "/")
end

local function drawBackground()
    local on = imageOn()
    if P.bg then
        if on and P.image then
            pcall(P.bg.setStyleSheet, P.bg, ("QLabel{background-color: transparent; border-image: url('%s') 0 0 0 0 stretch stretch;}"):format(P.image))
            pcall(P.bg.show, P.bg)
        else
            pcall(P.bg.hide, P.bg)
        end
    end
    if P.imageBtn then
        local path = iconPath(on)
        local ok, there = pcall(P.env.exists, path)
        if ok and there then
            pcall(P.imageBtn.setStyleSheet, P.imageBtn, ("QLabel{background-color: transparent; border: none; background-image: url('%s'); background-repeat: no-repeat; background-position: center;}"):format(path))
            pcall(P.imageBtn.echo, P.imageBtn, "")
        else
            pcall(P.imageBtn.echo, P.imageBtn, on and "img" or "col", P.textHex, "c")
        end
        pcall(P.imageBtn.setToolTip, P.imageBtn, on and "Party background: picture (click for plain colour)" or "Party background: plain colour (click for picture)")
        pcall(P.imageBtn.raise, P.imageBtn)
    end
end

local function toggleImage()
    local settings = P.env and P.env.settings
    if type(settings) ~= "table" then return end
    settings.ui = type(settings.ui) == "table" and settings.ui or {}
    settings.ui.partyImage = not imageOn()
    if type(P.env.saveSettings) == "function" then pcall(P.env.saveSettings) end
    drawBackground()
end

local function draw()
    local members = P.last or {}
    for i, row in ipairs(P.rows or {}) do
        local m = members[i]
        local widgets = { row.label, row.hp, row.sp, row.ep, row.strip }
        for _, w in ipairs(widgets) do pcall(m and w.show or w.hide, w) end
        if m then
            if P.textHex then row.label:echo(m.name, P.textHex) else row.label:echo(m.name) end
            for _, k in ipairs(KEYS) do
                local nums = ("%d/%d"):format(m[k], m[k .. "Max"])
                row[k]:setValue(math.max(0, math.min(m[k .. "Max"], m[k])), m[k .. "Max"])
                if P.tiles then -- thin bars: the numbers move to the hover text
                    row[k].text:echo("")
                    pcall(row[k].text.setToolTip, row[k].text, k:upper() .. " " .. nums)
                else
                    row[k].text:echo(nums, "black", "c")
                end
            end
        end
    end
    if P.onChange then pcall(P.onChange) end
end

function P.members() return P.last or {} end

local function styleAll()
    for _, row in ipairs(P.rows or {}) do
        for _, k in ipairs(KEYS) do
            local s = P.style and P.style[k]
            if s then pcall(row[k].setStyleSheet, row[k], s[1], s[2], s[3]) end
        end
        if P.labelStyle then pcall(row.label.setStyleSheet, row.label, P.labelStyle) end
    end
    if P.header and P.labelStyle then pcall(P.header.setStyleSheet, P.header, P.labelStyle) end
end

local function destroy()
    for _, row in ipairs(P.rows or {}) do
        for _, w in pairs(row) do pcall(w.delete, w) end
    end
    if P.header then pcall(P.header.delete, P.header) end
    if P.bg then pcall(P.bg.delete, P.bg) end
    if P.imageBtn then pcall(P.imageBtn.delete, P.imageBtn) end
    P.rows, P.container, P.header, P.layout, P.bg, P.imageBtn = nil, nil, nil, nil, nil, nil
end

local function build(env)
    if not (rmgui.layout and rmgui.layout.get) then return end
    local ok, c = pcall(rmgui.layout.get, "party")
    if not ok or not c then return end
    local key = layoutKey(c)
    if P.rows and P.container == c and P.layout == key then return end -- the layout may have been rebuilt
    destroy()
    P.rows, P.container, P.layout = {}, c, key
    local made, err = pcall(function()
        P.bg = Geyser.Label:new({ name = PREFIX .. "bg", x = 0, y = 0, width = "100%", height = "100%" }, c) -- first child: behind the rows
        P.imageBtn = Geyser.Label:new({ name = PREFIX .. "imagebtn", x = "1%", y = "78%", width = ICON_PX, height = ICON_PX }, c)
        pcall(P.imageBtn.setClickCallback, P.imageBtn, toggleImage)
        if not P.tiles then
            local h = lineHeight()
            for i = 1, rowCount() do
                local y = ((i - 1) * h) .. "%"
                local row = {}
                row.label = Geyser.Label:new({ name = PREFIX .. i .. ".name", x = 0, y = y, width = "34%", height = (h - 1) .. "%" }, c)
                for j, k in ipairs(KEYS) do
                    row[k] = Geyser.Gauge:new({
                        name = PREFIX .. i .. "." .. k, x = (35 + (j - 1) * 22) .. "%", y = y, width = "21%", height = (h - 1) .. "%",
                    }, c)
                end
                P.rows[i] = row
            end
            return
        end
        -- tiles: px sizes turned into percent of the panel, or of the space needed when that is more
        local total = TILE.header + people() * personPx()
        local scale = math.max(total, panelPx(c) or total)
        local function pct(px) return (px / scale * 100) .. "%" end
        P.header = Geyser.Label:new({ name = PREFIX .. "header", x = 0, y = 0, width = "100%", height = pct(TILE.header) }, c)
        P.header:echo("Party")
        pcall(P.header.setToolTip, P.header, "click: protection grid")
        P.header:setClickCallback(function() if P.onHeader then pcall(P.onHeader) end end)
        for i = 1, rowCount() do
            local top = TILE.header + (math.min(i, people() + 1) - 1) * personPx() -- rows past the party are hidden
            local barY = top + (TILE.line - TILE.bar) / 2 -- bars centred on the line
            local row = {}
            row.label = Geyser.Label:new({ name = PREFIX .. i .. ".name", x = 0, y = pct(top), width = NAME .. "%", height = pct(TILE.line) }, c)
            for j, k in ipairs(KEYS) do
                row[k] = Geyser.Gauge:new({
                    name = PREFIX .. i .. "." .. k, x = (NAME + (j - 1) * BARS / 3) .. "%", y = pct(barY),
                    width = (BARS / 3 - 1) .. "%", height = pct(TILE.bar),
                }, c)
            end
            row.strip = Geyser.Container:new({ name = PREFIX .. i .. ".strip", x = (NAME + BARS + 1) .. "%", y = pct(top),
                width = (99 - NAME - BARS) .. "%", height = pct(TILE.line) }, c)
            P.rows[i] = row
        end
    end)
    if not made then
        destroy()
        env.say("party gauges failed: " .. tostring(err), "warn")
        return
    end
    pcall(drawBackground)
    styleAll()
    draw()
end

local function onLine(line)
    local done = P.feed(P.parseState, line)
    if not done then return end
    P.last = done -- an empty block (nobody listed) clears the panel
    if P.tiles and P.env and P.container and P.layout ~= layoutKey(P.container) then build(P.env) return end -- party size changed
    pcall(draw)
end

-- Turns the tile lines on or off and rebuilds the rows at once (PROT-010).
function P.setTiles(on)
    on = on == true
    if P.tiles == on then return end
    P.tiles = on
    if P.env then destroy(); build(P.env) end
end

function P.init(env)
    P.teardown(env)
    P.env = env
    P.parseState = {}
    local okT, errT = pcall(rmgui.theme.register, ELEMENT, function(ctx)
        local c = ctx.theme.colors
        P.textHex = ctx.textColor("panel")
        P.image = ctx.image and ctx.image("party")
        P.labelStyle = ("QLabel{background-color: transparent; color: %s; font-size: %dpt;}"):format(
            P.textHex, (ctx.theme.fonts and ctx.theme.fonts.size) or 10)
        P.style = {}
        for _, k in ipairs(KEYS) do
            P.style[k] = {
                ("background-color: %s; border-radius: 2px;"):format(rgb(c[k])),
                ("background-color: %s; border-radius: 2px;"):format(rgb(c.surface)),
                "color: black;",
            }
        end
        styleAll()
        pcall(draw)
        pcall(drawBackground)
    end)
    if not okT then pcall(env.say, "party theme failed: " .. tostring(errT), "warn") end
    local okL, idL = pcall(env.lineTrigger, onLine)
    if okL then P.trigger = idL else pcall(env.say, "party trigger failed: " .. tostring(idL), "warn") end
    local okH, idH = pcall(env.registerEvent, "rmgui.onLayout", function() build(env) end)
    if okH then P.handler = idH else pcall(env.say, "party layout handler failed: " .. tostring(idH), "warn") end
    build(env)
end

function P.teardown(env)
    if P.trigger then pcall(env.killTrigger, P.trigger) end
    if P.handler then pcall(env.killEvent, P.handler) end
    P.trigger, P.handler = nil, nil
    destroy()
    pcall(rmgui.theme.unregister, ELEMENT)
    P.last, P.style, P.textHex, P.labelStyle, P.parseState, P.env = nil, nil, nil, nil, nil, nil
end

rmgui.core.register("party", { init = P.init, teardown = P.teardown })
