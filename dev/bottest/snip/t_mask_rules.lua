-- t_mask_rules.lua: coop8_rose_mask_next(node, taken): the counter's next step when more masks are taken than it has counted.
local bad, out = {}, {}
local function want(n, got, w) out[#out + 1] = (got == w and "PASS " or "FAIL ") .. n .. " = " .. tostring(got) .. " (want " .. tostring(w) .. ")" if got ~= w then bad[#bad + 1] = n end end
local f = coop8_rose_mask_next
if not f then return "FAIL coop8_rose_mask_next is missing" end
want("the friend took the first", f("Zero", 1), "Get 1st")
want("one each", f("One", 2), "Get 2nd")
want("the last one", f("Two", 3), "Get 3rd")
want("all three gone, none counted: a step at a time", f("Zero", 3), "Get 1st")
want("counted already", f("One", 1), nil)
want("our own press counts before the mask is in the bag", f("One", 0), nil)
want("done", f("Three", 3), nil)
want("counting right now", f("Get 1st", 2), nil)
want("no tree yet", f(nil, 2), nil)
want("not read", f("Zero", nil), nil)
return (#bad == 0 and "PASS all" or "FAIL " .. table.concat(bad, "; ")) .. "\n" .. table.concat(out, "\n")
