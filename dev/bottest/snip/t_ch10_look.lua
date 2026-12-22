-- t_ch10_look.lua (bot test, 2026-12-22): in Shadows of Rose you play Rose, so a friend who picked nobody ("ethan", the
-- story's own player) is Rose there; a picked character stays. Live in Rose's story: the friend's body is built as Rose.
local bad = {}
local f = coop8_ghost_look_for
if type(f) ~= "function" then return "FAIL coop8_ghost_look_for missing" end
for _, c in ipairs({ { "ethan", false, "ethan" }, { "ethan", true, "rose" }, { "chris_coat", true, "chris_coat" }, { "rose", false, "rose" }, { "heisenberg", true, "heisenberg" } }) do
    if f(c[1], c[2]) ~= c[3] then bad[#bad + 1] = c[1] .. " " .. tostring(c[2]) .. " -> " .. tostring(f(c[1], c[2])) end
end
local ch = tostring(coop8_current_chapter and coop8_current_chapter())
local rose = coop8_rose_chapter(ch)
local st = coop8_ghost_look_state()
local want = rose and "rose" or "ethan"
if #bad > 0 then return "FAIL " .. table.concat(bad, ", ") end
if st.key ~= want and (st.key == "ethan" or st.key == "rose") then return "FAIL in " .. ch .. " the friend's look is " .. tostring(st.key) end
if rose and st.built_as and st.built_as ~= st.key then return "FAIL built as " .. tostring(st.built_as) .. ", want " .. st.key .. " (failed " .. tostring(st.failed) .. ")" end
return "PASS (" .. ch .. ": " .. tostring(st.key) .. ", built as " .. tostring(st.built_as) .. ")"
