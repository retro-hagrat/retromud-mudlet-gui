-- Tests for src/scripts/prots/glue.lua with a fake rmqol (contract 1). Run from the repo root:
-- lua test/prots_glue_test.lua
local root = (arg[0]:match("^(.*)/test/[^/]*$")) or "."
local F = dofile(root .. "/test/fake_mudlet.lua")
F.reset()
for _, f in ipairs({ "core/lifecycle", "core/env", "core/settings", "theme/presets", "theme/logic", "theme/apply",
    "party/parser", "party/glue", "prots/logic", "prots/glue" }) do
    dofile(root .. "/src/scripts/" .. f .. ".lua")
end
local P, M = rmgui.party, rmgui.prots

local fails, count = 0, 0
local function eq(got, want, label)
    count = count + 1
    if got ~= want then
        fails = fails + 1
        print(("FAIL %s\n   got:  %s\n   want: %s"):format(label, tostring(got), tostring(want)))
    end
end
local function prefixed(p)
    local n = 0
    for _, o in ipairs(F.objectList) do if o.name:sub(1, #p) == p then n = n + 1 end end
    return n
end
local function handlers(prefix)
    local n = 0
    for _, h in ipairs(F.handlers) do if h.event:sub(1, #prefix) == prefix then n = n + 1 end end
    return n
end
local function tile(i, k) return F.objects["rmgui.prots." .. i .. "." .. k] end

-- settings (PROT-050)
local S = rmgui.settings
eq(S.defaults().prots.tiles, true, "tiles on by default")
local merged, problems = S.merge({ prots = { tiles = false } })
eq(merged.prots.tiles, false, "tiles off kept"); eq(#problems, 0, "no problem")
merged, problems = S.merge({ prots = { tiles = "yes", junk = 1 } })
eq(merged.prots.tiles, true, "bad value falls back"); eq(#problems, 2, "bad value and unknown key reported")
merged, problems = S.merge({ prots = 5 }); eq(problems[1], "prots must be a table", "prots must be a table")

local NOW = 1000
M.clock = function() return NOW end
local RULE = "====================================================================="
local A = "|Hagrat       | HP:  3127/3127  | SP:   988/988   | EP:  2070/2070  |"
local B = "|Bob          | HP:   296/296   | SP:   102/102   | EP:    74/74    |"

F.home = "/fake/Retro MUD" -- profile folders often have spaces
local env = rmgui.core.makeEnv()
env.settings = S.defaults()
env.saveSettings = function() return true end
local slot = Geyser.Container:new({ name = "test.slot", x = 0, y = 0, width = 300, height = 400 })
rmgui.layout = { get = function(n) if n == "party" then return slot end end }

---------------------------------------------------------------- qol absent (PROT-001, 002)
rmqol = nil
P.init(env); M.init(env)
F.lines(RULE, A, B, RULE)
eq(prefixed("rmgui.prots."), 0, "no tile without qol")
eq(F.objects["rmgui.party.header"], nil, "no header without qol")
eq(F.objects["rmgui.party.1.strip"], nil, "no space kept for tiles")
eq(F.objects["rmgui.party.2.name"].y, "12.5%", "one line per person as today")
eq(#F.output, 0, "no message about qol")

---------------------------------------------------------------- qol starts later (PROT-003)
local Q = { contract = 1, recs = {}, watchList = {}, name = nil }
local defs = {
    stone_skin = { id = "stone_skin", label = "Stone Skin", kind = "buff", duration = 600 },
    haste = { id = "haste", label = "Haste", kind = "buff", duration = 300 },
    curse = { id = "curse", label = "Curse", kind = "debuff", duration = 60 },
}
local function fakeQol()
    return { prots = {
        contract = Q.contract,
        get = function(who)
            local out = {}
            for k, recs in pairs(Q.recs) do
                if k:lower() == who:lower() then for id, r in pairs(recs) do out[id] = r end end
            end
            return out
        end,
        defs = function() return defs end,
        watch = function() return Q.watchList end,
        me = function() return Q.name end,
    } }
end
Q.recs = {
    self = { stone_skin = { who = "self", id = "stone_skin", state = "on", endsAt = 1500 } },
    Bob = { haste = { who = "Bob", id = "haste", state = "falling", endsAt = 1012 },
        curse = { who = "Bob", id = "curse", state = "on" } },
}
F.files[F.home .. "/retromud-gui/prots/haste.png"] = "png"
rmqol = fakeQol()
F.fire("rmqol.onProtsReady")
eq(F.objects["rmgui.party.header"] ~= nil, true, "header once qol is ready")
eq(F.objects["rmgui.party.1.strip"] ~= nil, true, "strip line under each person (PROT-010)")
-- PROT-010 one line per person: name, thin bars and tiles side by side; 18 px header, 20 px line, 2 px after;
-- the test panel is 400 px, so nothing is scaled
eq(F.objects["rmgui.party.2.name"].y, "10.0%", "after the 18 px header and one 22 px person")
eq(F.objects["rmgui.party.2.strip"].y, "10.0%", "tiles on the same line")
eq(F.objects["rmgui.party.2.strip"].x, "55%", "to the right of the bars")
eq(F.objects["rmgui.party.2.name"].height, "5.0%", "20 px line")
eq(F.objects["rmgui.party.1.hp"].y, "6.375%", "thin bars centred on the line")
eq(F.objects["rmgui.party.1.hp"].x, "22.0%", "bars after the name")
eq(F.objects["rmgui.party.1.hp"].height, "1.25%", "5 px bars")
eq(F.objects["rmgui.party.8.name"] ~= nil, true, "room for all 8 people (PROT-010)")
local six = { "You look around.", RULE, A, B } -- any other line closes a half-read block
for _, n in ipairs({ "Cy", "Dee", "Eve", "Fay" }) do
    six[#six + 1] = ("|%-13s| HP:   296/296   | SP:   102/102   | EP:    74/74    |"):format(n)
end
six[#six + 1] = RULE
for _, l in ipairs(six) do F.lines(l) end
eq(F.objects["rmgui.party.6.strip"].y, "32.0%", "six people: all fit (18 + 5 * 22 px)")
F.lines("You look around.", RULE, A, B, RULE)
eq(F.objects["rmgui.party.2.name"].y, "10.0%", "back to two people")
eq(F.objects["rmgui.party.1.name"].text, "Hagrat", "members kept across the rebuild")
eq(tile(1, 1), nil, "player's row empty until qol knows the name (PROT-017)")
eq(tile(2, 1).text, "Cu", "debuff first; no icon file, so a code (PROT-032)")
eq(tile(2, 2).text, "12", "falling shows seconds")
eq(tile(2, 2).styleSheet:find('url("/fake/Retro MUD/retromud-gui/prots/haste.png")', 1, true) ~= nil, true,
    "icon from the package folder, quoted for paths with spaces")
eq(tile(2, 2).tooltip, "Haste: falling, ~12s left", "hover with ~ for a party member's timer")
eq(tile(2, 3), nil, "two tiles only")
eq(#F.timers, 1, "ticker while a tile shows seconds (PROT-040)")
NOW = 1002; F.runTimers(1)
eq(tile(2, 2).text, "10", "ticker redraws")
eq(#F.timers, 1, "ticker re-armed")
Q.watchList = { "stone_skin" }
F.fire("rmqol.onProtWatch", Q.watchList)
eq(tile(1, 1), nil, "no false 'not on' tiles on the player's row while the name is unknown (PROT-017)")
eq(tile(2, 1).tooltip, "Stone Skin: not on", "a row with records still shows its missing tiles")
eq(tile(2, 1).textColor, "#ffffff", "tile text colour passed to echo, not Geyser's fgColor")
-- a contract-1 qol without me() (qol spec 56): the name counts as unknown (PROT-017)
local noMe = fakeQol(); noMe.prots.me = nil; rmqol = noMe
F.fire("rmqol.onProtWatch", Q.watchList)
eq(tile(1, 1), nil, "no false 'not on' tiles on the player's row without me()")
eq(tile(2, 1).tooltip, "Stone Skin: not on", "other rows with records keep their missing tiles")
rmqol = fakeQol()
Q.watchList = {}
F.fire("rmqol.onProtWatch", Q.watchList)

-- colours follow the theme (PROT-011)
local th = rmgui.theme.presets.wood.colors
local function rgb(c) return ("rgb(%.0f, %.0f, %.0f)"):format(c[1], c[2], c[3]) end
rmgui.theme.apply("wood", env, {})
eq(tile(2, 2).styleSheet:find(rgb(th.warn), 1, true) ~= nil, true, "falling in warn colour")
local debuffColour = th.debuff or th.danger
eq(tile(2, 1).styleSheet:find(rgb(debuffColour), 1, true) ~= nil, true, "debuff colour (danger when the theme has none)")

-- the player's row (PROT-017) and onProt for one person (PROT-040)
Q.name = "hagrat"
F.fire("rmqol.onProtWatch", Q.watchList) -- what qol raises after `prot name`

eq(tile(1, 1).text, "SS", "own row shows self records, name matched without case")
eq(tile(1, 1).tooltip, "Stone Skin: on, ~8m18s left", "own timer from the duration only is an estimate (PROT-016)")
NOW = 1302; tile(1, 1):fireEnter()
eq(tile(1, 1).tooltip, "Stone Skin: on, ~3m18s left", "hover works out the time left now (PROT-015)")
NOW = 1002
eq(tile(1, 1).styleSheet:find(rgb(th.good), 1, true) ~= nil, true, "on in good colour")
Q.recs.Bob.haste = nil
F.fire("rmqol.onProt", "Bob", "haste", "off", "message")
eq(tile(2, 2).hidden, true, "Bob's strip redrawn without haste")
eq(#F.timers, 0, "no ticker without seconds")

-- watch list (PROT-012) and overdue outline
Q.watchList = { "haste", "stone_skin" }
Q.recs.self.stone_skin.state = "overdue"
F.fire("rmqol.onProtWatch", Q.watchList)
eq(tile(1, 1).tooltip, "Haste: not on", "watched and missing first")
eq(tile(1, 2).styleSheet:find("border: 2px solid " .. rgb(th.danger), 1, true) ~= nil, true, "overdue is an outline")
eq(tile(2, 1).tooltip, "Haste: not on", "same column on every row")
eq(tile(2, 3).text, "+1", "debuff count after the tiles")
eq(tile(2, 3).tooltip, "Curse", "count hover lists it")

-- grid (PROT-020, 021)
F.objects["rmgui.party.header"]:fireClick()
local grid = F.objects["rmgui.prots.grid.text"]
eq(grid ~= nil, true, "header click opens the grid")
eq(F.objects["rmgui.prots.grid"].exitLabel.hidden, true, "no X: only the header closes the grid")
eq(F.objects["rmgui.prots.grid"].minimizeLabel.hidden, true, "no minimize button")
eq(table.concat(F.consoleText("rmgui.prots.grid.text"), "\n"):find("Bob", 1, true) ~= nil, true, "grid lists the party")
-- grid colours follow the theme, also when it changes while the grid is open
local dechoed = {}
local realDecho = decho
decho = function(win, text) dechoed[#dechoed + 1] = text; return realDecho(win, text) end
local wel = rmgui.theme.presets.welstar.colors
rmgui.theme.apply("welstar", env, {})
local gridColour = F.objects["rmgui.prots.grid.text"].color
eq(gridColour[1] == wel.surface[1] and gridColour[3] == wel.surface[3], true, "grid background repainted on theme change")
local want = ("<%d,%d,%d:"):format(wel.text[1], wel.text[2], wel.text[3])
eq(dechoed[#dechoed]:sub(1, #want), want, "grid text in the theme's text colour")
eq(tile(1, 1).styleSheet:find("background-color: " .. rgb(wel.surface), 1, true), nil,
    "missing tile not on the near-white surface in a light theme")
eq(tile(1, 2).styleSheet:find("background-color: transparent", 1, true), nil, "overdue tile not transparent")
decho = realDecho
rmgui.theme.apply("wood", env, {})
-- one grid row per person, even with no records while the name is unknown (PROT-020)
Q.name = nil; Q.recs.Bob = nil
F.fire("rmqol.onProtWatch", Q.watchList)
local gridText = table.concat(F.consoleText("rmgui.prots.grid.text"), "\n")
eq(gridText:find("Bob", 1, true) ~= nil and gridText:find("Hagrat", 1, true) ~= nil, true, "rows kept without records")
Q.name = "hagrat"; Q.recs.Bob = { curse = { who = "Bob", id = "curse", state = "on" } }
F.fire("rmqol.onProtWatch", Q.watchList)
F.objects["rmgui.party.header"]:fireClick()
eq(F.objects["rmgui.prots.grid"], nil, "second click closes it")
F.objects["rmgui.party.header"]:fireClick()
-- closed with its own X (shown again after lock and unlock): no ticking, and one click opens it
F.objects["rmgui.prots.grid"]:hide(); F.runTimers(1)
eq(#F.timers, 0, "a hidden grid does not tick")
F.objects["rmgui.party.header"]:fireClick()
eq(F.objects["rmgui.prots.grid"] ~= nil and F.objects["rmgui.prots.grid"].hidden, false, "one click opens it again")

-- qol uninstalled (PROT-003)
F.fire("rmqol.onProtsGone"); rmqol = nil
eq(prefixed("rmgui.prots."), 0, "tiles and grid gone with qol")
eq(F.objects["rmgui.party.header"], nil, "party back to its layout")
eq(F.objects["rmgui.party.2.name"].y, "12.5%", "one line per person again")
eq(F.objects["rmgui.party.2.name"].text, "Bob", "members still shown")

-- qol vanishes without onProtsGone: the next event finds it gone
rmqol = fakeQol(); F.fire("rmqol.onProtsReady")
eq(tile(2, 1) ~= nil, true, "back with qol")
rmqol = nil; F.fire("rmqol.onProt", "Bob", "curse", "on", "message")
eq(prefixed("rmgui.prots."), 0, "checked before every read")

-- wrong contract (PROT-007)
F.output = {}
Q.contract = 2; rmqol = fakeQol()
F.fire("rmqol.onProtsReady"); F.fire("rmqol.onProtsReady")
eq(prefixed("rmgui.prots."), 0, "no tiles with contract 2")
eq(#F.output, 1, "one message only")
eq(F.output[1]:find("protection tiles need retromud-qol contract 1", 1, true) ~= nil, true, "the message")
Q.contract = 1; rmqol = fakeQol(); F.fire("rmqol.onProtsReady")
eq(tile(2, 1) ~= nil, true, "contract 1 later works")

-- rgui tiles off|on (PROT-004, 051)
local ok, save = M.command(" off ", env, env.settings)
eq(ok, true, "off accepted"); eq(save, true, "asks to save"); eq(env.settings.prots.tiles, false, "setting off")
eq(prefixed("rmgui.prots."), 0, "off removes every element")
eq(handlers("rmqol."), 0, "off removes every handler")
eq(F.objects["rmgui.party.header"], nil, "off restores the party layout")
F.fire("rmqol.onProtsReady"); eq(prefixed("rmgui.prots."), 0, "off stays off")
ok = M.command("on", env, env.settings)
eq(env.settings.prots.tiles, true, "setting on"); eq(tile(2, 1) ~= nil, true, "on builds them again")
eq(M.command("maybe", env, env.settings), false, "usage")

-- off at start
env.settings.prots.tiles = false
M.init(env)
eq(handlers("rmqol."), 0, "setting off at start: no handler"); eq(prefixed("rmgui.prots."), 0, "and no tile")
env.settings.prots.tiles = true
M.init(env)
eq(tile(2, 1) ~= nil, true, "init with qol already running")

-- teardown (PROT-061)
F.objects["rmgui.party.header"]:fireClick()
M.teardown(); P.teardown(env)
eq(prefixed("rmgui.prots."), 0, "teardown removes tiles and grid")
eq(prefixed("rmgui.party."), 0, "party gone too")
eq(#F.handlers, 0, "no handler left"); eq(#F.timers, 0, "no timer left")

print(("prots_glue: %d checks, %d failed"):format(count, fails))
os.exit(fails == 0 and 0 or 1)
