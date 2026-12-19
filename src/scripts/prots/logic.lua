-- prots/logic: pure rules for the protection tiles and grid (doc/spec/protections.md). No Mudlet, no rmqol:
-- the glue passes the qol records ({ [id] = { state, endsAt, ... } }), defs ({ [id] = { label, kind } }),
-- the watch list (array of ids) and the time.
rmgui = rmgui or {}
rmgui.prots = rmgui.prots or {}
local M = rmgui.prots

M.TILES = 8    -- protection tiles per strip (PROT-012)
M.MIN_SIZE = 16 -- smallest tile in px (PROT-014)
local KNOWN = { on = true, falling = true, overdue = true }

-- Two or three letter code from a label (PROT-032): initials of up to three words, else two letters.
function M.code(label)
    label = tostring(label or "?"):gsub("_", " ")
    local words = {}
    for w in label:gmatch("%w+") do words[#words + 1] = w end
    if #words == 0 then return "?" end
    if #words == 1 then return (words[1]:sub(1, 1):upper() .. words[1]:sub(2, 2):lower()) end
    local out = ""
    for i = 1, math.min(3, #words) do out = out .. words[i]:sub(1, 1):upper() end
    return out
end

-- 45 -> "45s", 125 -> "2m05s"
function M.fmt(s)
    s = math.max(0, math.floor(s))
    if s < 60 then return s .. "s" end
    return ("%dm%02ds"):format(math.floor(s / 60), s % 60)
end

M.FLOOR = 10 -- smallest tile when the strip itself is lower than MIN_SIZE (7 or 8 people on a small panel)

-- Tile size in px and how many tiles fit in a strip of w x h px (PROT-014). A narrow strip keeps tiles at
-- MIN_SIZE and fits fewer; a low strip (a big party) makes them as tall as the strip, down to FLOOR, so a
-- tile never spills into the next person's row.
function M.fit(w, h)
    w, h = tonumber(w) or 0, tonumber(h) or 0
    local size = math.max(M.MIN_SIZE, math.floor(math.min(h, w / (M.TILES + 2))))
    if h < size then size = math.max(M.FLOOR, math.floor(h)) end
    return size, math.floor(w / size)
end

-- A time from the duration only (no warning seen) is an estimate (PROT-016). A record may say so itself;
-- otherwise a timed record still 'on' is one on any row (no warning seen yet), and past that a party
-- member's is one too, as their warnings go to the caster.
function M.estimate(rec, isSelf)
    if rec.estimate ~= nil then return rec.estimate == true end
    if rec.endsAt == nil then return false end
    return rec.state == "on" or not isSelf
end

local function stateOf(rec)
    if rec.state == "off" then return nil end
    return KNOWN[rec.state] and rec.state or "on" -- a state from a later contract counts as on (qol spec 51)
end

local function info(defs, id)
    local d = type(defs) == "table" and defs[id] or nil
    return (d and d.label) or id, (d and d.kind) or "buff"
end

function M.tile(id, rec, defs, now, isSelf)
    local label, kind = info(defs, id)
    local t = { id = id, label = label, kind = kind, code = M.code(label) }
    local st = rec and stateOf(rec)
    if not st then
        t.state, t.role = "missing", "surface"
    else
        t.state = st
        if rec.endsAt then t.left = math.max(0, math.floor(rec.endsAt - now)) end
        t.estimate = t.left ~= nil and M.estimate(rec, isSelf)
        if kind == "debuff" then t.role = "debuff"
        elseif st == "falling" then t.role = "warn"
        elseif st == "overdue" then t.role = "danger"
        else t.role = "good" end
        if st == "falling" and t.left then t.text = tostring(t.left) end
    end
    local time = t.left and ((t.estimate and "~" or "") .. M.fmt(t.left)) or nil
    t.tip = label .. ": " .. (t.state == "missing" and "not on" or t.state) .. (time and (", " .. time .. " left") or "")
    return t
end

local function sortedOn(recs, defs)
    local list = {}
    for id, rec in pairs(recs or {}) do
        if type(rec) == "table" and stateOf(rec) then list[#list + 1] = id end
    end
    table.sort(list, function(a, b)
        local _, ka = info(defs, a)
        local _, kb = info(defs, b)
        if (ka == "debuff") ~= (kb == "debuff") then return ka == "debuff" end
        local ea, eb = recs[a].endsAt, recs[b].endsAt
        if ea and eb and ea ~= eb then return ea < eb end
        if (ea == nil) ~= (eb == nil) then return ea ~= nil end
        return a < b
    end)
    return list
end

local function labels(ids, defs)
    local out = {}
    for i, id in ipairs(ids) do out[i] = (info(defs, id)) end
    table.sort(out)
    return table.concat(out, ", ")
end

-- The tiles of one strip (PROT-011..016). slots: how many tiles fit. Returns an array of tiles (each with
-- role, text, code, tip; count tiles have count = true) and whether any tile shows seconds.
function M.strip(recs, defs, watch, now, slots, isSelf)
    recs = type(recs) == "table" and recs or {}
    local allOn = sortedOn(recs, defs)
    -- only protections that are on get a tile: the watched ones first, in watch order, then the rest
    local cand, picked = {}, {}
    for _, id in ipairs(type(watch) == "table" and watch or {}) do
        if type(recs[id]) == "table" and stateOf(recs[id]) and not picked[id] then picked[id] = true; cand[#cand + 1] = id end
    end
    for _, id in ipairs(allOn) do
        if not picked[id] then picked[id] = true; cand[#cand + 1] = id end
    end
    for i = #cand, M.TILES + 1, -1 do cand[i] = nil end
    local k, buffs, debuffs = math.min(#cand, M.TILES), nil, nil
    while true do
        local shown = {}
        for i = 1, k do shown[cand[i]] = true end
        buffs, debuffs = {}, {}
        for _, id in ipairs(allOn) do
            if not shown[id] then
                local _, kind = info(defs, id)
                local into = kind == "debuff" and debuffs or buffs
                into[#into + 1] = id
            end
        end
        local extra = (#buffs > 0 and 1 or 0) + (#debuffs > 0 and 1 or 0)
        if k + extra <= slots or k == 0 then break end
        k = k - 1
    end
    local out, ticking = {}, false
    for i = 1, k do
        local t = M.tile(cand[i], recs[cand[i]], defs, now, isSelf)
        if t.text then ticking = true end
        out[#out + 1] = t
    end
    -- shortcut: when even the count tiles do not fit (a strip under 32 px wide), they are cut off
    if #buffs > 0 then
        out[#out + 1] = { count = true, role = "surface", text = "+" .. #buffs, tip = labels(buffs, defs) }
    end
    if #debuffs > 0 then
        out[#out + 1] = { count = true, role = "debuff", text = "+" .. #debuffs, tip = labels(debuffs, defs) }
    end
    while #out > math.max(slots, 0) do table.remove(out) end
    return out, ticking
end

-- The grid (PROT-020): people = array of { name, recs, isSelf }. Columns: every watched protection, then
-- every other one someone has, by label. Returns the text lines and whether a cell shows a time.
function M.grid(people, defs, watch, now)
    local cols, seen = {}, {}
    local function add(id) if not seen[id] then seen[id] = true; cols[#cols + 1] = id end end
    for _, id in ipairs(type(watch) == "table" and watch or {}) do add(id) end
    local rest = {}
    for _, p in ipairs(people) do
        for id, rec in pairs(p.recs or {}) do
            if type(rec) == "table" and stateOf(rec) and not seen[id] and not rest[id] then rest[id] = true end
        end
    end
    local restList = {}
    for id in pairs(rest) do restList[#restList + 1] = id end
    table.sort(restList, function(a, b) return (info(defs, a)) < (info(defs, b)) end)
    for _, id in ipairs(restList) do add(id) end

    -- one row per protection with its full label, one column per person (names are short; labels are not)
    local labelW = 4
    for _, id in ipairs(cols) do labelW = math.max(labelW, #(info(defs, id))) end
    local widths = {}
    for i, person in ipairs(people) do widths[i] = math.max(6, #person.name) end
    local head = { ("%-" .. labelW .. "s"):format("") }
    for i, person in ipairs(people) do head[#head + 1] = ("%-" .. widths[i] .. "s"):format(person.name) end
    local lines, timed = { table.concat(head, " ") }, false
    for _, id in ipairs(cols) do
        local cells = { ("%-" .. labelW .. "s"):format((info(defs, id))) }
        for i, person in ipairs(people) do
            local rec, cell = person.recs and person.recs[id], "-"
            if type(rec) == "table" and stateOf(rec) then
                if rec.endsAt then
                    timed = true
                    cell = (M.estimate(rec, person.isSelf) and "~" or "") .. M.fmt(rec.endsAt - now)
                else
                    cell = "on"
                end
            end
            cells[#cells + 1] = ("%-" .. widths[i] .. "s"):format(cell)
        end
        lines[#lines + 1] = table.concat(cells, " ")
    end
    if #cols == 0 then lines[#lines + 1] = "no protections" end
    return lines, timed
end
