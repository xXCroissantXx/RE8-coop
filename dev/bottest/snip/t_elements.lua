-- t_elements.lua (dev test): a list REFramework hands over as a plain object (about 1 of 1000, no get_elements) is read all the same
if not coop8_elements then return "FAIL coop8_elements missing" end
local bad, n = {}, 0
local function check(what, ok, got) n = n + 1 if not ok then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local function list(tn) return scene:call("findComponents(System.Type)", sdk.typeof(tn)) end
local function addr(o) return type(o) == "userdata" and o:get_address() or o end
local function same(a, b, size)
    for i = 1, size do if addr(a[i]) ~= addr(b[i]) then return false end end
    return true
end
local arr = nil
for _ = 1, 20 do arr = list("app.LevelFlowController") if arr.get_elements then break end end
-- (such an object can't be made on demand: a stand-in with what it has, call but no get_elements)
local function plain_of(a) return { call = function(_, ...) return a:call(...) end } end
local plain = plain_of(arr)
local want, got = arr:get_elements(), coop8_elements(plain)
check("components: as many", #want > 0 and #got == #want, #got .. " of " .. #want)
check("components: the same, in order", same(got, want, #want))
check("a normal list", same(coop8_elements(arr), want, #want))
check("no list", coop8_elements(nil) == nil)
-- numbers, and an array with empty places at its end (a List's own array)
local ints = sdk.create_managed_array("System.Int32", 3):add_ref()
ints:call("Set", 0, 7) ints:call("Set", 1, 8) ints:call("Set", 2, 9)
local e = coop8_elements(plain_of(ints))
local w = ints:get_elements()
check("numbers read as the normal way reads them", #e == 3 and type(e[1]) == type(w[1]) and e[2]:get_type_definition():get_full_name() == "System.Int32" and e[2]:get_field("mValue") == 8, type(e[1]) .. " " .. type(w[1]))
local holes = sdk.create_managed_array("System.Object", 3):add_ref()
holes:call("Set", 1, arr)
local h = coop8_elements(plain_of(holes))
local hw = holes:get_elements()
check("empty places, as the normal way", #h == #hw and (h[1] == nil) == (hw[1] == nil) and (h[3] == nil) == (hw[3] == nil), #h .. " " .. #hw)
check("empty places stay empty, the rest in its place", h[1] == nil and h[2] ~= nil and h[3] == nil, tostring(h[1]) .. " " .. tostring(h[2]))
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
