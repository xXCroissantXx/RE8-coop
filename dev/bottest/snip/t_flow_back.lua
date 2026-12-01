-- t_flow_back.lua (dev test, ~4 s): a friend's story step behind ours (the friend's "flow <name> <node>" for a node
-- our flow already passed) leaves our story where it is and is dropped, logged "we're past it" (coop8_story.lua;
-- playtest 2026-11-30 20:10:41: the owner's c02_1_Main was put back from 700 on 550). Needs a loaded flow on a
-- numbered node with an earlier numbered node in its tree (Chapter 2-1's barn: c02_1_BarnMain).
if not (coop8_story_flows and coop8_event_handlers) then return "FAIL: no story flows" end
local flows = coop8_story_flows()
local name, cur
for n, node in pairs(flows) do
    if tonumber(node) and tonumber(node) >= 200 and (not name or n == "c02_1_BarnMain") then name, cur = n, node end
end
if not name then return "SKIP: no flow on a numbered node of 200 or more here" end
-- an earlier numbered node of that flow's tree
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local list = scene:call("findComponents(System.Type)", sdk.typeof("app.LevelFlowController")):get_elements()
local back
for _, c in ipairs(list) do
    if c:call("get_GameObject"):call("get_Name") == name then
        local bt = c:get_field("FSM")
        for _, n in ipairs(bt:get_tree(0):get_tree_object():get_nodes()) do
            local v = tonumber(n:get_full_name())
            if v and v < tonumber(cur) and (not back or v > back) then back = v end
        end
    end
end
if not back then return "SKIP: no earlier numbered node in " .. name end
local ME = { t0 = os.clock(), name = name, cur = cur, back = tostring(back) }
TFB = ME
for _, h in ipairs(coop8_event_handlers) do pcall(h, "flow " .. name .. " " .. ME.back) end
re.on_frame(function()
    if TFB ~= ME or ME.result then return end
    if os.clock() - ME.t0 < 3.0 then return end
    local now = coop8_story_flows()[name]
    -- and the step is gone (dropped), not only waiting (review 2026-11-30: a deferred jump would pass too)
    local waiting = coop8_story_pending_count and coop8_story_pending_count() or -1
    ME.result = ((now == cur and waiting == 0) and "PASS " or "FAIL ") .. string.format("%s on %s, the friend's step %s sent: %s after 3 s, steps waiting %d",
        name, cur, ME.back, tostring(now), waiting)
end)
return "running: " .. name .. " " .. cur .. ", friend's step " .. ME.back
