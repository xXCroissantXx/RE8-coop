-- input_rec.lua (dev only, read-only hooks): which InputUpdater methods are asked, with which id, while IR.on.
IR = IR or { seen = {} }
if not IR.hooked then
    IR.hooked = true
    local td = sdk.find_type_definition("app.Input.InputUpdater")
    for _, m in ipairs(td:get_methods()) do
        local nm = m:get_name()
        local np = m:get_num_params()
        if not nm:find("^%.") and not nm:find("^set_") and nm ~= "update" and nm ~= "lateUpdate" then
            pcall(sdk.hook, m, function(args)
                if not IR.on then return end
                local id = np >= 1 and (sdk.to_int64(args[3]) & 0xFFFFFFFF) or "-"
                local key = nm .. "/" .. np .. " " .. tostring(id)
                IR.seen[key] = (IR.seen[key] or 0) + 1
            end, function(r) return r end)
        end
    end
end
IR.dump = function()
    local o = {}
    for k, v in pairs(IR.seen) do o[#o + 1] = k .. " x" .. v end
    table.sort(o)
    return table.concat(o, "\n")
end
return "ok"
