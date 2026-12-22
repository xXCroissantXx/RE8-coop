-- ch10_state.lua (dev, read-only): where a game is in Shadows of Rose (Chapter 10) or The Mercenaries
local out = {}
local function add(k, v) out[#out + 1] = k .. "=" .. tostring(v) end
local function try(f) local ok, v = pcall(f) return ok and v or (ok and "nil" or "err") end
local stm = sdk.get_managed_singleton("app.SceneTransitionManager")
add("run", try(function() return stm:call("get_isRunningTransition") end)) add("cur", try(function() return stm:call("get_CurrentChapter") end))
add("target", try(function() return stm:call("get_TargetChapter") end))
local c10 = sdk.get_managed_singleton("app.Ch10SceneTransitionManager")
add("ch10stm", c10 ~= nil)
if c10 then add("ch10run", try(function() return c10:call("get_isRunningTransition") end)) add("ch10view", try(function() return c10:call("get_CurrentView") end)) add("root", try(function() return c10:call("get_ch10RootPath") end)) end
add("mod chapter", try(coop8_current_chapter)) add("mod in_play", try(coop8_in_play))
local pm = sdk.get_managed_singleton("app.PropsManager")
local p = pm and try(function() return pm:get_field("<Player>k__BackingField") end)
if type(p) == "userdata" then local t = p:call("get_Transform"):call("get_Position") add("player", p:call("get_Name")) add("at", string.format("%.2f %.2f %.2f", t.x, t.y, t.z)) add("folder", try(function() return p:call("get_Folder"):call("get_Path") end)) end
-- the folders active under the DLC's root
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function walk(f, depth)
    while f do
        local ok = pcall(function()
            local on = f:call("get_Active")
            local path = f:call("get_Path")
            if on and (path:find("DLC") or path:find("Ch10") or path:find("Chapter10") or path:find("Mercenaries")) then out[#out + 1] = "  " .. path end
            if on and depth < (CH10_DEPTH or 6) then walk(f:call("get_Child"), depth + 1) end
        end)
        if not ok then return end
        f = f:call("get_Next")
    end
end
pcall(function() walk(scene:call("get_FirstFolder"), 0) end)
local o = table.concat(out, "\n")
return #o > 6000 and o:sub(1, 6000) or o
