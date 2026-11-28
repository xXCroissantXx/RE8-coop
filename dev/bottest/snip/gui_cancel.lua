-- gui_cancel.lua (dev only): while GC.on, GUIManager.isInputRequestedMouseCancel answers true (a "back" click for
-- whatever menu asks): closes a menu a story event opened in a bot copy (the barn's end map, 2026-11-28).
GC = GC or { on = false, n = 0 }
if not GC.hooked then
    GC.hooked = true
    local m = sdk.find_type_definition("app.GUIManager"):get_method("isInputRequestedMouseCancel")
    sdk.hook(m, function(args) end, function(r)
        if GC.on then GC.n = GC.n + 1 return sdk.to_ptr(1) end
        return r
    end)
end
return "gui cancel ready"
