-- Tests for src/scripts/prots/logic.lua. Run from the repo root: lua test/prots_logic_test.lua
local root = (arg[0]:match("^(.*)/test/[^/]*$")) or "."
dofile(root .. "/src/scripts/prots/logic.lua")
local M = rmgui.prots

local fails, count = 0, 0
local function eq(got, want, label)
    count = count + 1
    if got ~= want then
        fails = fails + 1
        print(("FAIL %s\n   got:  %s\n   want: %s"):format(label, tostring(got), tostring(want)))
    end
end
local function ids(tiles)
    local out = {}
    for _, t in ipairs(tiles) do out[#out + 1] = t.id or t.text end
    return table.concat(out, ",")
end

-- code (PROT-032)
eq(M.code("Stone Skin"), "SS", "two words"); eq(M.code("Shield of the Gods"), "SOT", "three letters max")
eq(M.code("haste"), "Ha", "one word"); eq(M.code("x"), "X", "one letter"); eq(M.code(nil), "?", "no label")
eq(M.code("body_armor"), "BA", "underscores split words")

-- fmt and fit
eq(M.fmt(45), "45s", "seconds"); eq(M.fmt(125), "2m05s", "minutes"); eq(M.fmt(-3), "0s", "never negative")
local size, slots = M.fit(300, 20)
eq(size, 20, "height bounds the tile"); eq(slots, 15, "slots")
size, slots = M.fit(200, 30); eq(size, 20, "width bounds the tile: 10 fit"); eq(slots, 10, "ten fit")
size, slots = M.fit(100, 30); eq(size, 16, "never under 16 px"); eq(slots, 6, "fewer fit")
size, slots = M.fit(300, 13); eq(size, 13, "a low strip (big party): tiles as tall as the strip"); eq(slots, 23, "all fit")
size = M.fit(300, 6); eq(size, 10, "but never under 10 px")

-- estimate (PROT-016)
eq(M.estimate({ endsAt = 5 }, false), true, "party member timer is an estimate")
eq(M.estimate({ endsAt = 5, state = "on" }, true), true, "own timer from the duration only is one too")
eq(M.estimate({ endsAt = 5, state = "falling" }, true), false, "own timer after a warning is not")
eq(M.estimate({ endsAt = 5, state = "falling" }, false), true, "a member's falling timer still is")
eq(M.estimate({ endsAt = 5, estimate = false }, false), false, "the record decides")
eq(M.estimate({ endsAt = 5, estimate = true }, true), true, "the record decides for self")
eq(M.estimate({}, false), false, "no time, no estimate")

local defs = {
    a = { label = "Armor", kind = "buff" }, b = { label = "Blur", kind = "buff" }, c = { label = "Curse", kind = "debuff" },
    d = { label = "Dodge", kind = "buff" }, e = { label = "Evade", kind = "buff" }, f = { label = "Fly", kind = "buff" },
    g = { label = "Guard", kind = "buff" }, h = { label = "Haste", kind = "buff" }, i = { label = "Ink", kind = "buff" },
    p = { label = "Poison", kind = "debuff" }, w = { label = "Weak", kind = "debuff" },
}
local now = 1000

-- empty watch list (PROT-013): only on records, debuffs first, then soonest end
local recs = {
    a = { state = "on", endsAt = 1100 }, b = { state = "falling", endsAt = 1010 }, c = { state = "on" },
    d = { state = "on" }, x = { state = "weird" }, o = { state = "off" },
}
local t, ticking = M.strip(recs, defs, {}, now, 10, true)
eq(ids(t), "c,b,a,d,x", "debuffs first, then soonest end, no-end last")
eq(ticking, true, "a falling tile ticks")
eq(t[2].text, "10", "falling shows seconds"); eq(t[2].role, "warn", "falling is warn")
eq(t[1].role, "debuff", "debuff colour"); eq(t[3].role, "good", "on is good"); eq(t[5].role, "good", "unknown state is on")
eq(t[5].label, "x", "label falls back to id"); eq(t[3].code, "Ar", "code")
eq(t[2].tip, "Blur: falling, 10s left", "hover: label, state, time")
for _, x in ipairs(t) do if x.state == "missing" then eq(true, false, "no missing in empty-watch mode") end end
local _, tick2 = M.strip({ a = { state = "on", endsAt = 1100 } }, defs, nil, now, 10, true)
eq(tick2, false, "no falling tile, no ticker")

-- estimates on party rows
t = M.strip({ a = { state = "on", endsAt = 1065 } }, defs, {}, now, 10, false)
eq(t[1].tip, "Armor: on, ~1m05s left", "estimate marked ~")

-- overdue and missing with a watch list (PROT-011, 012)
t = M.strip({ a = { state = "overdue", endsAt = 990 }, c = { state = "falling" } }, defs, { "b", "a", "c" }, now, 10, true)
eq(ids(t), "a,c", "watch order; b is watched but not on, so it has no tile")
eq(t[1].role, "danger", "overdue is danger"); eq(t[1].left, 0, "overdue left is 0")
eq(t[2].role, "debuff", "a falling debuff is debuff colour"); eq(t[2].text, nil, "no seconds without an end")

-- watched protections that are on come first, then the other ones that are on
t = M.strip({ a = { state = "on" }, b = { state = "on" }, c = { state = "on" } }, defs, { "c" }, now, 10, true)
eq(ids(t), "c,a,b", "watched first, then the rest, and nothing is folded into +N")

-- at most 8, then +N and debuff count (PROT-012, 014)
local all = {}
for id in pairs(defs) do all[id] = { state = "on", endsAt = 2000 } end
local watch = { "a", "b", "d", "e", "f", "g", "h", "i", "c" }
t = M.strip(all, defs, watch, now, 10, true)
eq(#t, 9, "8 tiles and the debuff count")
eq(ids(t), "a,b,d,e,f,g,h,i,+3", "count tile after the eight")
local plus, deb
for _, x in ipairs(t) do if x.count and x.role == "surface" then plus = x elseif x.count then deb = x end end
eq(plus, nil, "no hidden buff, no +N")
eq(deb.text, "+3", "hidden debuffs counted"); eq(deb.tip, "Curse, Poison, Weak", "debuff count hover lists them")
eq(deb.role, "debuff", "debuff count in debuff colour")

local only = { a = { state = "on" }, b = { state = "on" }, d = { state = "on" } }
t = M.strip(only, defs, { "a" }, now, 2, true)
eq(ids(t), "a,+2", "+N for the buffs that do not fit"); eq(t[2].tip, "Blur, Dodge", "+N hover")
eq(t[2].role, "surface", "+N plain")

-- too narrow: fewer tiles, the rest go into the count (PROT-014)
t = M.strip(all, defs, watch, now, 6, true)
eq(#t, 6, "fits six slots"); eq(ids(t), "a,b,d,e,+4,+3", "four tiles and two counts")

-- no debuff count tile when every debuff shows
t = M.strip({ c = { state = "on" } }, defs, {}, now, 10, true)
eq(#t, 1, "no count tiles")

-- grid (PROT-020)
local lines, timed = M.grid({
    { name = "Hagrat", recs = { a = { state = "on", endsAt = 1030 } }, isSelf = true },
    { name = "Bob", recs = { c = { state = "on" } } },
}, defs, { "b" }, now)
eq(#lines, 4, "header and one row per protection (b watched, then a and c)")
eq(lines[1]:match("Hagrat%s+Bob") ~= nil, true, "one column per person, full names")
eq(lines[2]:match("^Blur ") ~= nil, true, "watched rows first, full label")
eq(lines[3]:match("^Armor%s+~30s%s+%-") ~= nil, true, "time left (an estimate) and - for a missing cell")
eq(lines[4]:find("on", 1, true) ~= nil, true, "on without a time")
eq(timed, true, "a time in the grid")
local long = { x1 = { label = "Minor physical resistance" }, x2 = { label = "Minor poison resistance" } }
lines = M.grid({ { name = "Bob", recs = { x1 = { state = "on" }, x2 = { state = "on" } } } }, long, {}, now)
eq(lines[2]:find("Minor physical resistance", 1, true) ~= nil and lines[3]:find("Minor poison resistance", 1, true) ~= nil,
   true, "long labels are not cut, so similar ones stay apart")
lines = M.grid({ { name = "Bob", recs = {} } }, defs, {}, now)
eq(lines[#lines], "no protections", "empty grid")

print(("prots_logic: %d checks, %d failed"):format(count, fails))
os.exit(fails == 0 and 0 or 1)
