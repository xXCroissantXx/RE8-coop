-- _mold.lua (dev only): the mold patches of the level: "M <key> <name> <spread> <live>"; MOLD_DO = key: spread that one, the game's own call
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local out = {}
local a = scene:call("findComponents(System.Type)", sdk.typeof("app.SpreadMadTerritory"))
for _, c in ipairs(a and coop8_elements(a) or {}) do pcall(function()
    local g = c:call("get_GameObject")
    local key = coop8_check_key(c:call("GetSaveSection"):get_field("SaveGuid"))
    local on = g:call("get_UpdateSelf") == true
    if MOLD_DO == key then c:call("reqeuestSpread(System.Boolean)", true) c:call("reqeuestSpread(System.Boolean)", true) end
    local function f(n) return c:get_field(n) == true end
    out[#out + 1] = string.format("M %s %s %s %s", key, g:call("get_Name"):gsub("%s", "_"), tostring(f("_IsSpreaded") or f("_IsSpreading") or f("_IsSpreadRequested")), tostring(on))
end) end
return table.concat(out, string.char(10))
