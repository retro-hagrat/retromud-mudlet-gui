-- prots/glue: protection tiles on the party rows and the grid window, from retromud-qol's read-only interface
-- (doc/spec/protections.md). The only GUI code that refers to rmqol (PROT-005). It reads rmqol.prots only
-- after checking contract 1, every time (PROT-007), and works with qol absent, late or gone (PROT-001..003).
-- env: say, exists, timer, killTimer, registerEvent, killEvent, homeDir, settings, saveSettings.
rmgui = rmgui or {}
rmgui.prots = rmgui.prots or {}
local M = rmgui.prots
local PREFIX = "rmgui.prots."
local ELEMENT = "prots.tiles"

M.clock = M.clock or function() return getEpoch and getEpoch() or os.time() end -- the clock qol uses

local st = {}

local function say(msg, level) if st.env then pcall(st.env.say, msg, level) end end

-- rmqol.prots when it is there with contract 1, else nil and why
local function api()
    local ok, p = pcall(function() return rmqol and rmqol.prots end)
    if not ok or type(p) ~= "table" then return nil, "absent" end
    local okC, c = pcall(function() return p.contract end)
    if not okC or c ~= 1 then return nil, "contract" end
    return p
end

local function call(p, fn, ...)
    local ok, res = pcall(function(...) return p[fn](...) end, ...)
    if ok then return res end
end

local function rgb(c) return c and ("rgb(%.0f, %.0f, %.0f)"):format(c[1], c[2], c[3]) or "transparent" end

local WHITE = { 255, 255, 255 }

-- the dim background for missing, overdue and "+N" tiles: surface, unless the white icons and text cannot
-- be seen on it (a light theme), then the darker of textMuted and border
local function dimBg(c)
    local T = rmgui.theme
    if not (c.surface and T and T.contrast) or T.contrast(c.surface, WHITE) >= 3 then return c.surface end
    local a, b = c.textMuted, c.border
    if not (a and b) then return a or b or c.surface end
    return T.contrast(a, WHITE) >= T.contrast(b, WHITE) and a or b
end

local function style(role)
    local c = st.colors or {}
    if role == "danger" then
        return ("background-color: %s; border: 2px solid %s; color: white;"):format(rgb(dimBg(c)), rgb(c.danger))
    end
    local col = role == "surface" and dimBg(c) or c[role] or (role == "debuff" and c.danger) or nil -- older themes have no debuff colour
    return ("background-color: %s; color: white;"):format(rgb(col))
end

local function icon(id)
    local cached = st.icons[id]
    if cached ~= nil then return cached or nil end
    local path = ((st.env.homeDir or "") .. "/retromud-gui/prots/" .. id .. ".png"):gsub("\\", "/")
    local ok, there = pcall(st.env.exists, path)
    st.icons[id] = ok and there and path or false
    return st.icons[id] or nil
end

local function killTicker()
    if st.ticker then pcall(st.env.killTimer, st.ticker) end
    st.ticker = nil
end

local redrawAll

local function wantTicker(on)
    if not on then killTicker() return end
    if st.ticker then return end
    local ok, id = pcall(st.env.timer, 1, function() st.ticker = nil; redrawAll() end)
    if ok then st.ticker = id end
end

-- who to ask qol for: "self" for the player's row (PROT-017), else the name. The third value is true while
-- qol does not know the player's name (me() nil, or a contract-1 qol without me()), so no row can be told
-- to be the player's.
local function whoFor(p, name)
    local me = call(p, "me")
    if type(me) == "string" and me:lower() == name:lower() then return "self", true end
    return name, false, type(me) ~= "string"
end

-- the records to show for a member, or nil for no tiles: while the name is unknown, a row with no
-- records may be the player's (kept under self), so it shows nothing rather than false 'not on'
-- (PROT-017; spec section 8, decision 5)
local function recsFor(p, name)
    local who, isSelf, unknown = whoFor(p, name)
    local recs = call(p, "get", who) or {}
    if unknown and next(recs) == nil then return nil end
    return recs, isSelf
end

