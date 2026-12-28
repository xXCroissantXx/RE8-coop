"""run_tests.py (dev only): run the snip/t_*.lua tests in a RUNNING bot copy and print one line each.

    python -I run_tests.py B                 (every test below, in order)
    python -I run_tests.py B t_door_push ... (just these)

A test returns its PASS / FAIL line at once, or "running ..." and puts it in <GLOBAL>.result a few seconds later
(read here). Some need a place (WARP: the bot is moved there first) or another bot in the game (the friend's body).
Bot B's usual setup: first person, save slot 3 (load_slot.py B 3), bot A connected (in third person for the body's
parts: tps_continue.py A 3).
"""
import os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v8bots  # noqa: E402

SPAWN = (26.75, -34.33, 91.6)            # slot 3: the house the save starts in (doors around)
CAGE_FAR = (38.0, -34.0, 106.0)          # slot 3, 38 m from cage 002 (not live there), 40 m from cage 020 (live)
# name, result global (None: answers at once), longest wait (s), place (None: where the bot is)
TESTS = [
    ("t_fp_guard", None, 0, None), ("t_crouch", None, 0, None), ("t_edone_event", None, 0, None), ("t_mold_rules", None, 0, None), ("t_mask_rules", None, 0, None), ("t_spawn_retry_rules", None, 0, None), ("t_put_away_rule", None, 0, None),
    ("t_spawn_busy_ask", None, 0, None), ("t_story_warp_rules", None, 0, None), ("t_lift_rules", None, 0, None), ("t_rocket_rules", None, 0, None), ("t_only_body", None, 0, None),
    ("t_pending_done", None, 0, None), ("t_jack_match", None, 0, None), ("t_scene_hide", None, 0, None),
    ("t_scene_rule", None, 0, None), ("t_chapter_wait", None, 0, None), ("t_chapter_back", None, 0, None),
    ("t_enemy_handover", None, 0, None), ("t_enemy_aggro", None, 0, None), ("t_enemy_down", None, 0, None), ("t_enemy_kill_lands", None, 0, None), ("t_enemy_rescue", None, 0, None), ("t_goto_safe", None, 0, None), ("t_ghost_parts_fmt", None, 0, None), ("t_join_allows", None, 0, None),
    ("t_puppet_anim", "TPA", 10, None), ("t_puppet_layers", "TPL", 10, None), ("t_gun_cache", "TGC", 12, None),
    ("t_fp_live", None, 0, SPAWN), ("t_crouch_live", None, 0, None), ("t_ghost_parts", None, 0, None),
    ("t_long_action", "TLA2", 14, None), ("t_blink", "TBL", 14, None),
    ("t_door_near", "TDN", 16, SPAWN), ("t_door_noecho", "TNE", 12, None), ("t_door_noecho_near", "TNN", 44, SPAWN),
    ("t_door_openzero", "TDO2", 10, None),
    # (t_lockin from the house: our player must be over LOCKIN_ME, 12 m, from its door - left where the door tests put
    # it, it was 6 m away once, 2026-12-02, and rightly not moved)
    ("t_door_push", "TDP2", 12, None), ("t_lockin", "TLI", 8, SPAWN),
    ("t_gimmick_pe", "TGP", 22, (4.0, -34.6, 85.0)), ("t_pe_noback", "TNB", 6, None),
    ("t_plank_break", "TPB", 8, (108.5, -2.0, -44.5)), ("t_jack_prop", None, 0, (108.5, -2.0, -44.5)),
    ("t_no_chapter_jump", "TNJ", 26, SPAWN),
    # review fixes 2026-11-29 (instant)
    ("t_scene_other", None, 0, None), ("t_ch3122_names", None, 0, None), ("t_join_hits", None, 0, None), ("t_enemy_ids", None, 0, None), ("t_check_log", None, 0, None), ("t_door_twins", None, 0, None), ("t_done_copy", None, 0, None), ("t_ch10_names", None, 0, None), ("t_ch10_look", None, 0, None), ("t_join_hostchapter", None, 0, None), ("t_goals_follow", None, 0, None),
    ("t_eresync_validate", None, 0, None), ("t_slot_resync_memory", None, 0, None), ("t_menu_not_play", None, 0, None),
    # sessions and menus (v0.4, instant)
    ("t_forcerole", None, 0, None), ("t_f9_session", None, 0, None), ("t_lobby_members", None, 0, None), ("t_lobby_paging", None, 0, None), ("t_stage_stagger", None, 0, None), ("t_resync_props", "TRP", 8, None), ("t_link_files", None, 0, None), ("t_props_read", None, 0, None), ("t_lobby_ready_gate", None, 0, None), ("t_lobby_dropin", None, 0, None), ("t_world_forget", None, 0, None), ("t_lobby_page", None, 0, None), ("t_menu_wheel", "TMW", 12, None), ("t_stage_bodies", "TSB", 90, None), ("t_stage_idle", "TSI", 120, None), ("t_stage_tags", "TST", 25, None), ("t_lobby_view_click", "TVC", 30, None), ("t_lobbyui", "TLU", 45, None), ("t_lobbyscene", "TLS", 150, None), ("t_lobby_look", None, 0, None), ("t_stage_lobby_only", None, 0, None), ("t_quick_join", "TQJ", 8, None), ("t_cursor_keep", None, 0, None),
    # from the RE4 co-op mod 1.1's ideas (2026-12-26): enemy strength, results, the vote to skip, room codes, the lobby's picture;
    # live: t_tough.py, t_mercs_results.py, t_vote.py, t_code_steam.py, t_place_live.py
    ("t_tough_rules", None, 0, None), ("t_tough_menu", None, 0, None), ("t_results_rules", None, 0, None), ("t_vote_rules", None, 0, None), ("t_split_rules", None, 0, None), ("t_split_pads_rules", None, 0, None), ("t_split_lobby", None, 0, None), ("t_vote_menu", None, 0, None),
    ("t_lobby_code", None, 0, None), ("t_place_rules", None, 0, None), ("t_review_1226", None, 0, None), ("t_page_fits", None, 0, None),
    # review minors 2026-11-29 (M3 M6 M8 M9 M11 M13; M6 / M13 are cases in t_scene_rule / t_fp_guard)
    ("t_out_in_scene", "TOS", 4, None), ("t_gun_player", "TGP2", 6, None), ("t_body_lost", "TBL", 22, None), ("t_door_sp", "TDS", 8, SPAWN),
    # parties of up to 4 (2026-12-22): friends 2 and 3 beside the real one, by a made-up receive file
    ("t_friends_rx", "TFR", 60, None), ("t_friends_world", None, 0, None), ("t_friends_enemies", None, 0, None),
    ("t_hello_retry", "THR", 48, None),
    # hanging item cages (2026-11-30). A cage breaks once per loaded save, so they take turns on a fresh slot 3, with
    # bot A at the house: B's t_cage_pending (cage 002, out of reach at CAGE_FAR, then B comes back to the house) and
    # t_cage_recv (cage 020, live at CAGE_FAR); then A's t_cage_send (A's cage 002, live from the house; nothing came
    # back from B, so it's still whole there); t_cage_resync on both after.
    ("t_cage_pending", "TCP", 20, CAGE_FAR), ("t_cage_recv", "TCR", 6, CAGE_FAR), ("t_cage_send", "TCS", 6, None),
    ("t_cage_resync", None, 0, None),
    # characters (2026-11-30): each player picks who the other sees them as; the friend's pick dresses their body here
    ("t_look_list", None, 0, None), ("t_look_menu", None, 0, None), ("t_look_send", "TLS", 6, None),
    ("t_look_recv", "TLR", 34, None), ("t_look_rebuild", "TLB", 32, None), ("t_look_guns", "TLG", 160, None),
    ("t_look_self", "TLSF", 18, None),
    # each player's real guns on their character (2026-11-30, owner: "not the guns I actually have"; third person)
    ("t_self_guns", "TSG", 38, None),
    # Rose's and Heisenberg's hair coloured (their hair materials have none of their own; owner 2026-11-30)
    ("t_look_hair", "TLH", 66, None),
    # a character's body under a weapon type its own clips haven't (Rose with the knife) plays Ethan's and shows
    # (suite 2026-12-02: never ready, built again every 20 s)
    ("t_look_knife", "TLK", 20, None), ("t_look_knife_hold", "TKH", 20, None), ("t_look_knife_rebuild", "TKR", 60, None), ("t_ghost_half_build", "TGH", 25, None),
    # Heisenberg's and Chris's coats move with their chain (owner 2026-12-05, the friend's video), on the friend's body
    # and our own, and hold still while paused: t_coat_follow.py [look] [self] and t_coat_pause.py [look] (two bots);
    # paused, the bones the coat turns grew without end (Heisenberg's coat 10^38 m away, then NaN, in 4 s)
    ("t_coat_still", None, 0, None),
    # a body built again starts with no stance of its own (review 2026-12-02: "jog" kept, it jogged on as the friend walked)
    ("t_ghost_rebuild_stance", "TGRS", 32, None),
    # v0.5.3 (playtest 2026-11-30): only key items handed over; our scenes shared only when they can be skipped;
    # joining a host who plays starts our game; a friend's story step behind ours is dropped, never jumped back to
    ("t_item_handover", None, 0, None), ("t_scene_share", None, 0, None), ("t_join_action", None, 0, None),
    ("t_flow_step", None, 0, None), ("t_flow_back", "TFB", 6, None),
    # our character's head hidden when the camera is at it, Chris (tactical gear)'s eyes; the baby in both arms in first person
    ("t_self_head", "TSH", 20, None), ("t_fp_carry_pose", "TFC", 4, None),
    # third person walks while aiming at first person's pace (owner 2026-12-01: "the third person walking speed should
    # be matched to first person"); a first-person game is left as it is
    ("t_tps_pace", "TTP", 7, None),
    # a friend's "down" with no "up" after it doesn't hold them down for good; a downed game that loads says "up"
    # (2026-12-01 suite: bot A loaded while down, bot B kept it down 10 min)
    ("t_revive_lost_up", "TRLU", 4, None),
    # lycan grabs on the other screen (owner 2026-11-30: "the lychan grab animations are not syncs between games"): a
    # copy stuck off its line (a roof) is warped there; a held enemy's pose ("ep" lines) is put on our copy; streamed
    # poses (the friend's body, a held enemy) are blended, not stepped ("the animations for the other person being
    # grabbed appear jittery"). t_puppet_pose needs an enemy the friend's game runs and SKIPs without one; the barn
    # fight's live checks are t_barn_unstick.py, t_grab_view.py and t_barn_follow.py (two bots, the latest save).
    # the enemies' scan from one frame never taken for the next, whatever clock its caller passes (review 2026-12-02:
    # the ghost's frame clock against an os.clock stamp read as "this frame")
    ("t_enemy_scan_frames", "TESF", 3, None), ("t_enemy_confirm", None, 0, None), ("t_look_turns", None, 0, None), ("t_door_confirm", None, 0, None), ("t_ev_in_place", None, 0, None), ("t_ev_spread", None, 0, None),
    ("t_enemy_unstick", None, 0, None), ("t_enemy_pose_fmt", None, 0, None), ("t_pose_interp", None, 0, None), ("t_enemy_lines", None, 0, None), ("t_puppet_root_restore", None, 0, None), ("t_puppet_offplay", "TPO", 3, None), ("t_enemy_jaw_retry", "TJR", 3, None),
    ("t_ghost_pose_smooth", "TGS", 6, None), ("t_puppet_pose", "TPP", 6, None),
    # the streamed pose (closets, crawling, ladders, grabs) steps by the game's frame time, as the body does, through
    # stalls too (v0.5.8: it was put on by os.clock() just before the drawing, 0.87-1.14 of the frame's time; then by
    # the frame clock, which jumped at a stall)
    ("t_pose_even", "TPE", 9, None),
    # the enemy copies drawn at the friend's body's moment, through stalls too (v0.5.8: by os.clock() before the
    # drawing; then by the frame clock, which jumped at a stall)
    ("t_enemy_draw_clock", "TEDC", 5, None),
    # the friend's arms fade in and out by the game's frame time, through stalls too (v0.5.8: by os.clock() in
    # re.on_frame; then by the frame clock, which jumped at a stall)
    ("t_upper_fade_even", "TUF", 18, None),
    # the frame clock never steps back after a hitch the game makes up (v0.5.8: put back on the wall, 5-16 ms back)
    ("t_frame_clock_step", None, 0, None),
    # the friend's body, pose, arms and the enemy copies move with the world through a stall the game makes up (up to
    # 0.78 s), and jump only with it when the game drops the time (v0.5.8: by the frame clock, put on the wall at the
    # stall - ahead by it in one frame, then at half the world's speed while the game made it up); under long frames
    # (below ~30 fps the game drops ~0.8 s every few seconds) they keep the wall's pace, with no jump and no lurch
    ("t_draw_clock_step", None, 0, None),
    # an extra layer the runner stops (a lycan's roar, layer 3) is let go on our copy, its blend the runner's ("the
    # lycan would slide some times tposing in the ground": layer 3 held on a roar's crouched last frame)
    ("t_puppet_layers_release", "TLR", 5, None),
    # discarded items go to the friend (2026-11-30): on their ground when their area can drop it, else in their bag
    ("t_drop_rules", None, 0, None), ("t_drop_recv", "TDR", 32, None), ("t_drop_send", "TDS", 6, None),
    ("t_drop_back", "TDB", 10, None), ("t_drop_cancel", "TDC", 10, None),
    # the world check (2026-12-07): every saved world record compared with the friend's and fixed
    ("t_check_census", None, 0, None),
    ("t_check_rules", None, 0, None),
    ("t_check_menu", None, 0, None),
    # your Lei, weapons and upgrades kept across worlds; Lei and treasures each your own (2026-11-30)
    ("t_kit_rules", None, 0, None), ("t_kit_unread", None, 0, None),
    # Give an item (2026-11-30): what's offered and refused
    ("t_give_rules", None, 0, None), ("t_give_menu", None, 0, None),
    # the friend marker (2026-11-30): when it shows and where
    ("t_marker", None, 0, None),
    # the Duke stays each game's own (2026-11-30, the castle save)
    ("t_merchant_own", None, 0, None),
    # a prop one player opens is opened in the other game too: its logic state, at rest, after our own player's
    # interaction, never a passage's (playtest 2026-11-30: a closet the owner opened showed open for the friend, who
    # still had to open it again; two bots: t_prop_logic.py). A game whose world restarts tells the friend's, which
    # forgets the old world's enemy marks (bots 2026-12-01: a lycan missing in one game after a load; t_eworld_load.py)
    ("t_prop_logic_rules", None, 0, None), ("t_door_event_rules", None, 0, None), ("t_slot_event_rules", None, 0, None), ("t_tool_clip_rules", None, 0, None), ("t_pose_send_rules", None, 0, None), ("t_eworld_forget", None, 0, None),
    ("t_eworld_kind", None, 0, None), ("t_enemy_recheck_rules", None, 0, None),
    # the friend's snapshots taken newest only: one that lands late isn't applied over newer ones (review 2026-12-02)
    ("t_snap_take", None, 0, None),
    # answering a friend's hello sends our whole state without the game standing still (2026-12-02: ~1 s)
    ("t_resync_fast", None, 0, None),
    # Tab in play with no inventory 1.5 s later logs what the game is blocking on (an inventory that wouldn't open after
    # rejoining, playtest 2026-11-30, never reproduced)
    ("t_inv_diag", "TID", 5, None),
    # playtest 2026-12-05: Chris's coat flare turned further every paused frame; joints looked up in an enemy's first
    # moments went stale (26550 game exceptions); a farmhouse step taken before the village's step that moves it
    # (Elena never came out); the friend's barn crash (the rallying lycan forced out, made a copy at once, pool asks)
    ("t_flare_pause", None, 0, None), ("t_ep_joint_stale", "TEJS", 3, None), ("t_flow_order", None, 0, None),
    ("t_crash_guards", None, 0, None), ("t_ev_restart", None, 0, None), ("t_tutorial_hold", None, 0, None),
    ("t_key_bundle", None, 0, None), ("t_pick_examine", "TPX2", 8, None), ("t_bag_update", "TBU", 16, None),
    # the friend's body too close to see, hidden (owner 2026-12-05; dev/bottest/snip/t_ghost_close.lua)
    ("t_ghost_close", "TGC2", 4, [(26.0, -34.33, 91.6), (28.0, -34.33, 95.6)]),
    # ... and while both players are in the same scripted move (the cellar's crawl, playtest 2026-12-05; two bots on
    # one lever: t_same_move_live.py)
    ("t_same_move", None, 0, None),
    # a game slower than real time is logged (owner 2026-12-05: first person faster than third; on the bots the two
    # keep the same pace, x_pace3): under 30 fps or with long stalls everything there goes slower than real time
    ("t_slow_game", None, 0, None),
    # the friend's samples across a pause in their sending (their load): no restart, each sample taken once (playtest
    # 2026-12-05: 26 "friend restarted" in a second after the friend loaded)
    ("t_rx_gap", None, 0, None),
    # the guest keeps up with the host's story: a button, and asking on its own (owner 2026-12-05)
    ("t_catch_up", None, 0, None),
    # the host's world for the guest (2026-12-15): the decisions, the copier, the menus; live: t_hostworld_play / _menu / _link.py
    ("t_own_items_rules", None, 0, None), ("t_drawer_rules", None, 0, None), ("t_hit_ours", None, 0, None), ("t_hurt_rules", None, 0, None), ("t_area_rules", None, 0, None), ("t_hit_sum", None, 0, None), ("t_hit_order", None, 0, None), ("t_mech_rules", None, 0, None), ("t_core_rules", None, 0, None), ("t_press_rules", None, 0, None), ("t_hostworld_rules", None, 0, None), ("t_hostworld_copy", "THC", 60, None), ("t_hostworld_join", None, 0, None),
    ("t_auto_menu_clock", None, 0, None), ("t_scene_free", None, 0, None),
    # the guest's co-op save in a real slot (2026-12-16): which slots may be written
    ("t_coopsave_rules", None, 0, None), ("t_coopsave_rose", None, 0, None), ("t_rose_start", None, 0, None), ("t_altar_rules", None, 0, None), ("t_altar_kept", None, 0, None), ("t_mark_rules", None, 0, None), ("t_mercs_rules", None, 0, None), ("t_hostworld_way", None, 0, None), ("t_menu_slot", None, 0, None), ("t_rose_items", None, 0, None), ("t_kit_rose", None, 0, None), ("t_coopsave_state", None, 0, None), ("t_coopsave_menu", None, 0, None),
    ("t_elements", None, 0, None),
    # a guest with no save at all (2026-12-16); live: t_nosave_join.py
    ("t_nosave_rules", None, 0, None), ("t_nosave_swap", "TNW", 60, None), ("t_nosave_start", None, 0, None), ("t_nosave_retry", None, 0, None), ("t_coopsave_host", None, 0, None), ("t_nosave_words", "TNWO", 10, None),
    ("t_chapter_newgame", None, 0, None), ("t_finished", None, 0, None),
    ("t_coopsave_write", "TCW", 60, None), ("t_coopsave_kit", "TCK", 90, None),
    # audit 2026-12-18 (after v0.5.16): one line per fix, see dev/audit/2026-12-18-ledger.md
    ("t_ev_seq", None, 0, None), ("t_modver", None, 0, None), ("t_enemy_gates", None, 0, None), ("t_revive_rules", None, 0, None), ("t_goals_rules", None, 0, None), ("t_scene_reset", None, 0, None), ("t_pool_cache", None, 0, None), ("t_joindone_role", None, 0, None), ("t_key_rules", None, 0, None), ("t_gift_back", None, 0, None), ("t_shot_line", None, 0, None), ("t_down_legs", None, 0, None), ("t_posec_finite", None, 0, None), ("t_door_resync", None, 0, None), ("t_door_keep", None, 0, None), ("t_roll_own", None, 0, None), ("t_supply_send", None, 0, None), ("t_jack_miss", None, 0, None), ("t_wep_joint", None, 0, None), ("t_carry_face", None, 0, None), ("t_carry_host_only", None, 0, None), ("t_fp_slots", None, 0, None), ("t_guard", None, 0, None), ("t_wres_text", None, 0, None), ("t_err_once", None, 0, None), ("t_check_retry", None, 0, None),
    # playtest 2026-12-19: story characters left to each game's story; the friend's body built only in play and
    # built again after 5 s unbound; our own Ethan meshes off again after a scene (third person, a character picked)
    ("t_story_chars", None, 0, None), ("t_window_shortcut", None, 0, None), ("t_stairs_shared", "TSS", 12, None), ("t_ghost_build_wait", None, 0, None), ("t_self_after_scene", "TSA", 8, None),
    # a gun we don't own whose bank has no clip 5 (the USM-AI, the Dragoon) posed with a clip it has
    ("t_gun_noclip5", "TGN", 12, None),
    # the friend's arms with Chris's bonus weapons this game doesn't own (Gyrojet 300, karambit 310)
    ("t_arm_types", "TAT", 12, None),
    # a key door the friend unlocked: its main switch (Off -> End), or the door can't be pressed here (castle slot 4)
    ("t_keydoor", "TKD", 10, None),
    # a prop's logic with no interaction, on a prop nobody presses (the lantern puzzle's hidden wall): shared as "#P"
    ("t_tree_key", None, 0, None), ("t_lobby_auto_new", None, 0, None), ("t_nopause_rule", None, 0, None), ("t_offset_window", None, 0, None), ("t_fp_sprint", None, 0, None), ("t_kill_ash", None, 0, None), ("t_cuffs", None, 0, None), ("t_edrop", None, 0, None), ("t_enemy_bar", None, 0, None),
]


