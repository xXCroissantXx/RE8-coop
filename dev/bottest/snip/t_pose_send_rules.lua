-- t_pose_send_rules.lua (dev test, pure): a first-person game doesn't stream its body's pose in a scripted move (owner
-- 2026-12-21: "make sure third person animations are always played on the friends body even if they are playing in
-- first person"). In a move that takes the body over (crawls, closets, ladders, pushes, grabs) the mover's game sends
-- its body's joints ("posec"), and the friend's game puts them over the move's own clip. A first-person game turns its
-- body and arms for its camera (30-60 degrees at the hips and hands), so its joints go as "posef", put on only while the
-- move's clip isn't playing in the friend's game yet (review 2026-12-21: the body stood idle, gliding, until the clip
-- list had loaded). And the clip that comes in late starts where the friend is in it.
local send = coop8_ghost_pose_send
local take, start = coop8_ghost_pose_take, coop8_ghost_ext_start
if not (send and take and start) then return "FAIL coop8_ghost_pose_send / pose_take / ext_start missing" end
local out, bad = {}, 0
local function check(what, got, want)
    if got ~= want then bad = bad + 1 end
    out[#out + 1] = string.format("%s %s: %s (want %s)", got == want and "PASS" or "FAIL", what, tostring(got), tostring(want))
end
-- send(jacked, in_tail, first_person, test)
check("third person, in a move", send(true, false, false, false), "posec")
check("third person, just out of a move (the tail)", send(false, true, false, false), "posec")
check("third person, no move", send(false, false, false, false), nil)
check("first person, in a move", send(true, false, true, false), "posef")
check("first person, just out of a move", send(false, true, true, false), nil)
check("first person, no move", send(false, false, true, false), nil)
check("the stream's own test, third person", send(false, false, false, true), "posec")
check("the stream's own test, first person", send(false, false, true, true), "posec")
check("view not known yet (nil): as third person", send(true, false, nil, false), "posec")
-- take(kind, the friend is in a move, the move's clip plays here)
check("a third-person pose, clip playing", take("posec", true, true), true)
check("a first-person pose, the clip not in yet", take("posef", true, false), true)
check("a first-person pose, the clip playing", take("posef", true, true), false)
check("a first-person pose after the move", take("posef", false, false), false)
-- start(s since the clip was named, the drawing's delay, the clip's last frame)
check("list already here", start(0.05, 0.15, 90), 0)
check("list in after 1.15 s", math.floor(start(1.15, 0.15, 90) + 0.5), 60)
check("list in after the clip is over", start(9, 0.15, 90), 89)
check("clip length unknown", math.floor(start(1.15, 0.15, nil) + 0.5), 60)
-- the arms and the stowed gun
local file = coop8_weapons_file_giveup
check("a gun's file: 10 looks", file and file(10), false)
check("a gun's file: 60 looks", file and file(60), true)
return (bad == 0 and "PASS all" or ("FAIL " .. bad)) .. string.char(10) .. table.concat(out, string.char(10))