local function drawStrip(i, p, now)
    local P = rmgui.party
    local row = P.rows and P.rows[i]
    local m = P.members()[i]
    local s = st.strips[i]
    if s and (not row or s.strip ~= row.strip) then -- the party rebuilt its rows
        for _, l in ipairs(s.labels) do pcall(l.delete, l) end
        s = nil
    end
    if not row or not row.strip then st.strips[i] = nil return false end
    s = s or { strip = row.strip, labels = {} }
    st.strips[i] = s
    local tiles, ticking, recsOf, isSelfOf = {}, false, nil, nil
    if m then
        local recs, isSelf = recsFor(p, m.name)
        recsOf, isSelfOf = recs, isSelf
        local okW, w = pcall(row.strip.get_width, row.strip)
        local okH, h = pcall(row.strip.get_height, row.strip)
        local size, slots = M.fit(okW and w or 0, okH and h or 0)
        s.size = size
        if recs then tiles, ticking = M.strip(recs, st.defs, st.watch, now, slots, isSelf) end
    end
    for k, t in ipairs(tiles) do
        local l = s.labels[k]
        if not l then
            l = Geyser.Label:new({ name = PREFIX .. i .. "." .. k, x = 0, y = 0, width = 16, height = 16 }, row.strip)
            s.labels[k] = l
            -- the time left is worked out on hover, as nothing redraws an 'on' tile while it counts down (PROT-015)
            pcall(l.setOnEnter, l, function()
                local h = l.hover
                if h then pcall(l.setToolTip, l, M.tile(h.id, h.rec, st.defs, M.clock(), h.isSelf).tip) end
            end)
        end
        l.hover = not t.count and { id = t.id, rec = recsOf[t.id], isSelf = isSelfOf } or nil
        pcall(l.move, l, (k - 1) * s.size, 0)
        pcall(l.resize, l, s.size - 2, s.size - 2)
        local img = not t.count and icon(t.id)
        pcall(l.setStyleSheet, l, "QLabel{font-weight: bold; " .. style(t.role)
            .. (img and (' image: url("%s");'):format(img) or "") .. "}")
        pcall(l.echo, l, t.text or (not img and (t.code or "")) or "", "#ffffff", "c") -- else Geyser wraps it in fgColor
        pcall(l.setToolTip, l, t.tip)
        pcall(l.show, l)
    end
    for k = #tiles + 1, #s.labels do pcall(s.labels[k].hide, s.labels[k]) end
    s.ticking = ticking
    return ticking
end

