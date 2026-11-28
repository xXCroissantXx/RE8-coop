local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end return nil end
local out = {}
local function dump(o, depth)
    local s = {}
    if not o then return "nil" end
    for _, f in ipairs(o:get_type_definition():get_fields()) do if not f:is_static() then
        local fv = safe(f.get_data, f, o)
        local ft = safe(function() return f:get_type():get_full_name() end) or "?"
        if type(fv) == "userdata" then fv = (safe(fv.call, fv, "ToString") or "obj") end
        s[#s + 1] = f:get_name() .. ":" .. ft .. "=" .. tostring(fv) end end
    return table.concat(s, "\n   ")
end
local m = sdk.get_managed_singleton("app.LevelFlowManager")
out[#out + 1] = "LevelFlowManager singleton " .. tostring(m)
local list = B.find_all("app.LevelFlowManager")
out[#out + 1] = "components " .. #list
m = m or list[1]
if m then out[#out + 1] = dump(m) end
local function dict(d)
    local entries = safe(d.get_field, d, "_entries") or safe(d.get_field, d, "entries")
    local rows = {}
    if entries then for _, e in ipairs(entries:get_elements()) do
        local k, v = safe(e.get_field, e, "key"), safe(e.get_field, e, "value")
        if k ~= nil then
            if type(k) == "userdata" then k = safe(k.call, k, "ToString") or "obj" end
            if type(v) == "userdata" then v = (safe(v.call, v, "ToString") or "obj") .. " {" .. dump(v):gsub("\n   ", ", ") .. "}" end
            rows[#rows + 1] = tostring(k) .. "\t" .. tostring(v)
        end end end
    table.sort(rows)
    return rows
end
if m then
    local d = safe(m.call, m, "get_ProgressiveNumberList") or safe(m.get_field, m, "<ProgressiveNumberList>k__BackingField")
    out[#out + 1] = "## numbers " .. tostring(d)
    if d then for _, r in ipairs(dict(d)) do out[#out + 1] = r end end
end
for _, tn in ipairs({ "app.LevelFlowController", "app.ProgressiveNoName" }) do
    local l = B.find_all(tn)
    out[#out + 1] = "## " .. tn .. " " .. #l
    for i, c in ipairs(l) do if i <= 40 then
        local go = c:call("get_GameObject")
        local f = safe(go.call, go, "get_Folder")
        out[#out + 1] = tostring(go:call("get_Name")) .. " @ " .. tostring(f and safe(f.call, f, "get_Path")) .. "\n   " .. dump(c)
    end end
end
fs.write("coop8_out.txt", table.concat(out, "\n"))
return #out
