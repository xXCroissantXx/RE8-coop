-- look_show.lua (dev tool, changes only the friend's body in this copy): put another character on the friend's body.
--   CS_PARTS = { "character/ch/ch10/0600/0600/ch10_0600_body", ... } (lowercase paths from the file list, no extension)
--   1. every part's .mesh and .mdf2 is requested (references kept in CS.res), 2. each frame a fresh hidden object checks
--   whether every mesh has joints yet (at most CS_WAIT s, default 8), 3. the friend's own parts (coop8_friend*) are
--   hidden and one object per part is tied to the friend's root joints (SameJointsConstraint), as coop8_ghost.lua
--   builds its parts. CS.result when done. CS_RESTORE = true: remove the parts, show Ethan again.
local function safe(f, ...) local ok, r = pcall(f, ...) if ok then return r end end
local scene = sdk.call_native_func(sdk.get_native_singleton("via.SceneManager"), sdk.find_type_definition("via.SceneManager"), "get_CurrentScene")
local root = scene:call("findGameObject(System.String)", "coop8_friend")
if not root then return "no friend's body here" end
local rtr = root:call("get_Transform")
local create = sdk.find_type_definition("via.GameObject"):get_method("create(System.String, via.Folder)")
local folder = root:call("get_Folder")
local function ethan(show)
    for _, tr in ipairs(scene:call("findComponents(System.Type)", sdk.typeof("via.Transform")):get_elements()) do
        local go = safe(tr.call, tr, "get_GameObject")
        local n = go and safe(go.call, go, "get_Name")
        if n and n:find("^coop8_friend") then
            local m = safe(go.call, go, "getComponent(System.Type)", sdk.typeof("via.render.Mesh"))
            if m then pcall(m.call, m, "set_Enabled", show) end
        end
    end
end
if _G.CS then for _, go in ipairs(CS.made or {}) do pcall(go.call, go, "destroy", go) end end
if CS_RESTORE then CS = nil ethan(true) return "restored Ethan" end
local ME = { t0 = os.clock(), res = {}, made = {}, parts = CS_PARTS or {} }
CS = ME
for _, p in ipairs(ME.parts) do
    for _, ext in ipairs({ { "via.render.MeshResource", ".mesh" }, { "via.render.MeshMaterialResource", ".mdf2" } }) do
        local r = sdk.create_resource(ext[1], p .. ext[2])
        if r then r:add_ref() ME.res[#ME.res + 1] = r end
    end
end
local function joints_of(p)
    local n = 0
    local go = create:call(nil, "coop8_charshow_probe", folder)
    if not go then return 0 end
    go = go:add_ref()
    pcall(function()
        go:call("set_DrawSelf", false)
        local m = go:call("createComponent(System.Type)", sdk.typeof("via.render.Mesh"))
        m:call("setMesh", sdk.create_resource("via.render.MeshResource", p .. ".mesh"):create_holder("via.render.MeshResourceHolder"))
        local js = go:call("get_Transform"):call("get_Joints")
        n = js and #js:get_elements() or 0
    end)
    pcall(go.call, go, "destroy", go)
    return n
end
local function build()
    ethan(false)
    local o = {}
    for i, p in ipairs(ME.parts) do
        local ok, err = pcall(function()
            local go = create:call(nil, "coop8_charshow_" .. i, folder):add_ref()
            local m = go:call("createComponent(System.Type)", sdk.typeof("via.render.Mesh")):add_ref()
            m:call("setMesh", sdk.create_resource("via.render.MeshResource", p .. ".mesh"):create_holder("via.render.MeshResourceHolder"))
            m:call("set_Material", sdk.create_resource("via.render.MeshMaterialResource", p .. ".mdf2"):create_holder("via.render.MeshMaterialResourceHolder"))
            safe(m.call, m, "set_DrawDefault", true); safe(m.call, m, "set_DrawShadowCast", true)
            local cs = go:call("createComponent(System.Type)", sdk.typeof("via.render.ComputeSkinning"))
            if cs then cs:add_ref() end
            local tr = go:call("get_Transform")
            tr:call("set_Parent", rtr)
            pcall(tr.call, tr, "set_LocalPosition", Vector3f.new(0, 0, 0))
            pcall(tr.call, tr, "set_LocalRotation", Quaternion.new(1, 0, 0, 0))
            tr:call("set_SameJointsConstraint", true)
            ME.made[#ME.made + 1] = go
            local js = tr:call("get_Joints")
            o[#o + 1] = string.format("%s %d", p:gsub("^.*/", ""), js and #js:get_elements() or 0)
        end)
        if not ok then o[#o + 1] = p:gsub("^.*/", "") .. " ERR " .. tostring(err) end
    end
    return table.concat(o, ", ")
end
re.on_frame(function()
    if CS ~= ME or ME.result then return end
    local now = os.clock()
    if ME.next and now < ME.next then return end
    ME.next = now + 0.25
    local missing = {}
    for _, p in ipairs(ME.parts) do if joints_of(p) == 0 then missing[#missing + 1] = p:gsub("^.*/", "") end end
    if #missing == 0 or now - ME.t0 > (CS_WAIT or 8) then
        ME.result = string.format("loaded in %.1f s%s; parts: %s", now - ME.t0,
            #missing > 0 and (" (NOT loaded: " .. table.concat(missing, ",") .. ")") or "", build())
    end
end)
return "requested " .. #ME.parts .. " parts"
