-- dev only: watch (never change) every non-per-frame method of the crate's props / spawn types. Records only while
-- CT2_ON; CT2_LOG gets "<t> <type>.<method> <who>". Hooks stay in (a bot copy); run once.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
CT2_LOG = {}
CT2_ON = false
local SKIP = { update = 1, lateUpdate = 1, updateBefore = 1, updateAfter = 1, lateUpdateBefore = 1, lateUpdateAfter = 1,
    CheckKniffInteract = 1, SetOverrideBreak = 1, [".ctor"] = 1, [".cctor"] = 1, ToString = 1, Equals = 1, GetHashCode = 1 }
local function skip(n)
    return SKIP[n] or n:find("^get_") or n:find("^is") or n:find("^check") or n:find("^update") or n:find("^Is") or n:find("^Check")
        or n:find("^Get") or n:find("^lateUpdate") or n:find("^can") or n:find("Cost$")
end
if not CT2_HOOKED then
    CT2_HOOKED = true
    local n = 0
    for _, tn in ipairs({ "app.PropsOrder", "app.PropsConfigure", "app.PropsBreakItemBox", "app.PropsItemBreakBoxSpawnController",
        "app.PropsSpawnController", "app.SpawnController", "app.Spawn.PropsSpawnInfo", "app.Spawn.SpawnInfo", "app.ActiveController",
        "app.PropsBreakItemBoxParam", "app.PropsCore", "app.Configure" }) do
        local td = sdk.find_type_definition(tn)
        for _, m in ipairs(td and td:get_methods() or {}) do
            local mn = m:get_name()
            if not skip(mn) then
                local ok = pcall(sdk.hook, m, function(args)
                    if not CT2_ON then return end
                    local who = ""
                    pcall(function()
                        local this = sdk.to_managed_object(args[2])
                        local g = this:call("get_GameObject")
                        if g then who = g:call("get_Name") end
                    end)
                    CT2_LOG[#CT2_LOG + 1] = string.format("%.2f %s.%s %s", os.clock() - (CT2_T0 or 0), tn:gsub("^app%.", ""), mn, who)
                end, function(r) return r end)
                if ok then n = n + 1 end
            end
        end
    end
    CT2_N = n
end
return "trace2 hooks: " .. tostring(CT2_N)
