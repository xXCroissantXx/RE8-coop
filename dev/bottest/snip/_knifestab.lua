-- dev only: make this bot do a real knife STAB (KS_MODE "stab": aim held - PlayerComponent.isInputAim answered true -
-- then Attack through bot_fight's test target) or a SLASH (KS_MODE "slash": Attack only), and record the clips its
-- motion layers 0-2 play (changes only) for 4 s, with what the mod sent as "wpose" meanwhile (KS global)
_G.KS_AIM = false
if not _G.KS_HOOKED then
    _G.KS_HOOKED = true
    local m = sdk.find_type_definition("app.PlayerComponent"):get_method("isInputAim")
    local want = nil
    sdk.hook(m, function(args) want = _G.KS_AIM and true or nil end,
        function(r) if want ~= nil then want = nil return sdk.to_ptr(1) end return r end)
end
local go = B.player()
local mo = go:call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local tr = go:call("get_Transform")
local p = tr:call("get_Position")
local fwd = tr:call("get_Rotation") * Vector3f.new(0, 0, 1)
local ME = { t0 = os.clock(), log = {}, sent = {} }
KS = ME
local orig = coop8_send_event
coop8_send_event = function(t) if tostring(t):find("^wpose ") or tostring(t):find("^wlegs ") then ME.sent[#ME.sent + 1] = string.format("%.2f %s", os.clock() - ME.t0, t) end return orig(t) end
local F = _G.BOT_FIGHT
re.on_frame(function()
    if KS ~= ME or ME.done then return end
    local t = os.clock() - ME.t0
    if KS_MODE == "stab" then _G.KS_AIM = t < 3.0 end
    if t > 0.8 and not ME.attacking then
        ME.attacking = true
        F.test = { p.x + fwd.x * 1.0, p.y + 1.0, p.z + fwd.z * 1.0 }
        F.on = true
    end
    if t > 1.4 and ME.attacking and F.on then F.on = false F.test = nil end      -- one press is enough
    local s = {}
    for i = 0, 2 do
        local L = mo:call("getLayer", i)
        local id = L and L:call("get_MotionID")
        s[#s + 1] = "L" .. i .. "=" .. tostring(id and id < 4294967295 and id or "-")
    end
    local line = table.concat(s, " ")
    if line ~= ME.last then ME.last = line ME.log[#ME.log + 1] = string.format("%.2f %s", t, line) end
    if t > 4 then
        ME.done = true
        _G.KS_AIM = false
        F.on, F.test = false, nil
        coop8_send_event = orig
    end
end)
return "doing a " .. tostring(KS_MODE)