local function drawGrid(p, now)
    if not st.gridText then return false end
    if st.grid.hidden or st.grid.auto_hidden then return false end -- closed with its own X: no ticking
    local people = {}
    for _, m in ipairs(rmgui.party.members()) do
        local recs, isSelf = recsFor(p, m.name)
        people[#people + 1] = { name = m.name, recs = recs or {}, isSelf = isSelf } -- one row per person (PROT-020)
    end
    local lines, timed = M.grid(people, st.defs, st.watch, now)
    local c = st.colors or {}
    local bg, fg = c.surface or { 0, 0, 0 }, c.text or { 192, 192, 192 }
    -- every redraw, so a theme change repaints an open grid
    pcall(st.gridText.setColor, st.gridText, bg[1], bg[2], bg[3], 255)
    pcall(st.gridText.clear, st.gridText)
    pcall(decho, st.gridText.name, ("<%.0f,%.0f,%.0f:%.0f,%.0f,%.0f>"):format(fg[1], fg[2], fg[3], bg[1], bg[2], bg[3])
        .. table.concat(lines, "\n") .. "\n")
    return timed
end

local deactivate

-- Redraw every strip (and the grid); keeps the 1 s ticker only while something shows seconds (PROT-040).
function redrawAll()
    if not st.active then return end
    local p = api()
    if not p then deactivate() return end
    local now, ticking = M.clock(), false
    for i = 1, rmgui.party.MAX do
        if drawStrip(i, p, now) then ticking = true end
    end
    if drawGrid(p, now) then ticking = true end
    wantTicker(ticking)
end

local function readLists(p)
    st.defs = call(p, "defs") or {}
    local w = call(p, "watch")
    st.watch = type(w) == "table" and w or {}
end

local function toggleGrid()
    if st.grid then
        -- a grid hidden by its X (back after lock/unlock) counts as closed: this click opens a new one
        local wasOpen = not (st.grid.hidden or st.grid.auto_hidden)
        pcall(st.grid.delete, st.grid)
        st.grid, st.gridText = nil, nil
        if wasOpen then redrawAll() return end
    end
    local ok, err = pcall(function()
        st.grid = Adjustable.Container:new({
            name = PREFIX .. "grid", x = "25%", y = "20%", width = 640, height = 300,
            titleText = "Protections", autoSave = false, autoLoad = false,
        })
        for _, part in ipairs({ "minimizeLabel", "exitLabel" }) do
            local l = st.grid[part]
            if l then pcall(l.hide, l) end -- X only hides the window; the party header is the one close (PROT-040)
        end
        st.gridText = Geyser.MiniConsole:new({ name = PREFIX .. "grid.text", x = 0, y = 0, width = "100%", height = "100%" },
            st.grid.Inside or st.grid)
        pcall(st.gridText.setFontSize, st.gridText, 9)
    end)
    if not ok then
        if st.grid then pcall(st.grid.delete, st.grid) end
        st.grid, st.gridText = nil, nil
        say("protection grid failed: " .. tostring(err), "warn")
        return
    end
    redrawAll()
end

function deactivate()
    killTicker()
    if st.grid then pcall(st.grid.delete, st.grid) end
    st.grid, st.gridText = nil, nil
    for _, s in pairs(st.strips or {}) do
        for _, l in ipairs(s.labels) do pcall(l.delete, l) end
    end
    st.strips, st.active = {}, false
    local P = rmgui.party
    if P then
        P.onChange, P.onHeader = nil, nil
        if P.setTiles then pcall(P.setTiles, false) end
    end
end

-- Show the tiles when qol is there with contract 1 (PROT-007): one message for another contract.
local function check()
    local p, why = api()
    if not p then
        if why == "contract" and not st.warned then
            st.warned = true
            say("protection tiles need retromud-qol contract 1", "warn")
        end
        if st.active then deactivate() end
        return
    end
    readLists(p)
    if not st.active then
        local P = rmgui.party
        if not (P and P.setTiles and P.members) then return end
        st.active, st.strips = true, {}
        P.onChange, P.onHeader = redrawAll, toggleGrid
        pcall(P.setTiles, true)
    end
    redrawAll()
end

local function onProt(_, who)
    if not st.active then return end
    local p = api()
    if not p then deactivate() return end
    local now, low = M.clock(), tostring(who):lower()
    for i, m in ipairs(rmgui.party.members()) do
        if whoFor(p, m.name):lower() == low then drawStrip(i, p, now) end
    end
    local ticking = drawGrid(p, now)
    for _, s in pairs(st.strips) do ticking = ticking or s.ticking end
    wantTicker(ticking)
end

local function stop()
    for _, id in ipairs(st.handlers or {}) do pcall(st.env.killEvent, id) end
    st.handlers = {}
    deactivate()
end

local function start()
    stop()
    local function on(event, fn)
        local ok, id = pcall(st.env.registerEvent, event, fn)
        if ok then st.handlers[#st.handlers + 1] = id else say("prots handler failed: " .. tostring(id), "warn") end
    end
    on("rmqol.onProtsReady", check)
    on("rmqol.onProtsGone", function() if st.active then deactivate() end end)
    on("rmqol.onProt", onProt)
    on("rmqol.onProtWatch", check)
    on("rmgui.onLayout", function() if st.active then redrawAll() end end)
    check()
end

local function tilesOn()
    local s = type(st.env.settings) == "table" and st.env.settings.prots
    return type(s) ~= "table" or s.tiles ~= false
end

-- `rgui tiles on|off` (PROT-051). Returns ok, wantSave like the other rgui commands.
function M.command(argString, env, settings)
    local arg = tostring(argString or ""):match("^%s*(.-)%s*$"):lower()
    local function out(msg, level) if type(env) == "table" then pcall(env.say, msg, level) end end
    if arg ~= "on" and arg ~= "off" then
        out("usage: rgui tiles on|off (now " .. ((st.env and tilesOn()) and "on" or "off") .. ")")
        return false, false
    end
    if type(settings) == "table" then
        settings.prots = type(settings.prots) == "table" and settings.prots or {}
        settings.prots.tiles = arg == "on"
    end
    if st.env then
        if arg == "on" then start() else stop() end
    end
    out("protection tiles " .. arg .. (arg == "on" and not api() and " (shown when retromud-qol runs)" or ""), "ok")
    return true, type(settings) == "table"
end

function M.init(env)
    M.teardown()
    st = { env = env, handlers = {}, strips = {}, icons = {} }
    -- the theme callback only keeps colours; it adds no element and no Mudlet handler
    pcall(rmgui.theme.register, ELEMENT, function(ctx)
        st.colors = ctx.theme.colors
        if st.active then redrawAll() end
    end)
    if tilesOn() then start() end
end

function M.teardown()
    if st.env then stop() end
    pcall(rmgui.theme.unregister, ELEMENT)
    st = {}
end

M.state = function() return st end -- for tests

rmgui.core.register("prots", { init = M.init, teardown = M.teardown })
