-- _angie.lua (dev only): Angie (Chapter2_3) as this game has her. AN_DO = "stab": our player presses her prompt (go beside her first)
local out = {}
local function s(f, ...) local ok, r = pcall(f, ...) if ok then return r end return "ERR" end
for id, e in pairs(coop8_enemies.tracked) do
    if id:find("em1370", 1, true) and coop8_alive(e.go) then
        local core
        for _, c in ipairs(coop8_elements(e.go:call("get_Components"))) do
            if c:get_type_definition():get_full_name() == "app.Em1370.Em1370Think" then core = c:get_field("Core") end
        end
        if core then
            local st, think = core:get_field("Status"), core:get_field("Think")
            local p, me = e.go:call("get_Transform"):call("get_Position"), B.player():call("get_Transform"):call("get_Position")
            local it = core:get_field("Interact")
            local ig = it and s(it.call, it, "get_GameObject")
            if AN_DO == "stab" and it then
                AN_DO = nil
                local n = it
                if it:get_type_definition():get_full_name():find("InteractBasic", 1, true) then n = s(ig.call, ig, "getComponent(System.Type)", sdk.typeof("app.InteractNormal")) end
                out[#out + 1] = "pressed " .. tostring(n and n ~= "ERR" and s(n.call, n, "OnSuccessInteract(via.GameObject)", B.player()))
            end
            out[#out + 1] = string.format("%s count=%s stabbed=%s sit=%s time=%.0f/%s copy=%s d=%.1f at %.1f,%.1f,%.1f interact=%s on=%s act=%s", id:match("[^/]+$"),
                tostring(core:get_field("<stabbedStatus>k__BackingField")), tostring(st:get_field("<isStabbed>k__BackingField")), tostring(st:get_field("<isSitDownState>k__BackingField")),
                tonumber(core:get_field("SearchTimer")) or -1, tostring(core:get_field("SearchTimeMax")), tostring(coop8_enemies.puppets[id] ~= nil), (p - me):length(), p.x, p.y, p.z,
                it and it:get_type_definition():get_name() or "-", ig and tostring(s(ig.call, ig, "get_DrawSelf")) or "-", tostring(e.act or "-"))
        end
    end
end
local f = coop8_story_flows() local o = {} for k, v in pairs(f) do o[#o + 1] = k .. "=" .. tostring(v) end
return table.concat(out, " ; ") .. " | " .. table.concat(o, " ") .. " | " .. table.concat(coop8_running_scene_names(), ",")
