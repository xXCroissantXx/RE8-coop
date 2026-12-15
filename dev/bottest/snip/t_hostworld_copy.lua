-- t_hostworld_copy.lua (dev test, one bot in play): the copier of coop8_hostworld.lua. This game's whole world written,
-- rebuilt and written again is the same text; and a text that doesn't add up is refused whole (it comes from another PC).
if not (coop8_hostworld_snapshot and coop8_hostworld_write and coop8_hostworld_read) then return "FAIL coop8_hostworld's copier missing" end
_G.THC = { result = nil }
local function go()
    local out, bad = {}, 0
    local function check(what, ok, more)
        if not ok then bad = bad + 1 end
        out[#out + 1] = (ok and "ok   " or "BAD  ") .. what .. (more and (": " .. tostring(more)) or "")
    end
    local secs = coop8_hostworld_snapshot()
    check("the world in records", #secs > 300, #secs)
    local names = {}
    for _, s in ipairs(secs) do names[s:get_type_definition():get_full_name()] = true end
    check("the story is in it", names["app.LevelFlowManager.SaveDataClass"] == true)
    check("the bag is in it", names["app.InventoryManager.SaveData"] == true)
    local a = coop8_hostworld_write(secs)
    local strings, objects = 0, 0             -- every string as its text, in lists too (the bot prototype copied those as objects)
    for _, l in ipairs(a) do if l:find("^S") then strings = strings + 1 elseif l == "OSystem.String" then objects = objects + 1 end end
    check("strings as text", strings > 50 and objects == 0, strings .. ", as objects " .. objects)
    local copy, err = coop8_hostworld_read(a)
    check("rebuilt", copy ~= nil and #copy == #secs, err or #copy)
    if copy then
        local b = coop8_hostworld_write(copy)
        local d = math.abs(#a - #b)
        for k = 1, math.min(#a, #b) do if a[k] ~= b[k] then d = d + 1 end end
        check("the same text again", d == 0, d .. " of " .. #a .. " lines differ")
    end
    -- hostile or damaged: { what, change(lines) }
    local function at(pat) for k, l in ipairs(a) do if l:find(pat) then return k end end end
    local door = at("^Oapp%.SaveDataSection_Door$")
    local list = at("^LSystem")
    local str = at("^S%x%x")
    local T = {
        { "a type that isn't a record", function(t) t[2] = "OSystem.IO.File" end },
        { "an engine object", function(t) t[2] = "Ovia.GameObject" end },
        { "a record's type in another's field", function(t) t[list] = "Oapp.SaveDataSection_Door" end },
        { "a value too long", function(t) t[door + 1] = t[door + 1] .. "ffffffffffffffff" end },
        { "a value too short", function(t) t[door + 1] = "" end },
        { "a value that isn't hex", function(t) t[door + 1] = "zz" end },
        { "a list of two thousand million", function(t) t[list] = t[list]:gsub("%d+$", "2000000000") end },
        { "a list of less than none", function(t) t[list] = t[list]:gsub("%d+$", "-5") end },
        { "an object from nowhere", function(t) t[str] = "R999999" end },
        { "cut off", function(t) for k = #t, #t // 2, -1 do t[k] = nil end end },
        { "lines too many", function(t) t[#t + 1] = "P5" end },
        { "nothing", function(t) for k = #t, 1, -1 do t[k] = nil end end },
        { "a mark it doesn't know", function(t) t[door] = "Q" .. t[door] end },
    }
    for _, c in ipairs(T) do
        local t = table.move(a, 1, #a, 1, {})
        local okc, e1 = pcall(c[2], t)
        local ok, got, why = pcall(coop8_hostworld_read, t)
        check("refused: " .. c[1], okc and ok and got == nil and type(why) == "string", okc and (ok and why or got) or e1)
    end
    local many = {}
    for k = 1, 300001 do many[k] = "N" end
    local t0 = os.clock()
    local _, why = coop8_hostworld_read(many)
    check("refused: ten times a world's lines", why == "too long" and os.clock() - t0 < 0.1, why)
    local num = coop8_hostworld_takes_number
    if not num then check("coop8_hostworld_takes_number", false, "missing") else
        for _, c in ipairs({ { "System.Int32", true }, { "System.Boolean", true }, { "System.DayOfWeek", true }, { "via.Float2", false },
            { "via.Size", false }, { "System.Guid", false }, { "System.Object", false } }) do
            local td = sdk.find_type_definition(c[1])
            if td then check("a number into a " .. c[1] .. ": " .. tostring(c[2]), num(td) == c[2]) end
        end
    end
    THC.result = (bad == 0 and "PASS" or "FAIL " .. bad .. " wrong") .. " t_hostworld_copy\n" .. table.concat(out, "\n")
end
local done = false
re.on_application_entry("UpdateBehavior", function()
    if done then return end
    done = true
    local ok, e = pcall(go)
    if not ok then THC.result = "FAIL " .. tostring(e) end
end)
return "running"
