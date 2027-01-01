-- maptabs/glue: two tabs in the "map" layout slot: Map (the mapper's pane, adopted by maphost) and Compass
-- (a rose picture, eight compass words, up, down, the exits of the room as text, and a kill button).
-- The points of the rose and the words of the exits of the current room light up. The pictures are made
-- by tools/theme-art/rose.py and sit in <profile>/retromud-gui/rose/<theme>/.
-- Talks to Mudlet only through env. A click sends its command with expandAlias (an alias of that name runs first).
rmgui = rmgui or {}
rmgui.maptabs = rmgui.maptabs or {}

local M = rmgui.maptabs
-- the editor re-runs this file while the old instance is live: stop it (its locals are unreachable later), restart below
local prevEnv = M.env_
if M.teardown then pcall(M.teardown) end

local PREFIX = "rmgui.maptabs."
local STRIP_H = 12 -- percent of the slot: the tab strip
local TABS = { { id = "map", title = "Map" }, { id = "compass", title = "Compass" } }
local DEFAULT_KILL = "kill monster"
-- word, x, y, width, height in percent of the compass area. The rose fills the middle (see fit).
local POINTS = {
    { "north", 33, 0, 34, 10 },
    { "northwest", 0, 11, 26, 11 }, { "northeast", 74, 11, 26, 11 },
    { "west", 0, 33, 26, 11 }, { "east", 74, 33, 26, 11 },
    { "southwest", 0, 53, 26, 11 }, { "southeast", 74, 53, 26, 11 },
    { "south", 33, 65, 34, 10 },
}
local UP, DOWN = { 0, 77, 50, 10 }, { 50, 77, 50, 10 }
local EXITS_BOX, KILL_BOX = { 0, 89, 58, 11 }, { 60, 89, 40, 11 }
local ROSE_W, ROSE_H, ROSE_TOP = 0.48, 0.53, 0.11 -- the rose is a square in that share of the area, from that height
local ROSE_DIRS = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" }
local OVERLAYS = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest", "up", "down" }

local env, ids, ctx, built, active, exits
local strip, tabs, body, panes, cells, kill
local back, rose, plate, lits, exitsText, imageBtn, pic

local function reset()
    env, ids, ctx, built, active, exits = nil, {}, nil, false, "map", {}
    strip, tabs, body, panes, cells, kill = nil, {}, nil, {}, {}, nil
    back, rose, plate, lits, exitsText, imageBtn, pic = nil, nil, nil, {}, nil, nil, nil
end
reset()

local function say(msg, level)
    if env and type(env.say) == "function" then pcall(env.say, msg, level) end
end

local function setting(key)
    local s = env and env.settings
    return type(s) == "table" and s[key] or nil
end

local function killCommand()
    local c = setting("killCommand")
    return (type(c) == "string" and c ~= "") and c or DEFAULT_KILL
end

local function send(cmd)
    if env and type(env.expandAlias) == "function" then pcall(env.expandAlias, cmd) end
end

-- The name of the tab that is shown. maphost reads it so that it does not raise the map over the compass.
function M.active() return built and active or "map" end

-- The container where a tab puts its content, or nil before the layout exists.
function M.slot(id)
    return built and panes[id] or nil
end

local function drawTab(id)
    local l = tabs[id]
    if not l then return end
    local role = id == active and "tabActive" or "tab"
    for _, t in ipairs(TABS) do if t.id == id then
        pcall(function()
            if not ctx then l:echo(t.title, nil, "c") return end
            l:setStyleSheet(ctx.css(role))
            l:echo(t.title, ctx.textColor(role), "c")
        end)
    end end
end

local function rgb(c) return ("rgb(%d,%d,%d)"):format(c[1], c[2], c[3]) end
local function hex(c) return ("#%02x%02x%02x"):format(c[1], c[2], c[3]) end

local function colors()
    local c = ctx and ctx.theme and ctx.theme.colors
    if type(c) == "table" and c.surface and c.surfaceAlt and c.text and c.textMuted and c.accent and c.border then return c end
end

-- a lit word has a bright frame and bright text; a dark one is dim, so that the exits stand out
local function wordStyle(lit)
    local c = colors()
    if not c then return ctx and ctx.css(lit and "button" or "panel"), ctx and ctx.textColor(lit and "button" or "tab") end
    if lit then
        return ("QLabel{background-color: %s; border: 2px solid %s; color: %s; font-weight: bold;}"):format(rgb(c.surfaceAlt), rgb(c.accent), rgb(c.text)), hex(c.text)
    end
    return ("QLabel{background-color: %s; border: 1px solid %s; color: %s;}"):format(rgb(c.surface), rgb(c.border), rgb(c.textMuted)), hex(c.textMuted)
end

local function drawCell(word)
    local l = cells[word]
    if not l then return end
    pcall(function()
        if not ctx then l:echo(word, nil, "c") return end
        local css, col = wordStyle(exits[word])
        l:setStyleSheet(css)
        l:echo(word, col, "c")
    end)
end

local function drawKill()
    if not kill then return end
    pcall(function()
        if not ctx then kill:echo("kill", nil, "c") return end
        local c = colors()
        if not c then
            kill:setStyleSheet(ctx.css("button"))
            kill:echo("kill", ctx.textColor("button"), "c")
            return
        end
        local danger = c.danger or c.accent
        local function mix(a, b, k) return { math.floor(a[1] * (1 - k) + b[1] * k), math.floor(a[2] * (1 - k) + b[2] * k), math.floor(a[3] * (1 - k) + b[3] * k) } end
        -- a solid red fill with a thin frame: a lit word has a dark fill with a bright frame, so the two differ
        kill:setStyleSheet(("QLabel{background-color: %s; border: 1px solid %s; color: %s; font-weight: bold;}"):format(rgb(mix(c.surface, danger, 0.5)), rgb(mix(danger, c.text, 0.3)), rgb(c.text)))
        kill:echo("kill", hex(c.text), "c")
    end)
end

-- the exits of the room as text: two lines when there are many
local function drawExitsText()
    if not exitsText then return end
    local list = {}
    for _, w in ipairs(ROSE_DIRS) do if exits[w] then list[#list + 1] = w end end
    for _, w in ipairs({ "up", "down" }) do if exits[w] then list[#list + 1] = w end end
    -- named exits (guild, enter, out ...) have no word or rose point, but the player must still see them
    local known, extra = { up = true, down = true }, {}
    for _, w in ipairs(ROSE_DIRS) do known[w] = true end
    for w in pairs(exits) do if not known[w] then extra[#extra + 1] = w end end
    table.sort(extra)
    for _, w in ipairs(extra) do list[#list + 1] = w end
    local text
    if #list == 0 then
        text = "exits: none"
    elseif #list <= 3 then
        text = "exits: " .. table.concat(list, ", ")
    else
        local half = math.ceil(#list / 2)
        text = "exits: " .. table.concat(list, ", ", 1, half) .. ",<br>" .. table.concat(list, ", ", half + 1)
    end
    pcall(function()
        local c = colors()
        if c then
            exitsText:setStyleSheet(("QLabel{background-color: %s; border: 1px solid %s; font-size: 8pt;}"):format(rgb(c.surface), rgb(c.border)))
            exitsText:echo(text, hex(c.text), "c")
        else
            exitsText:echo(text, nil, "c")
        end
    end)
end

local function roseDir()
    local home, name = env.homeDir or "", ctx and ctx.name or "wood"
    local function dir(n) return (home .. "/retromud-gui/rose/" .. n):gsub("\\", "/") end
    if type(env.exists) == "function" and not env.exists(dir(name) .. "/plate.png") then name = "wood" end
    return dir(name)
end

local function picture(label, path)
    if label then pcall(label.setStyleSheet, label, ('QLabel{background-color: transparent; border-image: url("%s");}'):format(path)) end
end

local function drawRose()
    if not plate then return end
    local dir = roseDir()
    picture(plate, dir .. "/plate.png")
    for _, w in ipairs(OVERLAYS) do
        picture(lits[w], dir .. "/lit_" .. w .. ".png")
        local l = lits[w]
        if l then pcall(exits[w] and l.show or l.hide, l) end
    end
end

local ICON_PX = 14
local MAX_STRETCH = 1.2 -- the picture is square; the pane may differ from that by this factor
local function imageOn()
    local u = env and env.settings and env.settings.ui
    return not (type(u) == "table" and u.compassImage == false)
end

-- behind the rose: the plain surface colour on `back`, and on top of it `pic`, the theme's landscape (compass.png). The picture is scaled to
-- fill the pane, but it is square and the pane is not: it is never stretched more than MAX_STRETCH, so in a very wide or tall pane it stays
-- a little smaller than the pane and centred (see fit), never cropped.
local function drawBack()
    local c = colors()
    local image = imageOn() and ctx and ctx.image and ctx.image("compass")
    if back and c then pcall(back.setStyleSheet, back, ("QLabel{background-color: %s; border: none;}"):format(rgb(c.surface))) end
    if pic then
        if image then
            pcall(pic.setStyleSheet, pic, ("QLabel{background-color: transparent; border-image: url('%s') 0 0 0 0 stretch stretch;}"):format(image))
            pcall(pic.show, pic)
        else
            pcall(pic.hide, pic)
        end
    end
    if imageBtn then
        local path = ((env.homeDir or "") .. "/retromud-gui/chat/" .. (imageOn() and "image-on" or "image-off") .. ".png"):gsub("\\", "/")
        local ok, there = pcall(env.exists, path)
        if ok and there then
            pcall(imageBtn.setStyleSheet, imageBtn, ("QLabel{background-color: transparent; border: none; background-image: url('%s'); background-repeat: no-repeat; background-position: center;}"):format(path))
            pcall(imageBtn.echo, imageBtn, "")
        else
            pcall(imageBtn.echo, imageBtn, imageOn() and "img" or "col")
        end
        pcall(imageBtn.setToolTip, imageBtn, imageOn() and "Compass background: picture (click for plain colour)" or "Compass background: plain colour (click for picture)")
        pcall(imageBtn.raise, imageBtn)
    end
end

local function toggleImage()
    local s = env and env.settings
    if type(s) ~= "table" then return end
    s.ui = type(s.ui) == "table" and s.ui or {}
    s.ui.compassImage = not imageOn()
    if type(env.saveSettings) == "function" then pcall(env.saveSettings) end
    drawBack()
end

-- the rose is a square in the middle of the compass area; the area can be any size
local function fit()
    local pane = panes.compass
    if not (rose and pane) then return end
    local ok, w, h = pcall(function() return pane:get_width(), pane:get_height() end)
    if not ok or type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return end
    if pic then -- the picture: the whole pane, or as much of it as keeps the stretch within MAX_STRETCH, centred
        local pw, ph = w, h
        if w / h > MAX_STRETCH then pw = math.floor(h * MAX_STRETCH) elseif h / w > MAX_STRETCH then ph = math.floor(w * MAX_STRETCH) end
        pcall(pic.move, pic, math.floor((w - pw) / 2), math.floor((h - ph) / 2))
        pcall(pic.resize, pic, pw, ph)
    end
    local side = math.floor(math.min(w * ROSE_W, h * ROSE_H))
    pcall(rose.move, rose, math.floor((w - side) / 2), math.floor(h * ROSE_TOP))
    pcall(rose.resize, rose, side, side)
end

local function drawAll()
    for _, t in ipairs(TABS) do drawTab(t.id) end
    for word in pairs(cells) do drawCell(word) end
    drawKill()
    drawBack()
    drawRose()
    drawExitsText()
end

function M.show(id)
    if not panes[id] then return false end
    active = id
    for pid, p in pairs(panes) do
        if pid == id then
            pcall(p.show, p)
            pcall(p.raiseAll or p.raise, p)
        else
            pcall(p.hide, p)
        end
    end
    local s = env.settings
    if type(s) == "table" and s.mapTab ~= id then
        s.mapTab = id
        if type(env.saveSettings) == "function" then pcall(env.saveSettings) end
    end
    fit()
    drawAll()
    pcall(env.raise, "rmgui.onMapTab", id) -- maphost puts the map back on top when the Map tab returns
    return true
end

local function newLabel(name, x, y, w, h, parent, onClick)
    local ok, l = pcall(function()
        return Geyser.Label:new({ name = PREFIX .. name, x = x, y = y, width = w, height = h }, parent)
    end)
    if not ok or not l then return nil end
    if onClick then pcall(l.setClickCallback, l, onClick) end
    return l
end

local function buildCompass(pane)
    back = newLabel("back", 0, 0, "100%", "100%", pane)
    pic = newLabel("pic", 0, 0, "100%", "100%", pane)
    rose = Geyser.Container:new({ name = PREFIX .. "rose", x = 0, y = 0, width = 10, height = 10 }, pane)
    plate = newLabel("rose.plate", 0, 0, "100%", "100%", rose)
    for _, w in ipairs(OVERLAYS) do lits[w] = newLabel("rose.lit." .. w, 0, 0, "100%", "100%", rose) end
    for _, p in ipairs(POINTS) do
        local word = p[1]
        cells[word] = newLabel("cell." .. word, p[2] .. "%", p[3] .. "%", p[4] .. "%", p[5] .. "%", pane, function() send(word) end)
    end
    cells.up = newLabel("cell.up", UP[1] .. "%", UP[2] .. "%", UP[3] .. "%", UP[4] .. "%", pane, function() send("up") end)
    cells.down = newLabel("cell.down", DOWN[1] .. "%", DOWN[2] .. "%", DOWN[3] .. "%", DOWN[4] .. "%", pane, function() send("down") end)
    exitsText = newLabel("exits", EXITS_BOX[1] .. "%", EXITS_BOX[2] .. "%", EXITS_BOX[3] .. "%", EXITS_BOX[4] .. "%", pane)
    kill = newLabel("kill", KILL_BOX[1] .. "%", KILL_BOX[2] .. "%", KILL_BOX[3] .. "%", KILL_BOX[4] .. "%", pane, function() send(killCommand()) end)
    if kill then pcall(kill.setToolTip, kill, "sends: " .. killCommand()) end
    imageBtn = newLabel("imagebtn", "1%", "1%", ICON_PX, ICON_PX, pane, toggleImage) -- top left: the bottom left holds the exits
    fit()
end

local function build()
    if built then return end
    local ok, slot = pcall(function() return rmgui.layout.get("map") end)
    if not ok or not slot then return end
    built = true
    local okB, err = pcall(function()
        strip = Geyser.Container:new({ name = PREFIX .. "strip", x = 0, y = 0, width = "100%", height = STRIP_H .. "%" }, slot)
        for i, t in ipairs(TABS) do
            tabs[t.id] = newLabel("tab." .. t.id, ((i - 1) * 100 / #TABS) .. "%", 0, (100 / #TABS) .. "%", "100%", strip,
                function() M.show(t.id) end)
            panes[t.id] = Geyser.Container:new({
                name = PREFIX .. "pane." .. t.id, x = 0, y = STRIP_H .. "%", width = "100%", height = (100 - STRIP_H) .. "%",
            }, slot)
        end
        buildCompass(panes.compass)
    end)
    if not okB then say("map tabs failed: " .. tostring(err), "err") end
    local saved = setting("mapTab")
    M.show(panes[saved] and saved or "map")
    pcall(env.raise, "rmgui.onMapTabs") -- maphost adopts the mapper pane into the Map tab
end

local function onRoom(_, room)
    exits = {}
    if type(room) == "table" and type(room.exits) == "table" then
        for _, e in ipairs(room.exits) do if type(e) == "string" then exits[e:lower()] = true end end
    end
    for word in pairs(cells) do drawCell(word) end
    drawRose()
    drawExitsText()
end

function M.init(e)
    M.teardown()
    env = e
    M.env_ = e
    pcall(rmgui.theme.register, "maptabs.tabs", function(c) ctx = c; drawAll() end)
    local function on(event, fn)
        local ok, id = pcall(env.registerEvent, event, fn)
        if ok and id then ids[#ids + 1] = id end
    end
    on("rmgui.onLayout", function() build() fit() end)
    on("rmap.onRoom", onRoom)
    build()
end

function M.teardown()
    M.env_ = nil
    if env then for _, id in ipairs(ids) do pcall(env.killEvent, id) end end
    -- the map pane is the mapper's: maphost gives it back; only our containers go
    for _, o in pairs(cells) do pcall(o.delete, o) end
    for _, o in pairs(lits) do pcall(o.delete, o) end
    for _, o in ipairs({ plate or false, rose or false, back or false, exitsText or false }) do if o then pcall(o.delete, o) end end
    for _, o in pairs(tabs) do pcall(o.delete, o) end
    if kill then pcall(kill.delete, kill) end
    for _, o in pairs(panes) do pcall(o.delete, o) end
    if strip then pcall(strip.delete, strip) end
    if rmgui.theme and rmgui.theme.unregister then pcall(rmgui.theme.unregister, "maptabs.tabs") end
    reset()
end

if rmgui.core and rmgui.core.register then rmgui.core.register("maptabs", M) end
if prevEnv then pcall(M.init, prevEnv) end
