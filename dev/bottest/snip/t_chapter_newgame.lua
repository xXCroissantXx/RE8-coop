-- t_chapter_newgame.lua (dev test, in play): the game starts Chapter 2_1 after the prologue with the call New Game uses
-- (SceneTransitionManager.requestNewGameJump, bots 2026-12-16). In play it is the story going on: a guest stays in the
-- host's world (or the guest's own saves would be written with it), keeps its co-op save, and the Lei/weapon record isn't
-- wiped. From the main menu it is a New Game. No jump is made. The state and its files are put back. Returns PASS/FAIL n/m.
local bad, n = {}, 0
local function check(what, got, want) n = n + 1 if got ~= want then bad[#bad + 1] = what .. ": " .. tostring(got) end end
local W, C, K, menu = coop8_hostworld, coop8_coopsave, coop8_kit, coop8_menu_player
local FILES = { "coop8_hostworld.txt", "coop8_coopsave_now.txt", "coop8_kit.txt", "coop8_kit_runs.txt" }
local was = { borrowed = W.borrowed, nosave = W.nosave, fresh_t = W.fresh_t, landing = W.landing, arm_t = W.arm_t, retry_t = W.retry_t }
local wasC, wasK, text = {}, { reset = K.reset, wanted = K.wanted, retry_t = K.retry_t, run = K.run }, {}
for _, k in ipairs({ "coop", "host", "slot", "alone", "landing", "from", "tell" }) do wasC[k] = C[k] end
for _, f in ipairs(FILES) do local ok, t = pcall(fs.read, f) text[f] = ok and t or nil end

local function set()
    W.borrowed, W.nosave = true, true
    C.coop, C.host, C.slot, C.alone = true, "2", 12, false
    K.reset, K.wanted = false, false
end
local function try(what, name, at_menu, stays)
    set()
    coop8_menu_player = function() return at_menu end
    local ok, e = pcall(function() coop8_hostworld_on_other_start(name) coop8_kit_on_jump(name:find("NewGame") and "new" or "load") end)
    coop8_menu_player = menu
    check(what .. ", ran", ok and "yes" or e, "yes")
    check(what .. ", the host's world", W.borrowed, stays)
    check(what .. ", no save", W.nosave, stays)
    check(what .. ", the co-op save", C.coop and C.slot, stays and 12 or false)
    if name:find("NewGame") then check(what .. ", the record wiped", K.reset == true, not stays) end
end
try("the story goes on", "requestNewGameJump", false, true)
try("the DLC's story goes on", "requestNewGameJumpCh10", false, true)
try("New Game at the menu", "requestNewGameJump", true, false)
try("a DLC save", "requestLoadGameJumpCh10", false, false)

W.borrowed, W.nosave, W.fresh_t, W.landing, W.arm_t, W.retry_t = was.borrowed, was.nosave, was.fresh_t, was.landing, was.arm_t, was.retry_t
for _, k in ipairs({ "coop", "host", "slot", "alone", "landing", "from", "tell" }) do C[k] = wasC[k] end
K.reset, K.wanted, K.retry_t, K.run = wasK.reset, wasK.wanted, wasK.retry_t, wasK.run
for _, f in ipairs(FILES) do if text[f] then pcall(fs.write, f, text[f]) end end
return (#bad == 0 and "PASS " or "FAIL ") .. (n - #bad) .. "/" .. n .. (#bad > 0 and " | " .. table.concat(bad, " | ") or "")
