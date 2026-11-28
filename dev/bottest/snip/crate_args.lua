-- crate_args.lua (dev only, read-only hooks): records the arguments of the crate break calls.
CA = CA or { log = {} }
if not CA.hooked then
    CA.hooked = true
    local function b(x) return (sdk.to_int64(x) & 0xFF) ~= 0 end
    local po = sdk.find_type_definition("app.PropsOrder")
    sdk.hook(po:get_method("PropsBreakSet"), function(args)
        local o = sdk.to_managed_object(args[2])
        local owner = o and o:get_field("Owner")
        CA.log[#CA.log + 1] = string.format("PropsBreakSet(%s,%s,%s,%s) owner=%s", tostring(b(args[3])), tostring(b(args[4])), tostring(b(args[5])), tostring(b(args[6])),
            tostring(owner and owner:call("get_Name")))
    end, function(r) return r end)
    sdk.hook(po:get_method("PropsSuccessGimmickSet"), function(args)
        CA.log[#CA.log + 1] = "PropsSuccessGimmickSet(" .. tostring(b(args[3])) .. ")"
    end, function(r) return r end)
    local pc = sdk.find_type_definition("app.PropsConfigure")
    sdk.hook(pc:get_method("OnPropsBreak"), function(args)
        local u = sdk.to_managed_object(args[3])
        CA.log[#CA.log + 1] = "OnPropsBreak hash=" .. tostring(u and u:get_field("RequestHash")) .. " t=" .. tostring(u and u:get_field("TimeCount"))
    end, function(r) return r end)
end
return "ok " .. #CA.log
