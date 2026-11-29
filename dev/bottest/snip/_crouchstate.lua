local ht = B.player():call("getComponent(System.Type)", sdk.typeof("app.PlayerHandTouch"))
local mo = B.player():call("getComponent(System.Type)", sdk.typeof("via.motion.Motion"))
local s = {}
for i = 0, 3 do local l = mo:call("getLayer", i) local id = l:call("get_MotionID") if id < 4294967295 and l:call("get_BlendRate") > 0.1 then s[#s+1] = "L" .. i .. "=" .. id end end
return "isPlayerCrouch=" .. tostring(ht and ht:call("isPlayerCrouch")) .. " bt=" .. mo:call("get_TargetBankType") .. " " .. table.concat(s, " ")
