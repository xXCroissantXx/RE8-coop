-- t_altar_rules.lua: the altar in Rose's castle (coop8_rose.lua): what one game tells of it, and the next step toward the friend's.
local bad, n = {}, 0
local function str(t) if type(t) ~= "table" then return tostring(t) end local k = {} for a, b in pairs(t) do k[#k + 1] = a .. "=" .. tostring(b) end table.sort(k) return table.concat(k, " ") end
local function want(name, got, w) n = n + 1 got = str(got) if got ~= w then bad[#bad + 1] = name .. ": " .. got .. " (want " .. w .. ")" end end
local S, M, X = coop8_rose_altar_say, coop8_rose_altar_merge, coop8_rose_altar_next
if not (S and M and X) then return "FAIL coop8_rose_altar_say / _merge / _next is missing" end
local none = { A = "None", B = "None", C = "None" }
local open = { A = "InteractCheck", B = "InteractCheck", C = "InteractCheck" }
-- told
want("untouched", S("Init", none), "nil")
want("the first press, its message still up", S("InitMessage", none), "nil")
want("opened", S("AllSuccessCheck", open), "1 -")
want("choosing a mask is nobody else's", S("AllSuccessCheck", { A = "ItemUseCheck", B = "InteractCheck", C = "InteractCheck" }), "1 -")
want("a wrong one", S("AllSuccessCheck", { A = "FailMask", B = "InteractCheck", C = "InteractCheck" }), "1 -")
want("one placed, as it shows", S("AllSuccessCheck", { A = "SetMask", B = "InteractCheck", C = "InteractCheck" }), "1 A")
want("two", S("AllSuccessCheck", { A = "End", B = "InteractCheck", C = "CameraReLerp" }), "1 AC")
want("all", S("EndItemUse", { A = "End", B = "End", C = "EndFromSave" }), "2 ABC")
want("the crystal taken", S("AllEnd", { A = "End", B = "End", C = "End" }), "3 ABC")
want("not read", S(nil, none), "nil")
-- merged: forward only
want("the first word", M(nil, "1 A"), "A=true stage=1")
want("two friends, a mask each", M({ stage = 1, A = true }, "1 C"), "A=true C=true stage=1")
want("an older word takes nothing back", M({ stage = 3, A = true, B = true, C = true }, "1 -"), "A=true B=true C=true stage=3")
want("not a word", M(nil, "x"), "nil")
want("nor this", M(nil, "9 A"), "nil")
-- the next step here
want("nothing told", X(nil, "Init", none), "nil")
want("opened there: open here, no zoom, all three free", X({ stage = 1 }, "Init", none), "A=InteractCheck B=InteractCheck C=InteractCheck Case=AllSuccessCheck")
want("opened there with one placed", X({ stage = 1, A = true }, "Init", none), "A=EndFromSave B=InteractCheck C=InteractCheck Case=AllSuccessCheck")
want("our own first press runs: wait (it frees all three at its end)", X({ stage = 1, A = true }, "InitMessage", none), "nil")
want("a mask placed there", X({ stage = 1, B = true }, "AllSuccessCheck", open), "B=EndFromSave")
want("... already here", X({ stage = 1, B = true }, "AllSuccessCheck", { A = "InteractCheck", B = "End", C = "InteractCheck" }), "nil")
want("... while we choose at that slot: wait", X({ stage = 1, B = true }, "AllSuccessCheck", { A = "InteractCheck", B = "ItemUseCheck", C = "InteractCheck" }), "nil")
want("... while we choose at another: not kept waiting", X({ stage = 1, B = true }, "AllSuccessCheck", { A = "ItemUseCheck", B = "InteractCheck", C = "InteractCheck" }), "B=EndFromSave")
want("all there: the masks, the rest comes by itself", X({ stage = 2, A = true, B = true, C = true }, "AllSuccessCheck", open), "A=EndFromSave B=EndFromSave C=EndFromSave")
want("... on its way", X({ stage = 3, A = true, B = true, C = true }, "CameraReLerp", { A = "End", B = "End", C = "End" }), "nil")
want("the crystal taken there", X({ stage = 3, A = true, B = true, C = true }, "EndItemUse", { A = "End", B = "End", C = "End" }), "Case=AllEnd")
want("... done", X({ stage = 3, A = true, B = true, C = true }, "AllEnd", { A = "End", B = "End", C = "End" }), "nil")
want("not read", X({ stage = 1 }, nil, none), "nil")
-- the props' own sharing leaves the masks alone, and never carries a camera or an open bag over
local O, W = coop8_gimmicks_shared_name, coop8_gimmicks_state_own
if not (O and W) then return "FAIL coop8_gimmicks_shared_name / _state_own is missing" end
want("a mask on the altar", O("sm90_116_MaskA_00"), "false")
want("another prop", O("sm82_010_Closet_04_PLOpen"), "true")
want("no prop", O("Ch10_PurificationShardCase"), "false")
want("a zoom", W("CameraZoom"), "true")
want("choosing an item", W("ItemUseCheck"), "true")
want("a finished one", W("End"), "false")
want("a check", W("InteractCheck"), "false")
want("an animation", W("sm80_075_Gimmick_Open"), "false")
return #bad == 0 and "PASS " .. n or "FAIL " .. #bad .. " of " .. n .. ": " .. table.concat(bad, "; ")
