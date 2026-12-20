-- the friend's body as drawn now: joints' heights over its root, and the root over the friend's place
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local root, shown = coop8_ghost_body()
if not root then return "no body" end
local tr = root:call("get_Transform")
local rp = tr:call("get_Position")
local st = coop8_ghost_look_state()
local js = safe(function() return coop8_elements(tr:call("get_Joints")) end) or {}
local want = { Head = true, Hip = true, R_Hand = true, L_Hand = true, R_Wrist = true, L_Wrist = true, R_Foot = true, L_Foot = true, R_Toe = true, L_Toe = true, Neck = true, R_Shoulder = true, R_UpperArm = true, R_Ankle = true, Spine_2 = true }
local out, names = {}, {}
for _, j in ipairs(js) do
    local n = safe(j.call, j, "get_Name")
    if n and (want[n] or (MEASURE_ALL and (n:find("Hand") or n:find("Head") or n:find("Foot") or n:find("Toe") or n:find("Ankle")))) then
        local p = j:call("get_Position")
        out[#out + 1] = string.format("%s=%.3f", n, p.y - rp.y)
    end
    if n and #names < 400 then names[#names + 1] = n end
end
table.sort(out)
return string.format("%s shown=%s lift=%.3f rooty=%.3f joints=%d | %s", tostring(st.built_as), tostring(shown), st.lift or 0, rp.y, #js, table.concat(out, " ")) .. (NAMES and (" || " .. table.concat(names, ","):sub(1, 1500)) or "")