# the doors some tests take (globals they read), for slot 3's house (2026-11-30): next to the bot, > 4 m from it, and
# 13-40 m from it for the lock-in pull (it needs our player > 12 m away). The bot's walker is off for the two that
# place our player: with the friend bot out of the house it warped ours behind the friend (no progress toward it for a
# few seconds), 38 m from the lock-in door before the test and, now and then, 21 m from the near door mid-test (2026-12-05)
SETUP = {
    "t_door_near": 'if BOT_WALK then BOT_WALK.follow2 = false end '
                   'NEAR_DOOR = "sm81_133_WoodDoor_00_Door_Dynamic@25.5,-34.3,91.9"',
    "t_door_noecho": 'NOECHO_DOOR = "sm81_133_WoodDoor_00_Door_Dynamic@19.1,-34.4,88.0"',
    "t_door_noecho_near": 'if BOT_WALK then BOT_WALK.follow2 = false end '
                          'NEAR_DOOR = "sm81_133_WoodDoor_00_Door_Dynamic@25.5,-34.3,91.9"',
    "t_lockin": 'if BOT_WALK then BOT_WALK.follow2 = false end LOCKIN_DOOR = "Door@11.7,-35.1,87.1"',
    # far warps: the bot's walker takes it back to its friend (> 30 m) before the test runs (BOT_WALK.follow2 off;
    # 2026-11-30, t_plank_break found no barricade with it on)
    "t_plank_break": 'if BOT_WALK then BOT_WALK.follow2 = false end',
    "t_jack_prop": 'if BOT_WALK then BOT_WALK.follow2 = false end',
    "t_cage_pending": 'if BOT_WALK then BOT_WALK.follow2 = false end '
                      'CP_ID = "Chapter2_1/st10_ItemSet_ResourceItem_Separetor_03/PropsSpawnInfo_ItemBoxHangingCage_002" '
                      'CP_NEAR = {23.6, -35.0, 90.8}',
    # (the friend bot follows to 2 m behind us, where our third-person camera is: hidden for real. Both stay put, 2026-12-22)
    "t_ghost_close": 'if BOT_WALK then BOT_WALK.follow2 = false end',
    "t_cage_recv": 'if BOT_WALK then BOT_WALK.follow2 = false end CR_ID = nil',
}


