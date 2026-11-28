-- coop8_dev.lua: DEV / BOT-TEST ONLY research bridge for village-coop. NEVER ship this in a release.
--
-- Two ways in, both files written by the developer's own runner on this PC (nothing comes from the network):
--   * coop8_req.lua, first line "--id <n>": run once per new id, in pcall; the result goes to coop8_resp.txt as
--     "id <n>\n" .. ("OK\n" or "ERR\n") .. tostring(result). The runner waits for its id.
--   * coop8_run.lua (older one-off snippets): run when its text changes, result in coop8_run_out.txt.
-- Snippets share the global table `bot` for state between requests.

bot = bot or {}
local last_id, last_src = nil, nil
local last_check = 0

local function run_chunk(src, name)
    local chunk, err = load(src, name, "t", _ENV)
    if not chunk then return false, "COMPILE: " .. tostring(err) end
    return pcall(chunk)
end

re.on_frame(function()
    local now = os.clock()
    if now - last_check < 0.05 then return end
    last_check = now
    local req = fs.read("coop8_req.lua")
    if req and req ~= "" then
        local id = req:match("^%-%-id (%S+)")
        if id and id ~= last_id then
            last_id = id
            local ok, res = run_chunk(req, "coop8_req")
            fs.write("coop8_resp.txt", "id " .. id .. "\n" .. (ok and "OK\n" or "ERR\n") .. tostring(res))
        end
    end
    local src = fs.read("coop8_run.lua")
    if src and src ~= "" and src ~= last_src then
        last_src = src
        local ok, res = run_chunk(src, "coop8_run")
        fs.write("coop8_run_out.txt", (ok and "OK\n" or "RUNTIME ERROR: ") .. tostring(res))
    end
end)
