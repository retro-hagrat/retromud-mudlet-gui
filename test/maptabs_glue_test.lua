-- Tests for src/scripts/maptabs/glue.lua and its link to maphost. Run from the repo root: lua test/maptabs_glue_test.lua
local root = (arg[0]:match("^(.*)/test/[^/]*$")) or "."
local F = dofile(root .. "/test/fake_mudlet.lua")

local fails, count = 0, 0
local function eq(got, want, label)
    count = count + 1
    if got ~= want then
        fails = fails + 1
        print(("FAIL %s\n   got:  %s\n   want: %s"):format(label, tostring(got), tostring(want)))
    end
end

local elements, slot, saved, sent
local function world(settings)
    F.reset()
    rmgui, rmap = nil, nil
    elements, saved, sent = {}, 0, {}
    dofile(root .. "/src/scripts/core/lifecycle.lua")
    dofile(root .. "/src/scripts/core/env.lua")
    rmgui.theme = {
        register = function(n, fn) elements[n] = fn return true end,
        unregister = function(n) elements[n] = nil return true end,
    }
    slot = Geyser.Container:new({ name = "slot" })
    rmgui.layout = { get = function(s) if s == "map" then return slot end end }
    Geyser.windowList = F.objects
    dofile(root .. "/src/scripts/maptabs/glue.lua")
    local env = rmgui.core.makeEnv()
    env.say = function() end
    env.settings = settings or { mapTab = "map" }
    env.saveSettings = function() saved = saved + 1 end
    env.expandAlias = function(t) sent[#sent + 1] = t end
    return env
end
local function O(n) return F.objects["rmgui.maptabs." .. n] end
local function theme()
    local c = { surface = { 1, 1, 1 }, surfaceAlt = { 2, 2, 2 }, text = { 255, 255, 255 }, textMuted = { 9, 9, 9 },
        accent = { 200, 0, 0 }, border = { 5, 5, 5 }, danger = { 250, 0, 0 } }
    elements["maptabs.tabs"]({ name = "crypt", theme = { colors = c },
        css = function(r) return "css-" .. r end, textColor = function(r) return "col-" .. r end })
end

local env = world()
rmgui.maptabs.init(env)
eq(O("tab.map") ~= nil and O("tab.compass") ~= nil, true, "both tabs exist")
eq(rmgui.maptabs.active(), "map", "map tab first")
eq(O("pane.map").hidden, false, "map pane shown")
eq(O("pane.compass").hidden, true, "compass pane hidden")
eq(rmgui.maptabs.slot("map"), O("pane.map"), "slot for maphost")

-- the compass has all eight words, up, down, kill
for _, w in ipairs({ "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest", "up", "down" }) do
    eq(O("cell." .. w) ~= nil, true, "cell " .. w)
end
eq(O("kill") ~= nil, true, "kill button")
eq(O("cell.north").parent, O("pane.compass"), "cell in compass pane")

-- switching tabs
O("tab.compass"):fireClick()
eq(rmgui.maptabs.active(), "compass", "compass active")
eq(O("pane.compass").hidden, false, "compass shown")
eq(O("pane.map").hidden, true, "map hidden")
eq(env.settings.mapTab, "compass", "tab saved in settings")
eq(saved, 1, "settings written once")
O("tab.compass"):fireClick()
eq(saved, 1, "same tab: no second write")

-- exits light the words
theme()
local function lit(w) return (O("cell." .. w).styleSheet or ""):find("2px solid rgb(200,0,0)", 1, true) ~= nil end
eq(lit("north"), false, "no exits: dim")
eq(O("cell.north").textColor, "#090909", "dim text is muted")
eq(O("rose.lit.north").hidden, true, "no exits: rose point off")
eq(O("exits").text, "exits: none", "exits text: none")
F.fire("rmap.onRoom", { name = "x", exits = { "North", "southeast" } })
eq(lit("north"), true, "north lit")
eq(lit("southeast"), true, "southeast lit")
eq(O("cell.north").textColor, "#ffffff", "lit text is bright")
eq(lit("west"), false, "west dim")
eq(O("rose.lit.north").hidden, false, "north point of the rose lit")
eq(O("rose.lit.southeast").hidden, false, "southeast point lit")
eq(O("rose.lit.west").hidden, true, "west point off")
eq(O("exits").text, "exits: north, southeast", "exits text lists them")
F.fire("rmap.onRoom", { name = "y", exits = {} })
eq(lit("north"), false, "north dim again")
eq(O("rose.lit.north").hidden, true, "north point off again")
F.fire("rmap.onRoom", "garbage")
F.fire("rmap.onRoom", { exits = { 5, "up" } })
eq(lit("up"), true, "up lit, number ignored")
eq(O("exits").text, "exits: up", "up in the text")
eq(O("rose.lit.up").hidden, false, "up marker lit")
eq(O("rose.lit.down").hidden, true, "down marker off")
eq((O("kill").styleSheet or ""):find("border: 1px", 1, true) ~= nil, true, "kill: thin frame, unlike a lit word")
F.fire("rmap.onRoom", { exits = { "north", "east", "south", "west", "up" } })
eq(O("exits").text, "exits: north, east, south,<br>west, up", "many exits: two lines")
F.fire("rmap.onRoom", { exits = { "Guild" } })
eq(O("exits").text, "exits: guild", "a named exit alone is listed")
eq(O("rose.lit.north").hidden, true, "a named exit lights no rose point")
F.fire("rmap.onRoom", { exits = { "north", "out", "enter", "down" } })
eq(O("exits").text, "exits: north, down,<br>enter, out", "named exits after the directions, sorted")
F.fire("rmap.onRoom", { exits = { "north", "east", "south", "west", "up" } })
eq((O("rose.plate").styleSheet or ""):find("/retromud-gui/rose/wood/plate.png", 1, true) ~= nil, true, "no picture for the theme: wood pictures")
F.files[F.home .. "/retromud-gui/rose/crypt/plate.png"] = "x"
theme()
eq((O("rose.plate").styleSheet or ""):find("/retromud-gui/rose/crypt/plate.png", 1, true) ~= nil, true, "theme pictures used when present")
eq(O("rose").width, O("rose").height, "rose is square")

-- clicks send commands
O("cell.northeast"):fireClick()
O("cell.down"):fireClick()
O("kill"):fireClick()
eq(table.concat(sent, ","), "northeast,down,kill monster", "commands sent")
env.settings.killCommand = "kill orc"
O("kill"):fireClick()
eq(sent[4], "kill orc", "kill command from settings")

-- maphost keeps the map under the compass and puts it in the Map tab
local mapPane = Geyser.Container:new({ name = "rmap.map" })
rmap = { api = { container = function() return "rmap.map" end } }
dofile(root .. "/src/scripts/maphost/glue.lua")
rmgui.maphost.init(env)
eq(mapPane.parent, O("pane.map"), "mapper pane adopted into the Map tab")
mapPane.hidden = true
F.fire("rmap.onRoom", { exits = {} })
eq(mapPane.hidden, true, "compass active: map stays hidden")
O("tab.map"):fireClick()
eq(mapPane.hidden, false, "back to Map: map shown again")
rmgui.maphost.teardown()

-- a saved tab is restored; a bad one falls back to the map
rmgui.maptabs.teardown()
env = world({ mapTab = "compass" })
rmgui.maptabs.init(env)
eq(rmgui.maptabs.active(), "compass", "saved tab restored")
rmgui.maptabs.teardown()
env = world({ mapTab = "nonsense" })
rmgui.maptabs.init(env)
eq(rmgui.maptabs.active(), "map", "bad tab falls back")
rmgui.maptabs.teardown()
eq(F.counts().objects, 1, "teardown leaves only the test slot")
eq(F.counts().handlers, 0, "teardown removes handlers")

-- no layout slot yet: nothing built, built on the layout event
env = world()
rmgui.layout.get = function() return nil end
rmgui.maptabs.init(env)
eq(rmgui.maptabs.slot("map"), nil, "no slot before layout")
eq(rmgui.maptabs.active(), "map", "active is map before build")
rmgui.layout.get = function(s) if s == "map" then return slot end end
F.fire("rmgui.onLayout", {})
eq(O("tab.map") ~= nil, true, "built on layout event")
rmgui.maptabs.teardown()

-- failing Geyser must not raise
env = world()
F.failOn = { ["Label:new"] = true }
rmgui.maptabs.init(env)
rmgui.maptabs.teardown()
F.failOn = nil

-- the planet picture toggle
env = world(); rmgui.maptabs.init(env)
local tb = F.objects["rmgui.maptabs.imagebtn"]
eq(tb ~= nil, true, "compass picture toggle exists")
tb:fireClick()
eq(env.settings.ui.compassImage, false, "toggle turns the planet off")
tb:fireClick()
eq(env.settings.ui.compassImage, true, "toggle turns it on again")
rmgui.maptabs.teardown()

-- reload while live must not leak
env = world(); rmgui.maptabs.init(env)
local before = F.counts()
dofile(root .. "/src/scripts/maptabs/glue.lua")
local after = F.counts()
eq(after.objects, before.objects, "reload: no duplicate objects")
eq(after.handlers, before.handlers, "reload: no duplicate handlers")
rmgui.maptabs.teardown()
F.restore()
print(("maptabs_glue: %d checks, %d failed"):format(count, fails))
os.exit(fails == 0 and 0 or 1)