FRIEND_STAYS = {"t_ghost_close"}              # the friend bot doesn't follow during these


def run(c, name, glob, wait, place):
    other = "B" if c == "A" else "A"
    if name in FRIEND_STAYS:
        v8bots.lua(other, "if BOT_WALK then BOT_WALK.follow2 = false end return 1", 10)
    try:
        return run_one(c, name, glob, wait, place)
    finally:
        if "follow2 = false" in SETUP.get(name, ""):       # the bot follows its friend again for the next tests
            v8bots.lua(c, "if BOT_WALK then BOT_WALK.follow2 = true end return 1", 10)
        if name in FRIEND_STAYS:
            v8bots.lua(other, "if BOT_WALK then BOT_WALK.follow2 = true end return 1", 10)


def run_one(c, name, glob, wait, place):
    if name in SETUP:
        v8bots.lua(c, SETUP[name] + " return 1", 10)
    if isinstance(place, list):                            # several spots: the one farthest from the friend
        ok, r = v8bots.lua(c, "local s = coop8_friend_pos(os.clock(), 1) return s and s.px .. ' ' .. s.pz or ''", 10)
        f = [float(x) for x in str(r).split()] if ok else []
        place = max(place, key=lambda p: (p[0] - f[0]) ** 2 + (p[2] - f[1]) ** 2) if len(f) == 2 else place[0]
    if place:
        v8bots.lua(c, "return tostring(B.warp(%f, %f, %f))" % place, 10)
        time.sleep(5)
    ok, r = v8bots.lua(c, open(os.path.join(HERE, "snip", name + ".lua"), encoding="utf-8").read(), 30)
    r = str(r)
    if not ok:
        return "ERROR " + r
    if r.startswith("PASS") or r.startswith("FAIL") or r.startswith("SKIP") or not glob:
        return r
    end = time.time() + wait + 10
    while time.time() < end:
        time.sleep(1)
        ok, res = v8bots.lua(c, "return tostring(%s and %s.result)" % (glob, glob), 10)
        if ok and str(res) not in ("nil", "false"):
            return str(res)
    return "TIMEOUT (" + r + ")"


def main(argv):
    c = argv[1]
    want = argv[2:]
    rows = []
    for name, glob, wait, place in TESTS:
        if want and name not in want:
            continue
        res = run(c, name, glob, wait, place)
        rows.append((name, res))
        print(f"{name}: {res[:300]}", flush=True)
    # a result is "PASS ...", or "<tag> PASS ..." (TSO PASS, TF9 PASS...); SKIP is counted apart
    def verdict(r):
        m = re.match(r"^(?:[A-Z0-9]+ )?(?:\d+ )?(PASS|FAIL|SKIP)", r)
        return m.group(1) if m else "ERROR"
    counts = {}
    for _, r in rows:
        counts[verdict(r)] = counts.get(verdict(r), 0) + 1
    print(f"== {counts.get('PASS', 0)}/{len(rows)} PASS, {counts.get('SKIP', 0)} SKIP, "
          f"{counts.get('FAIL', 0)} FAIL, {counts.get('ERROR', 0)} ERROR / TIMEOUT")
    return 0 if counts.get("PASS", 0) + counts.get("SKIP", 0) == len(rows) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
