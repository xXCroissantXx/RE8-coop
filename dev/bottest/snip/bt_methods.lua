local out = {}
for _, tn in ipairs({ "via.behaviortree.BehaviorTree", "via.behaviortree.CoreHandle", "via.behaviortree.TreeObject" }) do
    local td = sdk.find_type_definition(tn)
    out[#out + 1] = "## " .. tn .. " " .. tostring(td)
    if td then for _, m in ipairs(td:get_methods()) do
        local ps = {}
        for _, p in ipairs(m:get_param_types()) do ps[#ps + 1] = p:get_full_name() end
        out[#out + 1] = m:get_name() .. "(" .. table.concat(ps, ", ") .. ") -> " .. m:get_return_type():get_full_name()
    end end
end
return table.concat(out, "\n")
