-- t_stairs_shared.lua (dev test, playtest 2026-12-19: "when the step breaks in that house can that be triggered for
-- both players when one breaks it, don't make it so the other players are teleported just make it so their stair is
-- broken now too and the trigger that happens is marked off too"). The first lycan house (Chapter2_1, the radio house):
-- its stairs (sm83_327_BreakStairs_00_Break) break under the player who walks up them, and the house's story step
-- (c02_1_BarnFirstHouse 100) waits for that. Fed what the friend's game sends when they break there (the stairs'
-- "fsm <id>#P End" and the house's "flow c02_1_BarnFirstHouse 200"), this game's stairs must break too (their broken
-- mesh drawn), with no scene or player event here and our player not moved, and the house's step must go past 100
-- (the stumble's trigger done here too). (The stairs' End alone doesn't move the step: the game's own check is set by
-- the stumble itself, bot A 2026-12-20; the step comes with the friend's.)
-- Needs: Chapter2_1 with c02_1_BarnFirstHouse on 100 and the stairs whole (ch_start + ff.py ... BarnFirstHouse 100).
--   running ...  ->  TSS.result
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local function ev(t) for _, h in ipairs(coop8_event_handlers) do pcall(h, t) end end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local go
for _, t in ipairs(coop8_elements(scene:call("findComponents(System.Type)", sdk.typeof("via.Transform")))) do
    local g = t:call("get_GameObject")
    if g:call("get_Name") == "sm83_327_BreakStairs_00_Break" then go = g break end
end
if not go then return "SKIP stairs not loaded (Chapter2_1, the first lycan house)" end
local bt = go:call("getComponent(System.Type)", sdk.typeof("via.behaviortree.BehaviorTree"))
local mesh = go:call("getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
local function node() return tostring(safe(bt.call, bt, "getCurrentNodeName", 0)) end
local function broken_drawn() return safe(mesh.call, mesh, "getPartsEnable", 1) == true end
local function step() return tonumber((coop8_story_flows() or {}).c02_1_BarnFirstHouse) end
if step() ~= 100 then return "SKIP c02_1_BarnFirstHouse is on " .. tostring(step()) .. ", not 100" end
if node() == "End" then return "SKIP the stairs are already broken here" end
local pm = sdk.get_managed_singleton("app.PropsManager")
local pl = pm:get_field("<Player>k__BackingField")
local p0 = pl:call("get_Transform"):call("get_Position")
local p = go:call("get_Transform"):call("get_Position")
local id = string.format("%s@%.1f,%.1f,%.1f", go:call("get_Name"), p.x, p.y, p.z)
local ME = { t0 = os.clock(), node0 = node(), drawn0 = broken_drawn(), event = false }
TSS = ME
ev("fsm " .. id .. "#P End")
ev("flow c02_1_BarnFirstHouse 200")
re.on_frame(function()
    if TSS ~= ME or ME.result then return end
    local now = os.clock()
    if coop8_event_running(now) then ME.event = true end
    if now - ME.t0 < 8 and not (node() == "End" and (step() or 0) > 100 and now - ME.t0 > 3) then return end
    local p1 = pl:call("get_Transform"):call("get_Position")
    local moved = math.sqrt((p1.x - p0.x) ^ 2 + (p1.y - p0.y) ^ 2 + (p1.z - p0.z) ^ 2)
    local bad = {}
    if node() ~= "End" then bad[#bad + 1] = "stairs on " .. node() end
    if not broken_drawn() then bad[#bad + 1] = "broken mesh not drawn" end
    if ME.event then bad[#bad + 1] = "a scene or event ran" end
    if moved > 0.3 then bad[#bad + 1] = string.format("our player moved %.1f m", moved) end
    if not step() or step() <= 100 then bad[#bad + 1] = "the house's step stayed on " .. tostring(step()) end
    ME.result = (#bad == 0 and "PASS" or "FAIL") .. string.format(" stairs shared: %s -> %s, broken drawn %s, step %s, moved %.2f m",
        ME.node0, node(), tostring(broken_drawn()), tostring(step()), moved) .. (#bad > 0 and (": " .. table.concat(bad, "; ")) or "")
end)
return "running 3-8 s"
