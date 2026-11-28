local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local e
for id, x in pairs(coop8_enemies.tracked) do if id:find("em1240") then e = x break end end
if not e then return "no lycan tracked" end
local function methods(o, label, pat)
    local t = o:get_type_definition()
    while t and t:get_full_name() ~= "System.Object" and t:get_full_name() ~= "via.Behavior" and t:get_full_name() ~= "via.Component" do
        out[#out + 1] = "-- " .. label .. ": " .. t:get_full_name()
        for _, m in ipairs(t:get_methods()) do
            local n = m:get_name()
            if not n:find("^set_") and not n:find("^%.") and (not pat or n:lower():find(pat)) then
                local ps = {} for _, p in ipairs(m:get_param_types()) do ps[#ps + 1] = p:get_name() end
                out[#out + 1] = "   " .. n .. "(" .. table.concat(ps, ",") .. ") -> " .. m:get_return_type():get_name()
            end
        end
        t = t:get_parent_type()
    end
end
local th = e.up:call("get_think")
methods(th, "think", nil)
local cfg = e.go:call("getComponent(System.Type)", sdk.typeof("app.EnemyConfigure"))
local order = cfg and safe(cfg.call, cfg, "get_order")
if order then methods(order, "order", nil) end
local status = cfg and safe(cfg.call, cfg, "get_status")
if status then methods(status, "status", "think") methods(status, "status", "pause") methods(status, "status", "stop") methods(status, "status", "enable") end
fs.write("coop8_out.txt", table.concat(out, "\n"))
return #out
