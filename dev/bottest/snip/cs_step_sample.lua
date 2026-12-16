-- cs_step_sample.lua (dev): every frame, the chapter and step coop8_coopsave_point reads; logs each change and what the flows said
CSS = { run = (CSS and CSS.run or 0) + 1, n = 0, odd = {}, last = nil, first = nil }
local S, RUN = CSS, CSS.run
re.on_frame(function()
    if CSS ~= S or S.run ~= RUN or S.stop then return end
    S.n = S.n + 1
    local ch, step = coop8_coopsave_point()
    local list = coop8_check_story()
    local a, b = tostring(ch):match("^Chapter(%d+)_?(%d*)$")
    local key = a and (b ~= "" and ("c%02d_%s_Main"):format(tonumber(a), b) or ("c%02d_Main"):format(tonumber(a)))
    local now = tostring(ch) .. " " .. tostring(step) .. " list " .. tostring(key) .. "=" .. tostring(list[key])
    S.first = S.first or now
    if now ~= S.last then
        local t = {}
        for k, v in pairs(coop8_story_flows() or {}) do if k:find("_Main$") then t[#t + 1] = k .. "=" .. v end end
        table.sort(t)
        if #S.odd < 40 then S.odd[#S.odd + 1] = S.n .. ": " .. now .. " {" .. table.concat(t, " ") .. "}" end
        S.last = now
    end
end)
return "sampling"
