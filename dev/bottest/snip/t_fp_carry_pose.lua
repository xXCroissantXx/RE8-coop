-- t_fp_carry_pose.lua (dev test, a first-person game, ~3 s): carrying the baby in first person, our body in the
-- friend's game holds her in both arms - the same arm poses a third-person player sends (wpose 9001 standing, 9003
-- walking, bank type 0; owner 2026-11-30: "my friend who is playing in first person was holding the baby in one
-- hand"). The carry is faked (coop8_carry_mine answers true), the poses sent are read, and the carry is ended after.
if not (coop8_carry_mine and coop8_send_event) then return "FAIL: no carry state" end
local function tps_mode() local m = sdk.find_type_definition("app.UtilApp"):get_method("isTPSGameMode") local ok, v = pcall(m.call, m, nil) return ok and v == true end
if tps_mode() then return "SKIP: a third-person game" end
if TFC and not TFC.result then return "SKIP: the previous run is still going (its fake carry is still in place)" end
local ME = { t0 = os.clock(), sent = {}, phase = "carry" }
TFC = ME
local orig_send, orig_mine = coop8_send_event, coop8_carry_mine
coop8_send_event = function(t, ...)
    if type(t) == "string" and t:find("^wpose ") then ME.sent[#ME.sent + 1] = { t = os.clock(), text = t } end
    return orig_send(t, ...)
end
coop8_carry_mine = function() return true end
local function restore()
    if coop8_send_event ~= orig_send then coop8_send_event = orig_send end
    coop8_carry_mine = orig_mine
end
re.on_frame(function()
    if TFC ~= ME or ME.result then return end
    local now = os.clock()
    if ME.phase == "carry" and now - ME.t0 > 1.0 then
        ME.carry_sent = ME.sent[#ME.sent] and ME.sent[#ME.sent].text or "(none)"
        coop8_carry_mine = orig_mine
        ME.phase, ME.t1 = "after", now
    elseif ME.phase == "after" and now - ME.t1 > 1.0 then
        local last = ME.sent[#ME.sent] and ME.sent[#ME.sent].text or "(none)"
        restore()
        local carry_ok = ME.carry_sent == "wpose 9001 0" or ME.carry_sent == "wpose 9003 0"
        local after_ok = last ~= "wpose 9001 0" and last ~= "wpose 9003 0"
        ME.result = ((carry_ok and after_ok) and "PASS " or "FAIL ") .. "carrying: " .. ME.carry_sent .. "; after: " .. last
    end
end)
return "running"
