-- PROG = { name, n } set a story number here (the game's own call); returns before/after of all non-zero numbers.
local m = sdk.get_managed_singleton("app.LevelFlowManager")
if PROG then m:call("requestChangeProgressiveNumber", PROG[1], PROG[2]) PROG = nil end
local t = coop8_story_numbers() or {}
local rows = {}
for k, v in pairs(t) do if v ~= 0 then rows[#rows + 1] = k .. "=" .. v end end
table.sort(rows)
return table.concat(rows, " ")
