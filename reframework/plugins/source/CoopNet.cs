// CoopNet.cs: Resident Evil Village co-op transport (REFramework C# source plugin), ported from Molded Together (RE7, MIT).
//
// Moves player state, events and enemy snapshots between two game instances. It
// touches no game API: the Lua scripts write what to send into reframework/data
// files and read what arrived from others (coopnet_tx.txt, coopnet_rx.txt), plus coopnet_command.txt for UI commands, coopnet_status.txt
// and coopnet_friends.txt for the window. It also makes the save backups.
//
// Modes (reframework/data/coopnet_config.json):
//   "echo":  send to our own socket on 127.0.0.1, so the ghost replays us
//            through the full network path. One PC, no firewall prompt.
//   "udp":   send to peerHost:peerPort. Needs a reachable port.
//   "steam": send to peerSteamId over Valve's relay (ISteamNetworkingMessages,
//            P/Invoked from the game's own steam_api64.dll). No port forwarding.
//   "bot":   a simulated friend (follow me / circle / stay) through the normal
//            receive path, with latency, jitter and loss. For testing alone.
//
// Up to 4 players (v0.29): friend 1 is peerSteamId, friends 2 and 3 are extraPeers. Every
// player sends to every other ("mesh"); a "R8P1" party packet with our friend list goes out
// every 3 s, so connecting to two friends links them to each other too. What came in is in one
// file, coopnet_rx.txt: "@S<k>" / "@E<k>" for friend k's samples and enemy snapshot, "@V" for
// events, those of friends 2 and 3 as "@2 <text>" / "@3 <text>".
//
// Packets:
//   "R8C2" player state, 64 bytes, little endian, ~30 a second, unreliable:
//     u32 seq | f64 senderTime | f32 px py pz | f32 qx qy qz qw
//     | u32 stance flags | u32 chapter | f32 ping echo | f32 lookYaw lookPitch
//   "R8E1" + UTF-8 text: one-off events (kills, doors, pickups, cutscenes, down/up),
//     reliable; coopnet_ev_out.txt / coopnet_ev_in.txt.
//   "R8S1" + UTF-8 text: enemy snapshots, ~10 a second, unreliable, newest wins;
//     coopnet_es_out.txt / coopnet_es_in.txt.
//   "R8S2" + u32 run + u32 id + u8 index + u8 count + UTF-8 text: a snapshot, or a part of one,
//     at most 1200 bytes, unreliable; only to a friend whose plugin sends "R8K1" (2026-12-02).
//     Put back together by SnapJoin.
//   "R8K1": "I can put R8S2 parts together", every 2 s, unreliable.
//   "R8E2" + run + base + events, "R8A2" + run + got: events in quick packets, answered and sent again till they're
//     in, to a friend whose plugin says "R8K2" (with "R8K1"); "R8E1" only to older plugins (2026-12-05, see
//     "Events in quick packets").
//   "R8W2" + u32 id + u32 sum + u16 index + u16 count + bytes, "R8X2" + id + count + bits: one big text (the host's world
//     for a guest, coop8_hostworld.lua), deflated, in quick packets, answered with what is here and sent again till all
//     is; only to a friend that asked for it (an event), so never to an older plugin (2026-12-15, WorldLane).

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Threading;
using REFrameworkNET;
using REFrameworkNET.Attributes;

public class CoopNet
{
    class Config
    {
        public string mode { get; set; } = "echo";
        public string bindHost { get; set; } = "127.0.0.1";
        public int localPort { get; set; } = 27777;
        public string peerHost { get; set; } = "127.0.0.1";
        public int peerPort { get; set; } = 27777;
        public int localPlayer { get; set; } = 0;           // "local" mode (split screen): 1 or 2; its ports are 27790 + that
        public List<int> peerPorts { get; set; } = new List<int>();   // (dev) friends 2 and 3 of the "udp" link, on peerHost
        public int sendHz { get; set; } = 30;
        public string peerSteamId { get; set; } = "";   // friend's SteamID64, "steam" mode
        public List<string> extraPeers { get; set; } = new List<string>();   // friends 2 and 3 (v0.29)
        public int botCount { get; set; } = 1;              // bot mode: 1-3 bots (v0.29)
        public int steamChannel { get; set; } = 7;
        // "bot" mode: a fake remote player walking a circle around where we stand,
        // delivered through the normal receive path with simulated network trouble.
        public double botRadius { get; set; } = 3.0;
        public double botSpeed { get; set; } = 1.3;      // m/s
        public double botPauseEvery { get; set; } = 8.0; // s of walking, then a pause
        public double botPauseFor { get; set; } = 2.5;   // s standing still
        public double botYawOffsetDeg { get; set; } = 0.0;
        // Cycle the bot's facing every botDirEvery s: forward, 90, 180, 270 degrees
        // off its direction of travel, to exercise strafe and backpedal clips.
        public bool botDirCycle { get; set; } = true;
        public double botDirEvery { get; set; } = 4.0;
        // Cycle stance every botStanceEvery s (walk, jog, crouch), sending the same
        // stance flags a real player's PlayerMovement produces.
        public bool botStanceCycle { get; set; } = true;
        public double botStanceEvery { get; set; } = 16.0;
        public double botTurnRateDeg { get; set; } = 240;   // facing changes turn, not snap
        public int botChapter { get; set; } = -1;            // -1: same chapter as us; else fake "other chapter"
        // "follow": the bot walks the path we walked, a few seconds behind, and waits
        // near us (stays on real ground). "circle": the old fixed circle with stance and
        // direction cycling, for checking every walking clip.
        public string botMode { get; set; } = "follow";
        public double botFollowDist { get; set; } = 2.5;     // m: stop this close to us
        public int saveBackupsKeep { get; set; } = 20;
        public double botJogSpeed { get; set; } = 3.4;
        public double botCrouchSpeed { get; set; } = 0.9;
        public double simLatencyMs { get; set; } = 80;
        public double simJitterMs { get; set; } = 30;
        public double simLossPct { get; set; } = 5;
        // village-coop (dev, 2026-11-28): the same trouble on the "udp" link between two test copies, so the real
        // two-game sync can be tested on a bad connection. Off by default; never used in "steam" mode.
        public bool udpSim { get; set; } = false;
        // (dev, playtest 2026-12-05) with udpSim: every packet Steam would send reliably is lost, as the friend's
        // reliable stream to the owner was for a whole session while its quick packets kept coming
        public bool simKillReliable { get; set; } = false;
    }

    // Fake remote player ----------------------------------------------------------

    static class Bot
    {
        static bool s_haveCenter;
        static float s_cx, s_cy, s_cz;
        static double s_angle, s_walked, s_facing;
        static bool s_paused;
        static double s_pauseLeft;
        static uint s_seq;
        static readonly Stopwatch s_clock = Stopwatch.StartNew();
        static double s_last;
        static readonly Random s_rng = new Random();
        static readonly List<(double due, byte[] pkt)> s_inFlight = new List<(double, byte[])>();
        public static string Expect = "-";
        public static Sample LastLocal;   // newest local sample, so the bot can echo it like a real peer

        static int Stance(Config c, double now) =>
            c.botStanceCycle ? (int)(now / Math.Max(1, c.botStanceEvery)) % 3 : 0;

        static double StanceSpeed(Config c, double now) => Stance(c, now) switch
        {
            1 => c.botJogSpeed,
            2 => c.botCrouchSpeed,
            _ => c.botSpeed,
        };

        // The bot circles where we stand. Re-centre when we change chapter or end up far
        // from the circle (load, chapter jump, teleport); otherwise it kept circling the
        // old chapter's coordinates, outside the new map.
        static uint s_centerChapter;
        public static void Recenter() => s_haveCenter = false;

        public static void SetCenter(Sample local)
        {
            if (s_haveCenter)
            {
                double dx = local.Px - s_cx, dz = local.Pz - s_cz;
                bool far = Math.Sqrt(dx * dx + dz * dz) > 30.0 || Math.Abs(local.Py - s_cy) > 10.0;
                if ((local.Id & 0xFF) == s_centerChapter && !far) return;
                API.LogInfo($"[CoopNet] bot re-centred ({(far ? "player moved far" : "chapter changed")})");
            }
            s_cx = local.Px; s_cy = local.Py; s_cz = local.Pz;
            s_centerChapter = local.Id & 0xFF;
            s_haveCenter = true;
        }

        // Follow mode ---------------------------------------------------------------
        // Our own samples are a trail of real ground with real stance, facing and look,
        // timed by when we were there (the sample's own game-clock time: the IO thread
        // picks samples up unevenly, and timing by that made the replay stutter). The bot
        // replays it from a playhead that runs at normal speed (1.25x when far behind),
        // stops when the replayed spot gets within botFollowDist of us and only moves on
        // once it's a metre further (no stop-go flicker at the edge); then it stands and
        // turns to face us.
        static readonly List<(double t, Sample s)> s_trail = new List<(double, Sample)>();
        static double s_head = -1;
        static float s_fyaw;
        static bool s_haveFollow, s_waiting;

        public static void Record(Sample local)
        {
            double now = local.T;
            if (s_trail.Count > 0)
            {
                var last = s_trail[s_trail.Count - 1].s;
                double jump = Dist(last, local.Px, local.Py, local.Pz);
                if (jump > 10 || (local.Id & 0xFF) != (last.Id & 0xFF) || local.T < s_trail[s_trail.Count - 1].t)
                {
                    // Load, chapter jump or teleport: the old trail leads nowhere now.
                    s_trail.Clear();
                    s_head = -1;
                    s_haveFollow = false;   // hidden again until we walk away from the new spot
                    API.LogInfo("[CoopNet] bot trail reset (" + (jump > 10 ? "player moved far" : "chapter changed") + ")");
                }
            }
            s_trail.Add((now, local));
            if (s_head < 0) s_head = now;
            // Keep at most a minute behind the newest point.
            if (now - s_head > 60) s_head = now - 60;
            while (s_trail.Count > 2 && s_trail[1].t < s_head - 1) s_trail.RemoveAt(0);
        }

        static double Dist(Sample a, float x, float y, float z)
        {
            double dx = a.Px - x, dy = a.Py - y, dz = a.Pz - z;
            return Math.Sqrt(dx * dx + dy * dy + dz * dz);
        }

        static Sample TrailAt(double t)
        {
            for (int i = s_trail.Count - 1; i > 0; i--)
            {
                if (s_trail[i - 1].t <= t)
                {
                    var (t0, a) = s_trail[i - 1];
                    var (t1, b) = s_trail[i];
                    double k = t1 > t0 ? Math.Clamp((t - t0) / (t1 - t0), 0, 1) : 1;
                    var s = a;
                    s.Px = (float)(a.Px + (b.Px - a.Px) * k);
                    s.Py = (float)(a.Py + (b.Py - a.Py) * k);
                    s.Pz = (float)(a.Pz + (b.Pz - a.Pz) * k);
                    if (k > 0.5) { s.Qx = b.Qx; s.Qy = b.Qy; s.Qz = b.Qz; s.Qw = b.Qw; s.Bank = b.Bank; s.LookYaw = b.LookYaw; s.LookPitch = b.LookPitch; }
                    return s;
                }
            }
            return s_trail[0].s;
        }

        // Returns false while there is nothing to follow yet.
        static bool FollowStep(Config c, double now, double dt, ref Sample s)
        {
            if (s_trail.Count == 0) return false;
            var me = s_trail[s_trail.Count - 1].s;
            var at = TrailAt(s_head);
            double behind = Dist(at, me.Px, me.Py, me.Pz);
            // A new trail starts where we stand: stay hidden (send nothing) until we've
            // walked away, so the bot doesn't appear inside us.
            if (!s_haveFollow && behind < c.botFollowDist) { Expect = "appears once you walk away"; return false; }
            double rate = behind > 8 ? 1.25 : 1.0;
            double endT = s_trail[s_trail.Count - 1].t;
            double nextHead = Math.Min(s_head + dt * rate, endT);
            var next = TrailAt(nextHead);
            // Skip the stretches where we stood still: replaying them made the bot stand
            // around metres away instead of coming over.
            // Fine steps that stop as soon as the trail moves again: 0.1 s steps with a 2 cm
            // test caused 52 visible jumps in 75 s (it also fired on slow walking).
            for (int i = 0; i < 6000 && nextHead < endT && Dist(next, at.Px, at.Py, at.Pz) < 0.003; i++)
            {
                nextHead = Math.Min(nextHead + 0.01, endT);
                next = TrailAt(nextHead);
            }
            double gap = Dist(next, me.Px, me.Py, me.Pz);
            s_waiting = s_waiting ? gap < c.botFollowDist + 1.0 : gap < c.botFollowDist;
            bool waiting = s_waiting;
            if (!waiting) { s_head = nextHead; at = next; }

            s.Px = at.Px; s.Py = at.Py; s.Pz = at.Pz;
            if (waiting)
            {
                // Stand and turn to face us; crouch if we were crouching there.
                double want = Math.Atan2(me.Px - at.Px, me.Pz - at.Pz);
                if (!s_haveFollow) s_fyaw = (float)want;
                double diff = Math.IEEERemainder(want - s_fyaw, 2 * Math.PI);
                double step = c.botTurnRateDeg * Math.PI / 180 * dt;
                s_fyaw += (float)(Math.Abs(diff) <= step ? diff : Math.Sign(diff) * step);
                s.Qx = 0; s.Qy = (float)Math.Sin(s_fyaw / 2); s.Qz = 0; s.Qw = (float)Math.Cos(s_fyaw / 2);
                s.Bank = 4u | (at.Bank & 1u) | (LastLocal.Bank & 0xFFFFF000u);   // + our second action, live like Id
                s.LookYaw = 0; s.LookPitch = 0;
                Expect = (at.Bank & 1u) != 0 ? "waiting near you, crouched" : "waiting near you";
            }
            else
            {
                // Replay our facing, stance and look on that stretch.
                s.Qx = at.Qx; s.Qy = at.Qy; s.Qz = at.Qz; s.Qw = at.Qw;
                s.Bank = (at.Bank & 3u) | 4u | (LastLocal.Bank & 0xFFFFF000u);   // our stance, never our cutscene bit (it hid the bot); our second action
                s.LookYaw = at.LookYaw; s.LookPitch = at.LookPitch;
                s_fyaw = (float)(2 * Math.Atan2(at.Qy, at.Qw));
                Expect = "following you (" + ((at.Bank & 1u) != 0 ? "crouch" : (at.Bank & 2u) != 0 ? "walk" : "jog") +
                         (rate > 1 ? ", catching up" : "") + ")";
            }
            s_haveFollow = true;
            return true;
        }

        // Advance the bot, "send" a packet into the simulated network, and deliver
        // whatever has finished its simulated trip.
        public static void Tick(Config c, Action<byte[]> deliver)
        {
            double now = s_clock.Elapsed.TotalSeconds;
            double dt = s_last == 0 ? 0 : now - s_last;
            s_last = now;

            if (c.botMode == "stay" && s_haveFollow)
            {
                // Stand where we are (testing: lets us walk away from the bot).
                var st = new Sample { Seq = ++s_seq, T = now };
                var at = s_trail.Count > 0 ? TrailAt(s_head) : LastLocal;
                st.Px = at.Px; st.Py = at.Py; st.Pz = at.Pz;
                st.Qx = 0; st.Qy = (float)Math.Sin(s_fyaw / 2); st.Qz = 0; st.Qw = (float)Math.Cos(s_fyaw / 2);
                st.Bank = 4u;
                st.Id = c.botChapter >= 0 ? (LastLocal.Id & ~0xFFu) | (uint)c.botChapter : LastLocal.Id;
                st.Frame = (float)(LastLocal.T % 1000.0);
                Expect = "staying here";
                Transmit(c, now, st);
                DeliverDue(now, deliver);
                return;
            }
            if (c.botMode == "follow" || c.botMode == "stay")
            {
                var f = new Sample { Seq = ++s_seq, T = now };
                if (FollowStep(c, now, dt, ref f))
                {
                    f.Id = c.botChapter >= 0 ? (LastLocal.Id & ~0xFFu) | (uint)c.botChapter : LastLocal.Id;
                    f.Frame = (float)(LastLocal.T % 1000.0);
                    Transmit(c, now, f);
                }
                DeliverDue(now, deliver);
                return;
            }
            if (!s_haveCenter) return;

            if (s_paused)
            {
                s_pauseLeft -= dt;
                if (s_pauseLeft <= 0) { s_paused = false; s_walked = 0; }
            }
            else
            {
                s_angle += StanceSpeed(c, now) * dt / Math.Max(0.5, c.botRadius);
                s_walked += dt;
                if (c.botPauseEvery > 0 && s_walked >= c.botPauseEvery) { s_paused = true; s_pauseLeft = c.botPauseFor; }
            }

            var s = new Sample { Seq = ++s_seq, T = now };
            s.Px = (float)(s_cx + c.botRadius * Math.Sin(s_angle));
            s.Py = s_cy;
            s.Pz = (float)(s_cz + c.botRadius * Math.Cos(s_angle));
            // Face along the circle (tangent), plus a configurable offset in case the
            // engine's forward axis differs.
            int phase = c.botDirCycle ? (int)(now / Math.Max(1, c.botDirEvery)) % 4 : 0;
            // Facing = travel + phase*90 deg, so travel relative to facing is -phase*90.
            // With +Z forward and right = local -X (Lua's convention), +90 means
            // moving to the bot's right.
            int stance = Stance(c, now);   // 0 walk, 1 jog, 2 crouch
            var stanceName = new[] { "walk", "jog", "crouch" }[stance];
            Expect = s_paused ? (stance == 2 ? "crouch, standing" : "standing")
                              : stanceName + " " + new[] { "fwd", "right", "back", "left" }[phase];
            // Turn toward the phase's facing offset at botTurnRateDeg, shortest way round.
            double target = phase * Math.PI / 2;
            double diff = Math.IEEERemainder(target - s_facing, 2 * Math.PI);
            double step = c.botTurnRateDeg * Math.PI / 180 * dt;
            s_facing += Math.Abs(diff) <= step ? diff : Math.Sign(diff) * step;
            double yaw = s_angle + Math.PI / 2 + s_facing + c.botYawOffsetDeg * Math.PI / 180;
            s.Qx = 0; s.Qy = (float)Math.Sin(yaw / 2); s.Qz = 0; s.Qw = (float)Math.Cos(yaw / 2);
            // Same flags as Lua's local_stance_flags: bit0 crouch, bit1 walking, bit2 valid.
            s.Bank = 4u | (stance == 2 ? 1u : 0u) | (stance == 0 ? 2u : 0u);
            // Chapter (same as ours unless faked) and the ping echo: like a real peer,
            // send back the newest sender time we've seen from the other side, mod 1000 s.
            s.Id = c.botChapter >= 0 ? (LastLocal.Id & ~0xFFu) | (uint)c.botChapter : LastLocal.Id;
            s.Frame = (float)(LastLocal.T % 1000.0);
            // Look around like a player: slow sweep left/right, gentle up/down.
            s.LookYaw = (float)(0.9 * Math.Sin(now * 0.7));
            s.LookPitch = (float)(0.35 * Math.Sin(now * 0.45));

            Transmit(c, now, s);
            DeliverDue(now, deliver);
        }

        // Into the simulated network: latency, jitter and loss like a real connection.
        static void Transmit(Config c, double now, Sample s)
        {
            if (s_rng.NextDouble() * 100 >= c.simLossPct)
            {
                double delay = (c.simLatencyMs + (s_rng.NextDouble() * 2 - 1) * c.simJitterMs) / 1000.0;
                s_inFlight.Add((now + Math.Max(0, delay), Encode(s)));
            }
        }

        static void DeliverDue(double now, Action<byte[]> deliver)
        {
            for (int i = s_inFlight.Count - 1; i >= 0; i--)
            {
                if (s_inFlight[i].due <= now) { deliver(s_inFlight[i].pkt); s_inFlight.RemoveAt(i); }
            }
        }

        // An event "from the friend" (testing), delivered after the usual latency, never lost.
        public static void QueueEvent(Config c, string text)
        {
            double now = s_clock.Elapsed.TotalSeconds;
            s_inFlight.Add((now + c.simLatencyMs / 1000.0, EncodeEvent(text)));
        }
    }

    // Steam transport (flat API of the game's steam_api64.dll) --------------------
    // The game has already initialised Steam; the accessors return its interfaces.

    static class Steam
    {
        const string Dll = "steam_api64";
        const int IdentitySize = 136;        // SteamNetworkingIdentity
        const int SendUnreliableNoNagle = 1; // k_nSteamNetworkingSend_UnreliableNoNagle
        const int SendNoNagle = 1;           // same bit as above: send now, don't wait for more data to batch
        const int SendFlagReliable = 8;      // k_nSteamNetworkingSend_Reliable
        const int SendAutoRestart = 32;      // k_nSteamNetworkingSend_AutoRestartBrokenSession

        [DllImport(Dll)] static extern IntPtr SteamAPI_SteamNetworkingMessages_SteamAPI_v002();
        [DllImport(Dll)] static extern IntPtr SteamAPI_SteamNetworkingUtils_SteamAPI_v003();
        [DllImport(Dll)] static extern IntPtr SteamAPI_SteamUser_v021();
        [DllImport(Dll)] static extern IntPtr SteamAPI_SteamFriends_v017();
        [DllImport(Dll)] static extern ulong SteamAPI_ISteamUser_GetSteamID(IntPtr self);
        [DllImport(Dll)] static extern IntPtr SteamAPI_ISteamFriends_GetPersonaName(IntPtr self);
        [DllImport(Dll)] static extern IntPtr SteamAPI_ISteamFriends_GetFriendPersonaName(IntPtr self, ulong steamId);
        [DllImport(Dll)] static extern void SteamAPI_ISteamFriends_RequestUserInformation(IntPtr self, ulong steamId,
            [MarshalAs(UnmanagedType.I1)] bool requireNameOnly);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamUser_GetUserDataFolder(IntPtr self, byte[] buffer, int bufferSize);
        [DllImport(Dll)] static extern void SteamAPI_ISteamNetworkingUtils_InitRelayNetworkAccess(IntPtr self);
        [DllImport(Dll)] static extern int SteamAPI_ISteamNetworkingUtils_GetRelayNetworkStatus(IntPtr self, IntPtr details);
        [DllImport(Dll)] static extern void SteamAPI_SteamNetworkingIdentity_Clear(IntPtr self);
        [DllImport(Dll)] static extern void SteamAPI_SteamNetworkingIdentity_SetSteamID64(IntPtr self, ulong id);
        [DllImport(Dll)] static extern ulong SteamAPI_SteamNetworkingIdentity_GetSteamID64(IntPtr self);
        [DllImport(Dll)] static extern int SteamAPI_ISteamNetworkingMessages_SendMessageToUser(
            IntPtr self, IntPtr identity, byte[] data, uint size, int flags, int channel);
        [DllImport(Dll)] static extern int SteamAPI_ISteamNetworkingMessages_ReceiveMessagesOnChannel(
            IntPtr self, int channel, [Out] IntPtr[] messages, int max);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamNetworkingMessages_AcceptSessionWithUser(IntPtr self, IntPtr identity);
        [DllImport(Dll)] static extern void SteamAPI_SteamNetworkingMessage_t_Release(IntPtr msg);
        [DllImport(Dll)] static extern int SteamAPI_ISteamFriends_GetFriendCount(IntPtr self, int flags);
        [DllImport(Dll)] static extern ulong SteamAPI_ISteamFriends_GetFriendByIndex(IntPtr self, int index, int flags);
        [DllImport(Dll)] static extern int SteamAPI_ISteamFriends_GetFriendPersonaState(IntPtr self, ulong steamId);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamFriends_GetFriendGamePlayed(IntPtr self, ulong steamId, IntPtr info);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamFriends_SetRichPresence(IntPtr self, byte[] key, byte[] value);
        [DllImport(Dll)] static extern IntPtr SteamAPI_ISteamFriends_GetFriendRichPresence(IntPtr self, ulong steamId, byte[] key);
        [DllImport(Dll)] static extern void SteamAPI_ISteamFriends_RequestFriendRichPresence(IntPtr self, ulong steamId);

        // village-coop: Village's steam_api64.dll is an older SDK. It has no SteamNetworkingMessages
        // (EntryPointNotFound for SteamAPI_SteamNetworkingMessages_SteamAPI_v002, first run 2026-11-26) and
        // no versioned accessors (SteamAPI_SteamUser_v021...). It does have the legacy ISteamNetworking P2P
        // API, which also goes through Valve's relay. re8.exe itself asks for SteamUser020, SteamFriends017
        // and SteamNetworking005 (strings in re8.exe 1.2.3.9), so those match the DLL's flat wrappers.
        [DllImport(Dll)] static extern int SteamAPI_GetHSteamUser();
        [DllImport(Dll)] static extern IntPtr SteamInternal_FindOrCreateUserInterface(int hSteamUser, byte[] version);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamNetworking_SendP2PPacket(IntPtr self, ulong steamId, byte[] data, uint size, int sendType, int channel);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamNetworking_IsP2PPacketAvailable(IntPtr self, out uint size, int channel);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamNetworking_ReadP2PPacket(IntPtr self, byte[] dest, uint destSize, out uint size, out ulong steamId, int channel);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamNetworking_AcceptP2PSessionWithUser(IntPtr self, ulong steamId);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamNetworking_CloseP2PSessionWithUser(IntPtr self, ulong steamId);
        const int P2PUnreliableNoDelay = 1;   // k_EP2PSendUnreliableNoDelay
        const int P2PReliable = 2;            // k_EP2PSendReliable
        internal const int P2PMaxUnreliable = 1200;   // legacy P2P drops unreliable packets above this; bigger ones go reliable
        static IntPtr s_p2p;                  // ISteamNetworking005 when the legacy path is in use, else zero
        public static bool Legacy => s_p2p != IntPtr.Zero;
        static readonly HashSet<ulong> s_p2pPeers = new HashSet<ulong>();
        static byte[] s_p2pBuf = new byte[64 * 1024];

        // village-coop v0.80 (2026-11-29): Steam lobbies for co-op sessions. re8.exe asks for SteamMatchMaking009 and
        // SteamUtils009 (strings in re8.exe) and the game's steam_api64.dll has their flat wrappers. A call's answer
        // is polled (IsAPICallCompleted / GetAPICallResult), so no Steam callbacks are needed.
        [DllImport(Dll)] static extern ulong SteamAPI_ISteamMatchmaking_CreateLobby(IntPtr self, int type, int maxMembers);
        [DllImport(Dll)] static extern ulong SteamAPI_ISteamMatchmaking_JoinLobby(IntPtr self, ulong lobby);
        [DllImport(Dll)] static extern void SteamAPI_ISteamMatchmaking_LeaveLobby(IntPtr self, ulong lobby);
        [DllImport(Dll)] static extern ulong SteamAPI_ISteamMatchmaking_RequestLobbyList(IntPtr self);
        [DllImport(Dll)] static extern void SteamAPI_ISteamMatchmaking_AddRequestLobbyListStringFilter(IntPtr self, byte[] key, byte[] value, int comparison);
        [DllImport(Dll)] static extern void SteamAPI_ISteamMatchmaking_AddRequestLobbyListFilterSlotsAvailable(IntPtr self, int slots);
        [DllImport(Dll)] static extern void SteamAPI_ISteamMatchmaking_AddRequestLobbyListDistanceFilter(IntPtr self, int filter);
        [DllImport(Dll)] static extern void SteamAPI_ISteamMatchmaking_AddRequestLobbyListResultCountFilter(IntPtr self, int max);
        [DllImport(Dll)] static extern ulong SteamAPI_ISteamMatchmaking_GetLobbyByIndex(IntPtr self, int index);
        [DllImport(Dll)] static extern IntPtr SteamAPI_ISteamMatchmaking_GetLobbyData(IntPtr self, ulong lobby, byte[] key);
        [DllImport(Dll)] static extern IntPtr SteamAPI_ISteamMatchmaking_GetLobbyMemberData(IntPtr self, ulong lobby, ulong member, byte[] key);
        [DllImport(Dll)] static extern void SteamAPI_ISteamMatchmaking_SetLobbyMemberData(IntPtr self, ulong lobby, byte[] key, byte[] value);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamMatchmaking_SetLobbyData(IntPtr self, ulong lobby, byte[] key, byte[] value);
        [DllImport(Dll)] static extern ulong SteamAPI_ISteamMatchmaking_GetLobbyOwner(IntPtr self, ulong lobby);
        [DllImport(Dll)] static extern int SteamAPI_ISteamMatchmaking_GetNumLobbyMembers(IntPtr self, ulong lobby);
        [DllImport(Dll)] static extern ulong SteamAPI_ISteamMatchmaking_GetLobbyMemberByIndex(IntPtr self, ulong lobby, int index);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamMatchmaking_InviteUserToLobby(IntPtr self, ulong lobby, ulong invitee);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamUtils_IsAPICallCompleted(IntPtr self, ulong call, [MarshalAs(UnmanagedType.I1)] out bool failed);
        [DllImport(Dll)] [return: MarshalAs(UnmanagedType.I1)]
        static extern bool SteamAPI_ISteamUtils_GetAPICallResult(IntPtr self, ulong call, IntPtr result, int size, int callbackId,
            [MarshalAs(UnmanagedType.I1)] out bool failed);
        static IntPtr s_mm, s_mmUtils;
        public static bool LobbiesReady => s_mm != IntPtr.Zero && s_mmUtils != IntPtr.Zero;

        public static void InitLobbies()
        {
            try
            {
                int hUser = SteamAPI_GetHSteamUser();
                s_mm = SteamInternal_FindOrCreateUserInterface(hUser, Utf8z("SteamMatchMaking009"));
                s_mmUtils = SteamInternal_FindOrCreateUserInterface(0, Utf8z("SteamUtils009"));      // utils need no user
                if (s_mmUtils == IntPtr.Zero) s_mmUtils = SteamInternal_FindOrCreateUserInterface(hUser, Utf8z("SteamUtils009"));
                API.LogInfo($"[CoopNet] session: Steam lobbies {(LobbiesReady ? "ready" : "unavailable")} (matchmaking {s_mm != IntPtr.Zero}, utils {s_mmUtils != IntPtr.Zero})");
            }
            catch (Exception e) { API.LogWarning("[CoopNet] session: no Steam lobbies: " + e.Message); }
        }
        public static ulong CreateLobby(int type, int max) => SteamAPI_ISteamMatchmaking_CreateLobby(s_mm, type, max);
        public static ulong JoinLobby(ulong lobby) => SteamAPI_ISteamMatchmaking_JoinLobby(s_mm, lobby);
        public static void LeaveLobby(ulong lobby) => SteamAPI_ISteamMatchmaking_LeaveLobby(s_mm, lobby);
        // code: only the sessions with that code ("Join with a code"), full ones too, so we can say so
        public static ulong RequestLobbyList(string version, string code)
        {
            SteamAPI_ISteamMatchmaking_AddRequestLobbyListStringFilter(s_mm, Utf8z("coop8"), Utf8z(code == null ? "1" : "code"), 0);   // 0 = equal
            SteamAPI_ISteamMatchmaking_AddRequestLobbyListStringFilter(s_mm, Utf8z("ver"), Utf8z(version), 0);
            if (code != null) SteamAPI_ISteamMatchmaking_AddRequestLobbyListStringFilter(s_mm, Utf8z("code"), Utf8z(code), 0);
            else SteamAPI_ISteamMatchmaking_AddRequestLobbyListFilterSlotsAvailable(s_mm, 1);
            SteamAPI_ISteamMatchmaking_AddRequestLobbyListDistanceFilter(s_mm, 3);                             // worldwide
            SteamAPI_ISteamMatchmaking_AddRequestLobbyListResultCountFilter(s_mm, 20);
            return SteamAPI_ISteamMatchmaking_RequestLobbyList(s_mm);
        }
        public static ulong GetLobbyByIndex(int i) => SteamAPI_ISteamMatchmaking_GetLobbyByIndex(s_mm, i);
        public static string GetLobbyData(ulong lobby, string key) =>
            Marshal.PtrToStringUTF8(SteamAPI_ISteamMatchmaking_GetLobbyData(s_mm, lobby, Utf8z(key))) ?? "";
        public static bool SetLobbyData(ulong lobby, string key, string value) =>
            SteamAPI_ISteamMatchmaking_SetLobbyData(s_mm, lobby, Utf8z(key), Utf8z(value));
        public static string GetLobbyMemberData(ulong lobby, ulong member, string key) =>
            Marshal.PtrToStringUTF8(SteamAPI_ISteamMatchmaking_GetLobbyMemberData(s_mm, lobby, member, Utf8z(key))) ?? "";
        public static void SetLobbyMemberData(ulong lobby, string key, string value) =>
            SteamAPI_ISteamMatchmaking_SetLobbyMemberData(s_mm, lobby, Utf8z(key), Utf8z(value));
        public static ulong GetLobbyOwner(ulong lobby) => SteamAPI_ISteamMatchmaking_GetLobbyOwner(s_mm, lobby);
        public static int GetNumLobbyMembers(ulong lobby) => SteamAPI_ISteamMatchmaking_GetNumLobbyMembers(s_mm, lobby);
        public static ulong GetLobbyMemberByIndex(ulong lobby, int i) => SteamAPI_ISteamMatchmaking_GetLobbyMemberByIndex(s_mm, lobby, i);
        public static bool InviteUserToLobby(ulong lobby, ulong who) => SteamAPI_ISteamMatchmaking_InviteUserToLobby(s_mm, lobby, who);
        // false while Steam is still working on the call; then failed and the result struct's bytes
        public static bool TryCallResult(ulong call, int callbackId, int size, out bool failed, out byte[] data)
        {
            data = null;
            bool done = SteamAPI_ISteamUtils_IsAPICallCompleted(s_mmUtils, call, out failed);
            if (!done && !failed) return false;
            if (failed) return true;
            var buf = Marshal.AllocHGlobal(Math.Max(size, 8));
            try
            {
                bool ok = SteamAPI_ISteamUtils_GetAPICallResult(s_mmUtils, call, buf, size, callbackId, out bool f2);
                failed = !ok || f2;
                data = new byte[size];
                Marshal.Copy(buf, data, 0, size);
            }
            finally { Marshal.FreeHGlobal(buf); }
            return true;
        }

        const int FriendFlagImmediate = 4;   // k_EFriendFlagImmediate: regular friends
        const uint Re7AppId = 1196590;   // village-coop: Resident Evil Village (Steam app 1196590); name kept to keep the diff small

        static IntPtr s_msgs, s_utils, s_friends, s_user, s_gameInfo;
        static readonly Dictionary<ulong, IntPtr> s_ids = new Dictionary<ulong, IntPtr>();   // peer -> identity
        static int s_channel;
        static readonly IntPtr[] s_inbox = new IntPtr[32];
        public static ulong SelfId;
        public static string SelfName = "?";
        public static int LastSendResult;

        public static void Init(int channel)
        {
            try { InitModern(channel); }
            catch (EntryPointNotFoundException) { InitLegacy(channel); }
        }

        // village-coop: the legacy P2P path (see the note on SteamAPI_GetHSteamUser above).
        static void InitLegacy(int channel)
        {
            int hUser = SteamAPI_GetHSteamUser();
            var user = SteamInternal_FindOrCreateUserInterface(hUser, Utf8z("SteamUser020"));
            var friends = SteamInternal_FindOrCreateUserInterface(hUser, Utf8z("SteamFriends017"));
            s_p2p = SteamInternal_FindOrCreateUserInterface(hUser, Utf8z("SteamNetworking005"));
            if (hUser == 0 || user == IntPtr.Zero || s_p2p == IntPtr.Zero)
                throw new InvalidOperationException("Steam interfaces unavailable (is Steam running?)");
            SelfId = SteamAPI_ISteamUser_GetSteamID(user);
            (s_friends, s_user) = (friends, user);
            if (friends != IntPtr.Zero) SelfName = Marshal.PtrToStringUTF8(SteamAPI_ISteamFriends_GetPersonaName(friends)) ?? "?";
            s_channel = channel;
        }

        static void InitModern(int channel)
        {
            s_msgs = SteamAPI_SteamNetworkingMessages_SteamAPI_v002();
            s_utils = SteamAPI_SteamNetworkingUtils_SteamAPI_v003();
            var user = SteamAPI_SteamUser_v021();
            var friends = SteamAPI_SteamFriends_v017();
            if (s_msgs == IntPtr.Zero || s_utils == IntPtr.Zero || user == IntPtr.Zero)
                throw new InvalidOperationException("Steam interfaces unavailable (is Steam running?)");
            SelfId = SteamAPI_ISteamUser_GetSteamID(user);
            (s_friends, s_user) = (friends, user);
            if (friends != IntPtr.Zero) SelfName = Marshal.PtrToStringUTF8(SteamAPI_ISteamFriends_GetPersonaName(friends)) ?? "?";
            SteamAPI_ISteamNetworkingUtils_InitRelayNetworkAccess(s_utils);

            s_channel = channel;
        }

        // Friend's Steam name for the nameplate; Steam may need a moment to fetch it.
        public static string PeerName(ulong id)
        {
            if (s_friends == IntPtr.Zero || id == 0) return "";
            var name = Marshal.PtrToStringUTF8(SteamAPI_ISteamFriends_GetFriendPersonaName(s_friends, id)) ?? "";
            return name == "[unknown]" ? "" : name;
        }

        static byte[] Utf8z(string s) => Encoding.UTF8.GetBytes((s ?? "") + "\0");

        // Rich presence is shared automatically with friends in the same game, which
        // makes it a callback-free way to say "co-op is running" and "I'm inviting you".
        public static void SetPresence(string key, string value)
        {
            if (s_friends != IntPtr.Zero) SteamAPI_ISteamFriends_SetRichPresence(s_friends, Utf8z(key), Utf8z(value));
        }

        static string Presence(ulong id, string key) =>
            Marshal.PtrToStringUTF8(SteamAPI_ISteamFriends_GetFriendRichPresence(s_friends, id, Utf8z(key))) ?? "";

        public struct Friend { public ulong Id; public string Name, CoopVersion, Lobby; public bool InRe7, InvitesMe, HostsLobby; }

        static readonly HashSet<ulong> s_presenceAsked = new HashSet<ulong>();

        // Online friends, with whether they're in RE7, running co-op, or inviting us.
        public static List<Friend> Friends()
        {
            var list = new List<Friend>();
            if (s_friends == IntPtr.Zero) return list;
            if (s_gameInfo == IntPtr.Zero) s_gameInfo = Marshal.AllocHGlobal(64);   // FriendGameInfo_t (24 bytes)
            int n = SteamAPI_ISteamFriends_GetFriendCount(s_friends, FriendFlagImmediate);
            for (int i = 0; i < n; i++)
            {
                var id = SteamAPI_ISteamFriends_GetFriendByIndex(s_friends, i, FriendFlagImmediate);
                if (id == 0 || SteamAPI_ISteamFriends_GetFriendPersonaState(s_friends, id) == 0) continue;   // offline
                // FriendGameInfo_t starts with the CGameID; its low 24 bits are the app id.
                bool inRe7 = SteamAPI_ISteamFriends_GetFriendGamePlayed(s_friends, id, s_gameInfo) &&
                             ((ulong)Marshal.ReadInt64(s_gameInfo) & 0xFFFFFF) == Re7AppId;
                var f = new Friend { Id = id, InRe7 = inRe7, CoopVersion = "", Lobby = "", Name =
                    Marshal.PtrToStringUTF8(SteamAPI_ISteamFriends_GetFriendPersonaName(s_friends, id)) ?? "?" };
                if (inRe7)
                {
                    if (s_presenceAsked.Add(id)) SteamAPI_ISteamFriends_RequestFriendRichPresence(s_friends, id);
                    f.CoopVersion = Presence(id, "coop_re8");
                    f.InvitesMe = Array.IndexOf(Presence(id, "coop_re8_to").Split(','), SelfId.ToString(Inv)) >= 0;
                    f.Lobby = Presence(id, "coop_re8_lobby");   // v0.80: "<lobby> <type> <members> <mode> <chapter>"
                    f.HostsLobby = f.Lobby != "";
                }
                list.Add(f);
            }
            return list;
        }

        // ...\Steam\userdata\<id>\418370\local; the game's saves sit in the sibling "remote".
        public static string UserDataFolder()
        {
            if (s_user == IntPtr.Zero) return null;
            var buf = new byte[1024];
            if (!SteamAPI_ISteamUser_GetUserDataFolder(s_user, buf, buf.Length)) return null;
            int n = Array.IndexOf(buf, (byte)0);
            return Encoding.UTF8.GetString(buf, 0, n < 0 ? buf.Length : n);
        }

        // The friends we talk to (0 entries are skipped). Identities of friends no longer in the
        // list are freed; new ones are made and their sessions accepted.
        public static void SetPeers(IEnumerable<ulong> peers)
        {
            var want = new HashSet<ulong>();
            foreach (var p in peers) if (p != 0) want.Add(p);
            if (Legacy)
            {
                // (playtest 2026-12-05) A friend no longer linked is only no longer sent to; its session isn't closed.
                // As the lobby formed both games went to "nobody yet" for a moment and closed their sessions, and the
                // friend's reliable stream to the owner stayed dead for the whole session. An unused session ends by itself.
                foreach (var old in new List<ulong>(s_p2pPeers))
                    if (!want.Contains(old)) s_p2pPeers.Remove(old);
                foreach (var p in want)
                {
                    if (!s_p2pPeers.Add(p)) continue;
                    if (s_friends != IntPtr.Zero) SteamAPI_ISteamFriends_RequestUserInformation(s_friends, p, true);
                    // Accepting up front (no P2PSessionRequest_t callback needed): both sides send to each other,
                    // and a session we've sent on is accepted automatically anyway.
                    SteamAPI_ISteamNetworking_AcceptP2PSessionWithUser(s_p2p, p);
                }
                return;
            }
            foreach (var old in new List<ulong>(s_ids.Keys))
                if (!want.Contains(old)) { Marshal.FreeHGlobal(s_ids[old]); s_ids.Remove(old); }
            foreach (var p in want)
            {
                if (s_ids.ContainsKey(p)) continue;
                var ident = Marshal.AllocHGlobal(IdentitySize);
                SteamAPI_SteamNetworkingIdentity_Clear(ident);
                SteamAPI_SteamNetworkingIdentity_SetSteamID64(ident, p);
                if (s_friends != IntPtr.Zero) SteamAPI_ISteamFriends_RequestUserInformation(s_friends, p, true);
                SteamAPI_ISteamNetworkingMessages_AcceptSessionWithUser(s_msgs, ident);
                s_ids[p] = ident;
            }
        }
        public static bool HasPeers => Legacy ? s_p2pPeers.Count > 0 : s_ids.Count > 0;

        // ESteamNetworkingAvailability: 100 = Current, 3 = Attempting, <0 = failed.
        // Legacy P2P picks its own route (relay or direct) and reports nothing up front: say "Current".
        public static int RelayStatus() => Legacy ? 100 :
            s_utils == IntPtr.Zero ? 0 : SteamAPI_ISteamNetworkingUtils_GetRelayNetworkStatus(s_utils, IntPtr.Zero);

        static void SendLegacy(byte[] pkt, bool reliable)
        {
            int type = reliable || pkt.Length > P2PMaxUnreliable ? P2PReliable : P2PUnreliableNoDelay;
            foreach (var p in s_p2pPeers)
                LastSendResult = SteamAPI_ISteamNetworking_SendP2PPacket(s_p2p, p, pkt, (uint)pkt.Length, type, s_channel) ? 1 : 0;
        }

        // To every friend.
        public static void Send(byte[] pkt)
        {
            if (Legacy) { SendLegacy(pkt, false); return; }
            foreach (var ident in s_ids.Values)
                LastSendResult = SteamAPI_ISteamNetworkingMessages_SendMessageToUser(
                    s_msgs, ident, pkt, (uint)pkt.Length, SendUnreliableNoNagle | SendAutoRestart, s_channel);
        }

        // To one friend (a snapshot in the format that friend's plugin reads, 2026-12-02).
        public static void SendTo(ulong peer, byte[] pkt)
        {
            if (Legacy)
            {
                if (!s_p2pPeers.Contains(peer)) return;
                int type = pkt.Length > P2PMaxUnreliable ? P2PReliable : P2PUnreliableNoDelay;
                LastSendResult = SteamAPI_ISteamNetworking_SendP2PPacket(s_p2p, peer, pkt, (uint)pkt.Length, type, s_channel) ? 1 : 0;
                return;
            }
            if (s_ids.TryGetValue(peer, out var ident))
                LastSendResult = SteamAPI_ISteamNetworkingMessages_SendMessageToUser(
                    s_msgs, ident, pkt, (uint)pkt.Length, SendUnreliableNoNagle | SendAutoRestart, s_channel);
        }

        // To one friend, reliably (an event to a friend whose plugin takes them only so, "R8E1").
        public static void SendToReliable(ulong peer, byte[] pkt)
        {
            if (Legacy)
            {
                if (!s_p2pPeers.Contains(peer)) return;
                LastSendResult = SteamAPI_ISteamNetworking_SendP2PPacket(s_p2p, peer, pkt, (uint)pkt.Length, P2PReliable, s_channel) ? 1 : 0;
                return;
            }
            if (s_ids.TryGetValue(peer, out var ident))
                LastSendResult = SteamAPI_ISteamNetworkingMessages_SendMessageToUser(
                    s_msgs, ident, pkt, (uint)pkt.Length, SendFlagReliable | SendNoNagle | SendAutoRestart, s_channel);
        }

        // Events (enemy deaths...) must arrive: Steam retransmits and keeps them in order.
        public static void SendReliable(byte[] pkt)
        {
            if (Legacy) { SendLegacy(pkt, true); return; }
            foreach (var ident in s_ids.Values)
                LastSendResult = SteamAPI_ISteamNetworkingMessages_SendMessageToUser(
                    s_msgs, ident, pkt, (uint)pkt.Length, SendFlagReliable | SendNoNagle | SendAutoRestart, s_channel);   // v0.52: NoNagle, so an event isn't held back to batch with the next one
        }

        // Non-blocking: drains whatever arrived since the last call.
        public static void Poll(Action<byte[], ulong> onPacket)
        {
            if (Legacy)
            {
                for (int guard = 0; guard < 256 && SteamAPI_ISteamNetworking_IsP2PPacketAvailable(s_p2p, out uint avail, s_channel); guard++)
                {
                    if (avail > s_p2pBuf.Length) s_p2pBuf = new byte[avail];
                    if (!SteamAPI_ISteamNetworking_ReadP2PPacket(s_p2p, s_p2pBuf, (uint)s_p2pBuf.Length, out uint got, out ulong from, s_channel)) break;
                    var pkt = new byte[got];
                    Buffer.BlockCopy(s_p2pBuf, 0, pkt, 0, (int)got);
                    onPacket(pkt, from);
                }
                return;
            }
            int n =SteamAPI_ISteamNetworkingMessages_ReceiveMessagesOnChannel(s_msgs, s_channel, s_inbox, s_inbox.Length);
            for (int i = 0; i < n; i++)
            {
                var m = s_inbox[i];
                // SteamNetworkingMessage_t: void* m_pData @0, int m_cbSize @8, identity @16
                var data = Marshal.ReadIntPtr(m, 0);
                var size = Marshal.ReadInt32(m, 8);
                var from = SteamAPI_SteamNetworkingIdentity_GetSteamID64(m + 16);
                var buf = new byte[Math.Max(0, size)];
                if (size > 0) Marshal.Copy(data, buf, 0, size);
                SteamAPI_SteamNetworkingMessage_t_Release(m);
                onPacket(buf, from);
            }
        }

        public static void Shutdown()
        {
            if (Legacy) { foreach (var p in s_p2pPeers) SteamAPI_ISteamNetworking_CloseP2PSessionWithUser(s_p2p, p); s_p2pPeers.Clear(); }
            foreach (var ident in s_ids.Values) Marshal.FreeHGlobal(ident);
            s_ids.Clear();
        }
    }

    struct Sample
    {
        public uint Seq;
        public double T;
        public float Px, Py, Pz, Qx, Qy, Qz, Qw;
        public uint Bank, Id;
        public float Frame;
        public float LookYaw, LookPitch;   // camera relative to body, radians
    }

    const string Version = "0.90";   // v0.90 (2026-12-22): sessions of up to 4. v0.80 (2026-11-29): Steam lobby sessions; a session lists only its own version
    const int PacketSize = 64;
    static readonly byte[] Magic = { (byte)'R', (byte)'8', (byte)'C', (byte)'2' };
    const int KeepSamples = 32;

    static string s_dataDir;
    static Config s_cfg;
    static UdpClient s_sock;
    static IPEndPoint s_peer;
    static readonly IPEndPoint[] s_udpPeer = new IPEndPoint[MaxSlots + 1];   // the "udp" link's friends (1 = s_peer)
    static Thread s_recvThread, s_ioThread;
    static volatile bool s_running;

    static readonly object s_lock = new object();
    // Per friend slot (1-3; index 0 unused).
    const int MaxSlots = 3;
    static readonly LinkedList<Sample>[] s_rx = { null, new LinkedList<Sample>(), new LinkedList<Sample>(), new LinkedList<Sample>() };
    static readonly bool[] s_rxDirty = new bool[MaxSlots + 1];
    static readonly ulong[] s_slot = new ulong[MaxSlots + 1];   // steam id per slot
    static readonly string[] s_snapInS = new string[MaxSlots + 1];
    static long s_sent, s_recv, s_bad;
    static string s_lastFrom = "-";
    static uint s_lastSentSeq;

    [PluginEntryPoint]
    public static void Main()
    {
        try
        {
            var exe = Process.GetCurrentProcess().MainModule.FileName;
            s_dataDir = Path.Combine(Path.GetDirectoryName(exe), "reframework", "data");
            Directory.CreateDirectory(s_dataDir);
            s_cfg = LoadConfig();
            s_running = true;
            // village-coop: HealFullModels() is RE7-only (moves RE7 Nexus model files); never run it on Village.

            // Steam starts in every mode so the in-game Connect panel can show our own
            // SteamID and switch to a friend live, even from bot mode.
            try { Steam.Init(s_cfg.steamChannel); s_steamReady = true; API.LogInfo("[CoopNet] Steam ready: " + (Steam.Legacy ? "legacy P2P (SteamNetworking005)" : "SteamNetworkingMessages")); }
            catch (Exception e) { API.LogWarning("[CoopNet] Steam unavailable: " + e.Message); }
            if (s_steamReady) BackupSaves("launch");   // a fresh copy every time the mod starts
            if (s_steamReady && !IsCopy) Steam.SetPresence("coop_re8", Version);   // friends' Connect lists show us
            if (s_steamReady && !IsCopy) { Steam.SetPresence("coop_re8_lobby", ""); Steam.InitLobbies(); }   // no session left from a crash
            if (IsCopy)
            {
                // split screen (2026-12-26): the other game on this PC, and a session that is simply there (LocalLobby)
                if (s_cfg.localPlayer != 1 && s_cfg.localPlayer != 2) throw new InvalidOperationException("local mode needs localPlayer 1 or 2");
                s_cfg.bindHost = s_cfg.peerHost = "127.0.0.1";
                s_cfg.localPort = LocalPort + s_cfg.localPlayer; s_cfg.peerPort = LocalPort + 3 - s_cfg.localPlayer;
                s_cfg.peerPorts = new List<int>();
                s_localLobby = NewLocalLobby(s_cfg.localPlayer);
            }
            s_session = new CoopSession(s_localLobby ?? (ILobbySteam)new SteamLobby(), Version, () => s_sessionClock.Elapsed.TotalSeconds);
            s_split = new SplitSwitch(s_session, OpenSplit);
            foreach (var stale in new[] { "coopnet_sessions.txt", "coopnet_invites.txt" })
                try { File.Delete(Path.Combine(s_dataDir, stale)); } catch (Exception) { }
            WriteSessionFiles();

            if (IsSteam)
            {
                if (!s_steamReady) throw new InvalidOperationException("steam mode but Steam is unavailable");
                RebuildSlots();
                API.LogInfo($"[CoopNet] steam self={Steam.SelfId} ({Steam.SelfName}) peers={PeerText}");
            }
            else if (s_cfg.mode == "bot")
            {
                API.LogInfo("[CoopNet] bot mode: fake peer around the local player");
            }
            else
            {
                var bind = new IPEndPoint(IPAddress.Parse(s_cfg.bindHost), s_cfg.localPort);
                s_sock = new UdpClient(bind);
                s_peer = s_cfg.mode == "echo"
                    ? new IPEndPoint(IPAddress.Loopback, s_cfg.localPort)
                    : new IPEndPoint(Dns.GetHostAddresses(s_cfg.peerHost)[0], s_cfg.peerPort);
                s_udpPeer[1] = s_peer;
                for (int i = 0; i < (s_cfg.peerPorts?.Count ?? 0) && i + 2 <= MaxSlots; i++)
                    s_udpPeer[i + 2] = new IPEndPoint(s_peer.Address, s_cfg.peerPorts[i]);
                StartRecv();
            }

            try { s_timerRaised = timeBeginPeriod(1) == 0; } catch (Exception) { }   // v0.52: Sleep(2) means 2 ms, not 15
            s_ioThread = new Thread(IoLoop) { IsBackground = true, Name = "CoopNet.IO" };
            s_ioThread.Start();
            API.LogInfo($"[CoopNet] started mode={s_cfg.mode} peer={PeerText} sendHz={s_cfg.sendHz}");
            WriteStatus("started");
        }
        catch (Exception e)
        {
            API.LogError("[CoopNet] start failed: " + e);
            WriteStatusSafe("start failed: " + e.Message);
        }
    }

    [PluginExitPoint]
    public static void OnUnload()
    {
        s_running = false;
        try { s_sock?.Close(); } catch { }
        s_recvThread?.Join(1000);
        s_ioThread?.Join(1000);
        try { if (s_session != null && s_session.Active) s_session.Leave(null); } catch (Exception) { }   // our lobby goes with us
        try { if (s_timerRaised) timeEndPeriod(1); } catch (Exception) { }
        if (s_steamReady && !IsCopy) { Steam.SetPresence("coop_re8", ""); Steam.SetPresence("coop_re8_to", ""); Steam.SetPresence("coop_re8_lobby", ""); }
        if (s_cfg != null && s_cfg.mode == "steam") Steam.Shutdown();
        API.LogInfo("[CoopNet] stopped");
    }

    // Split screen ("local"): the "udp" link to the other game on this PC. Nothing goes to Steam's friends or lobbies.
    const int LocalPort = 27790;
    static LocalLobby s_localLobby;
    static bool IsCopy => s_cfg != null && s_cfg.mode == "local";      // player 2's own copy of the game: always
    static bool IsLocal => IsCopy || (s_split != null && s_split.On);    // ... and player 1's game, from "split on" to "split off"
    static int LocalPlayer => IsCopy ? s_cfg.localPlayer : 1;
    static SplitSwitch s_split;
    // The two are one Steam account, and the mod knows players by their Steam number: player 2 has player 1's with the "instance" one higher
    // (+ 2^32). Nobody's own, the same in both games, never given to Steam. (Steam not answering: any number, the same in both.)
    internal static ulong LocalId(ulong steamId, int player) => (steamId != 0 ? steamId : 76561197960265729UL) + (player == 2 ? 1UL << 32 : 0);
    internal static string LocalPartyLines(int player, ulong steamId) => $"@P 0 {LocalId(steamId, player).ToString(Inv)}\n@P 1 {LocalId(steamId, 3 - player).ToString(Inv)}\n";
    static string GameDir => Path.GetDirectoryName(Path.GetDirectoryName(s_dataDir));
    static LocalLobby NewLocalLobby(int player) => new LocalLobby(player, Steam.SelfId, Version, b => SendUdp(1, b), () => s_sessionClock.Elapsed.TotalSeconds);
    static void StartRecv()
    {
        var sock = s_sock;
        s_recvThread = new Thread(() => RecvLoop(sock)) { IsBackground = true, Name = "CoopNet.Recv" };
        s_recvThread.Start();
    }
    // "split on" / "split off" (2026-12-26): the second player on this PC, while this game runs. On: the link inside the PC in place of Steam's.
    // The settings file knows nothing of it, so the next start is an ordinary one.
    static CoopSession OpenSplit()
    {
        var sock = new UdpClient(new IPEndPoint(IPAddress.Loopback, LocalPort + 1));      // (throws when somebody has the port: nothing changed then)
        s_udpPeer[1] = new IPEndPoint(IPAddress.Loopback, LocalPort + 2);
        s_sock = sock;
        s_localLobby = NewLocalLobby(1);
        return new CoopSession(s_localLobby, Version, () => s_sessionClock.Elapsed.TotalSeconds);
    }
    static string Split(string what)
    {
        if (what.StartsWith("window ", StringComparison.Ordinal)) return "split: " + OwnWindow.Put(what.Substring(7));
        if (what == "helper") return IsCopy ? "split: not in player 2's game" : SplitHelper.Start(GameDir, Environment.ProcessId);
        if (what != "on" && what != "off") return "split: on|off|helper|window <x>,<y>,<w>,<h>,<style>";
        if (s_split == null || s_cfg.mode != "steam") return "split: not in mode " + s_cfg.mode;
        bool was = s_split.On;
        var said = what == "on" ? s_split.TurnOn() : s_split.TurnOff();
        if (s_split.On == was) return said;
        s_session = s_split.Session;
        s_sessionWritten = s_findWritten = -1;
        s_sessionLinked = false;
        s_partyLast = null;
        if (s_split.On) { Steam.SetPeers(new ulong[3]); Steam.SetPresence("coop_re8_to", ""); StartRecv(); }
        else
        {
            var sock = s_sock;
            s_sock = null; s_udpPeer[1] = null; s_localLobby = null;
            try { sock?.Close(); } catch (Exception) { }
            RebuildSlots();
        }
        lock (s_lock) for (int i = 1; i <= MaxSlots; i++) ForgetSlot(i);
        if (s_split.On) SendCaps();
        return said;
    }
    // The folder in Steam's "remote" that this game saves in (coop8_split.lua sets it in the game)
    internal static string SaveDirFor(string mode, int player) => mode == "local" ? "win64_save_split" + player.ToString(Inv) : "win64_save";

    static ulong s_peerSteam;   // friend 1

    internal static ulong ParseId(string s) =>
        s != null && ulong.TryParse(s.Trim(), NumberStyles.None, Inv, out var id) && id > 76561197960265728UL ? id : 0;

    // Slots from the config: friend 1 = peerSteamId, friends 2-3 = extraPeers (no duplicates,
    // not ourselves). Applied to Steam and to the invite shown to friends.
    static void RebuildSlots()
    {
        var want = (s_cfg.peerSteamId ?? "").Trim();
        s_slot[1] = want == "self" && s_steamReady ? Steam.SelfId : ParseId(want);
        var seen = new HashSet<ulong> { s_slot[1] };
        var extras = new List<string>();
        int k = 2;
        foreach (var e in s_cfg.extraPeers ?? new List<string>())
        {
            var id = ParseId(e);
            if (id == 0 || seen.Contains(id) || (s_steamReady && id == Steam.SelfId) || k > MaxSlots) continue;
            seen.Add(id);
            s_slot[k++] = id;
            extras.Add(id.ToString(Inv));
        }
        for (; k <= MaxSlots; k++) s_slot[k] = 0;
        s_cfg.extraPeers = extras;
        s_peerSteam = s_slot[1];
        if (!s_steamReady) return;
        Steam.SetPeers(new[] { s_slot[1], s_slot[2], s_slot[3] });
        var invite = new List<string>();
        for (int i = 1; i <= MaxSlots; i++) if (s_slot[i] != 0 && s_slot[i] != Steam.SelfId) invite.Add(s_slot[i].ToString(Inv));
        Steam.SetPresence("coop_re8_to", string.Join(",", invite));
    }

    static int SlotOf(ulong id)
    {
        if (id == 0) return 0;
        for (int i = 1; i <= MaxSlots; i++) if (s_slot[i] == id) return i;
        return 0;
    }

    // Party: every 3 s each player tells the others whom it's connected to; a friend we don't
    // have yet is added in a free slot (they're already in co-op with one of our friends).
    static readonly byte[] PartyMagic = { (byte)'R', (byte)'8', (byte)'P', (byte)'1' };
    static void SendParty()
    {
        if (!IsSteam || !Steam.HasPeers) return;
        var ids = new List<string> { Steam.SelfId.ToString(Inv) };
        for (int i = 1; i <= MaxSlots; i++) if (s_slot[i] != 0) ids.Add(s_slot[i].ToString(Inv));
        var body = Encoding.UTF8.GetBytes(string.Join(",", ids));
        var pkt = new byte[4 + body.Length];
        Buffer.BlockCopy(PartyMagic, 0, pkt, 0, 4);
        Buffer.BlockCopy(body, 0, pkt, 4, body.Length);
        Steam.SendReliable(pkt);
    }
    // Players taken out of the party (v0.41: kicked, or they left) aren't added back from the
    // others' party lists for a while: id -> until (UTC ticks).
    static readonly Dictionary<ulong, long> s_blocked = new Dictionary<ulong, long>();
    static bool IsBlocked(ulong id)
    {
        lock (s_blocked)
        {
            if (!s_blocked.TryGetValue(id, out var until)) return false;
            if (DateTime.UtcNow.Ticks < until) return true;
            s_blocked.Remove(id);
            return false;
        }
    }
    static void OnParty(string text)
    {
        // v0.80: a session is its lobby's members: nobody is added from party lists then (a stranger in a public
        // session must never be linked to, or learn, the host's configured friends)
        if (s_session != null && s_session.Active) return;
        bool changed = false;
        foreach (var part in text.Split(','))
        {
            var id = ParseId(part);
            if (id == 0 || id == Steam.SelfId || SlotOf(id) != 0 || IsBlocked(id)) continue;
            if (s_slot[1] == 0) { s_cfg.peerSteamId = id.ToString(Inv); s_slot[1] = id; changed = true; continue; }
            if (s_cfg.extraPeers.Count >= MaxSlots - 1) continue;
            s_cfg.extraPeers.Add(id.ToString(Inv));
            changed = true;
        }
        if (!changed) return;
        RebuildSlots();
        SaveConfig();
        s_lastCommand = "party: now " + PeerText;
        API.LogInfo("[CoopNet] " + s_lastCommand);
    }
    static bool s_steamReady;
    static string s_lastCommand = "-";

    // In-game Connect panel: Lua writes one line to coopnet_command.txt
    // ("steam <SteamID64>" or "bot"); applied here live and saved to the config.
    static void PollCommand()
    {
        var path = Path.Combine(s_dataDir, "coopnet_command.txt");
        if (!File.Exists(path)) return;
        string cmd;
        try
        {
            cmd = File.ReadAllText(path).Trim();
            if (cmd == "") return;          // Lua is writing it right now: read on the next pass (final review 2026-11-29)
            File.Delete(path);
        }
        catch (IOException) { return; }
        var parts = cmd.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length >= 2 && parts[0] == "session")
        {
            // v0.80: Steam lobby sessions (CoopSession)
            s_lastCommand = s_session != null ? s_session.Command(cmd.Substring("session ".Length)) : "session: not ready";
            API.LogInfo("[CoopNet] " + s_lastCommand);
            ApplySessionLink();
            WriteSessionFiles();
            WriteStatus("running");
            return;
        }
        if (parts.Length >= 2 && parts[0] == "split")
        {
            s_lastCommand = Split(string.Join(" ", parts, 1, parts.Length - 1));
            API.LogInfo("[CoopNet] " + s_lastCommand);
            WriteSessionFiles();
            WriteStatus("running");
            return;
        }
        if (IsLocal && parts.Length > 0 && parts[0] != "backup" && parts[0] != "report")
        {
            s_lastCommand = "split screen: not '" + parts[0] + "'";       // (friends, bots: never saved to a copy's settings)
            WriteStatus("running");
            return;
        }
        // joining a friend by hand, adding, removing or leaving co-op ends a session first
        if (parts.Length >= 1 && (parts[0] == "steam" || parts[0] == "steamadd" || parts[0] == "steamremove" || parts[0] == "steamleave")
            && s_session != null && s_session.Active)
        {
            s_session.Leave(null);
            ApplySessionLink();
            WriteSessionFiles();
        }
        if (parts.Length == 2 && parts[0] == "steam" && s_steamReady &&
            ulong.TryParse(parts[1], NumberStyles.None, Inv, out var id) && id > 76561197960265728UL)
        {
            s_cfg.mode = "steam";
            s_cfg.peerSteamId = parts[1];
            lock (s_blocked) s_blocked.Remove(id);   // connecting by hand lifts a block
            RebuildSlots();   // also shows as an invite on the friend's side
            s_lastCommand = "connected to " + parts[1];
        }
        else if (parts.Length == 2 && parts[0] == "steamadd" && s_steamReady && ParseId(parts[1]) != 0)
        {
            // Another friend (v0.29): friend 1 if there's none yet, else the next free slot.
            s_cfg.mode = "steam";
            var addId = ParseId(parts[1]);
            lock (s_blocked) s_blocked.Remove(addId);   // adding by hand lifts a block
            if (SlotOf(addId) == 0)
            {
                if (s_slot[1] == 0) s_cfg.peerSteamId = parts[1];
                else if (s_cfg.extraPeers.Count < MaxSlots - 1) s_cfg.extraPeers.Add(parts[1]);
                else { s_lastCommand = "party full (4 players)"; WriteStatus("running"); return; }
            }
            RebuildSlots();
            s_lastCommand = "added " + parts[1];
            SaveConfig();
            WriteStatus("running");
            return;   // the other friends' samples stay
        }
        else if (parts.Length == 2 && parts[0] == "steamremove")
        {
            var rid = ParseId(parts[1]);
            int rs = SlotOf(rid);
            if (rs == 1)
            {
                // Friend 2 moves up to friend 1.
                s_cfg.peerSteamId = s_cfg.extraPeers.Count > 0 ? s_cfg.extraPeers[0] : "";
                if (s_cfg.extraPeers.Count > 0) s_cfg.extraPeers.RemoveAt(0);
            }
            else if (rs > 1) s_cfg.extraPeers.Remove(rid.ToString(Inv));
            RebuildSlots();
            lock (s_lock) for (int i = 1; i <= MaxSlots; i++) ForgetSlot(i);
            s_lastCommand = "removed " + parts[1];
            SaveConfig();
            WriteStatus("running");
            return;
        }
        else if (parts.Length == 1 && parts[0] == "steamleave")
        {
            // Leave the party (v0.40, the in-game co-op menu): no friends, no invites.
            s_cfg.peerSteamId = "";
            s_cfg.extraPeers = new List<string>();
            RebuildSlots();
            lock (s_lock) for (int i = 1; i <= MaxSlots; i++) ForgetSlot(i);
            s_lastCommand = "left the party";
            SaveConfig();
            WriteStatus("running");
            return;
        }
        else if (parts.Length == 3 && parts[0] == "steamblock" && ParseId(parts[1]) != 0
            && int.TryParse(parts[2], NumberStyles.None, Inv, out var blockSec))
        {
            // Not added back from party lists for a while (v0.41: a kick, or they left).
            lock (s_blocked) s_blocked[ParseId(parts[1])] = DateTime.UtcNow.AddSeconds(Math.Min(blockSec, 3600)).Ticks;
            s_lastCommand = "blocked " + parts[1] + " for " + blockSec + " s";
            WriteStatus("running");
            return;
        }
        else if (parts.Length == 2 && parts[0] == "botcount" && int.TryParse(parts[1], NumberStyles.None, Inv, out var bc))
        {
            s_cfg.botCount = Math.Max(1, Math.Min(MaxSlots, bc));
            lock (s_lock) for (int i = 2; i <= MaxSlots; i++) ForgetSlot(i);
            s_lastCommand = "bots: " + s_cfg.botCount;
            SaveConfig();
            WriteStatus("running");
            return;
        }
        else if (parts.Length == 1 && parts[0] == "bot")
        {
            s_cfg.mode = "bot";
            s_cfg.botChapter = -1;   // a fresh bot stands in our chapter (it was saved with the config)
            if (s_steamReady) Steam.SetPresence("coop_re8_to", "");
            s_lastCommand = "bot test";
        }
        else if (parts.Length >= 2 && parts[0] == "botevent")
        {
            Bot.QueueEvent(s_cfg, cmd.Substring("botevent ".Length));   // the bot "does" something
            s_lastCommand = "bot event: " + cmd.Substring("botevent ".Length);
            WriteStatus("running");
            return;
        }
        else if (parts.Length == 2 && parts[0] == "botmode" && (parts[1] == "follow" || parts[1] == "circle" || parts[1] == "stay"))
        {
            s_cfg.botMode = parts[1];
            Bot.Recenter();   // circle mode starts around where we are now
            s_lastCommand = "bot mode: " + parts[1];
            SaveConfig();
            WriteStatus("running");
            return;
        }
        else if (parts.Length == 1 && parts[0] == "botrecenter")
        {
            Bot.Recenter();   // centre on the next position we send
            s_lastCommand = "bot re-centred";
            WriteStatus("running");
            return;
        }
        else if (parts.Length == 2 && parts[0] == "botchapter" && int.TryParse(parts[1], NumberStyles.AllowLeadingSign, Inv, out var ch))
        {
            s_cfg.botChapter = ch;   // test "Join my friend": the bot claims another chapter
            s_lastCommand = "bot chapter " + ch;
            WriteStatus("running");
            return;   // not saved: the next launch starts with the bot beside us again
        }
        else if (parts.Length == 1 && parts[0] == "report")
        {
            s_lastCommand = MakeReport();
            WriteStatus("running");
            return;
        }
        else if (parts.Length == 2 && parts[0] == "backup")
        {
            BackupSaves(parts[1]);
            s_lastCommand = "save backup (" + parts[1] + ")";
            WriteStatus("running");
            return;   // nothing else changes
        }
        else
        {
            s_lastCommand = "rejected: " + cmd;
            WriteStatus("running");
            return;
        }
        lock (s_lock) for (int i = 1; i <= MaxSlots; i++) ForgetSlot(i);   // drop the old peers' samples
        SaveConfig();
        API.LogInfo("[CoopNet] command: " + s_lastCommand);
        WriteStatus("running");
    }

    // Events --------------------------------------------------------------------------
    // Things that happen once (an enemy died) go reliably, as "R8E1" + UTF-8 text.
    // Lua -> coopnet_ev_out.txt: "<id>	<text>" lines with ever-growing ids; we send each
    // new id once. Received events -> coopnet_ev_in.txt: "<n>	<text>" (last 400), and
    // Lua handles each n once.
    static readonly byte[] EventMagic = { (byte)'R', (byte)'8', (byte)'E', (byte)'1' };
    static readonly List<(long n, long t, string text)> s_evIn = new List<(long, long, string)>();
    static long s_evInCount, s_evOutLast = -1, s_evSent, s_evRecv;
    static bool s_evInDirty;

    static byte[] EncodeEvent(string text)
    {
        var body = Encoding.UTF8.GetBytes(text);
        var pkt = new byte[4 + body.Length];
        Buffer.BlockCopy(EventMagic, 0, pkt, 0, 4);
        Buffer.BlockCopy(body, 0, pkt, 4, body.Length);
        return pkt;
    }

    static bool IsEvent(byte[] d) =>
        d.Length >= 4 && d[0] == EventMagic[0] && d[1] == EventMagic[1] && d[2] == EventMagic[2] && d[3] == EventMagic[3];

    static void OnEvent(string text, int slot)
    {
        if (slot > 1) text = "@" + slot.ToString(Inv) + " " + text;   // friends 2-3 (v0.29)
        int lost;
        lock (s_lock)
        {
            // With the time it arrived (v0.39, Unix seconds): events wait in the file while the
            // game loads, and Lua skips the ones too old to act on (a scene started minutes ago).
            s_evIn.Add((++s_evInCount, DateTimeOffset.UtcNow.ToUnixTimeSeconds(), text.Replace('\n', ' ').Replace('\r', ' ')));
            // v0.32: was 50; events wait in the file while the game loads. (audit 2026-12-18: what goes first, EvInTrim)
            lost = EvInTrim(s_evIn, 400, s_evAck >= s_evInCount ? 0 : s_evAck);
            s_evInLost += lost;
            s_evInDirty = true;
            s_evRecv++;
        }
        long now = Environment.TickCount64;
        if (lost > 0 && (s_evInLostSaidAt == 0 || now - s_evInLostSaidAt >= 10000))
        {
            s_evInLostSaidAt = now;
            API.LogWarning($"[CoopNet] more than 400 events from the friend waited for the game: the oldest are dropped ({s_evInLost} so far)");
        }
    }

    static long s_evPartial;   // reads that caught the file half-written (v0.39)

    // What another player's packets may cost this game (audit 2026-12-18) ---------------------------------------------
    // The longest event or whole snapshot taken from a friend. Ours are far smaller (an event is a line of text, the
    // longest a few KB; a snapshot 6000 bytes, SnapMaxBytes); Steam's reliable channel carries up to 1 MB, and what came
    // was kept (400 events) or written into coopnet_rx.txt again at every write (a snapshot).
    internal const int MaxEventBytes = 65536;
    static long s_evTooLong, s_evInLost, s_evInLostSaidAt;

    // What waits for Lua, kept to max (events wait through a loading screen while the friend plays on). First go the
    // ones Lua took already; then a state line a later one replaces (the friend's health, an enemy's); then sounds and
    // shots (over by then); only then the oldest, and those are lost: their count is returned.
    internal static int EvInTrim(List<(long n, long t, string text)> list, int max, long acked)
    {
        int over = list.Count - max;
        if (over <= 0) return 0;
        int k = 0;
        while (k < over && list[k].n <= acked) k++;
        if (k > 0) { list.RemoveRange(0, k); over -= k; }
        if (over <= 0) return 0;
        var newest = new Dictionary<string, int>();
        var keys = new string[list.Count];
        for (int i = 0; i < list.Count; i++) { keys[i] = EvStateKey(list[i].text); if (keys[i] != null) newest[keys[i]] = i; }
        var drop = new bool[list.Count];
        int dropped = 0, lost = 0;
        for (int i = 0; i < list.Count && dropped < over; i++)
            if (keys[i] != null && newest[keys[i]] != i) { drop[i] = true; dropped++; }
        for (int i = 0; i < list.Count && dropped < over; i++)
            if (!drop[i] && EvMomentary(list[i].text)) { drop[i] = true; dropped++; }
        for (int i = 0; i < list.Count && dropped < over; i++)
            if (!drop[i]) { drop[i] = true; dropped++; lost++; }
        int w = 0;
        for (int i = 0; i < list.Count; i++) if (!drop[i]) list[w++] = list[i];
        list.RemoveRange(w, list.Count - w);
        return lost;
    }
    // (an event's text without the "@<slot> " of friends 2-3, and that mark)
    static string EvBody(string text, out string slot)
    {
        slot = "";
        if (text.Length > 3 && text[0] == '@' && text[2] == ' ' && char.IsDigit(text[1])) { slot = text.Substring(0, 3); return text.Substring(3); }
        return text;
    }
    // A line whose newer one replaces it: "hp <share>" (the friend's health), "ehp <id> <hp>" (one enemy's); else null.
    static string EvStateKey(string text)
    {
        var b = EvBody(text, out var slot);
        if (b.StartsWith("hp ", StringComparison.Ordinal)) return slot + "hp";
        if (b.StartsWith("ehp ", StringComparison.Ordinal))
        {
            int sp = b.IndexOf(' ', 4);
            return sp > 4 ? slot + b.Substring(0, sp) : null;
        }
        return null;
    }
    // A weapon's sound or shot: of the moment, nothing to catch up on.
    static bool EvMomentary(string text)
    {
        var b = EvBody(text, out var slot);
        return b.StartsWith("wsnd ", StringComparison.Ordinal) || b == "wshot" || b.StartsWith("wshot ", StringComparison.Ordinal);
    }

    // Events to a friend go the old way (each whole on Steam's reliable channel) once its plugin had EvCapsWaitMs to say
    // it takes quick ones and never did - or did, and hasn't for EvSend.GiveUpMs. (It was 10 s, CapsKeepMs: a gap that
    // long in the link sent everything waiting again as whole events, also what had arrived unanswered - twice then, R8E1
    // has no numbers - and of an event in pieces only the pieces not answered yet, as an event of its own. Through a gap
    // quick packets are sent again till answered, and the friend's plugin hands each on once.)
    internal static bool EvOldWayNow(bool saidOnce, long sinceSaidMs, long sinceMadeMs) =>
        sinceMadeMs >= EvCapsWaitMs && (!saidOnce || sinceSaidMs > EvSend.GiveUpMs);

    // A world is taken only when our game asked for one, and only that one (it took any with id 0 when none was asked:
    // a megabyte unpacked and written to disk at a friend's word).
    internal static bool WorldWanted(uint asked, uint id) => asked != 0 && id == asked;

    // A friend's sample is used only with numbers a player can have: a NaN or a position 10^30 m away went into the
    // friend's body, the marker and every distance to "the friend" (who is nearer to an enemy...).
    static bool Num(float v, float max) => float.IsFinite(v) && v >= -max && v <= max;
    internal static bool SaneSample(double t, float px, float py, float pz, float qx, float qy, float qz, float qw, float frame, float yaw, float pitch) =>
        double.IsFinite(t) && Num(px, 1e6f) && Num(py, 1e6f) && Num(pz, 1e6f)
        && Num(qx, 2f) && Num(qy, 2f) && Num(qz, 2f) && Num(qw, 2f) && Num(frame, 1e7f) && Num(yaw, 1e6f) && Num(pitch, 1e6f);

    // The config file's text. A damaged one (cut off by a crash or a full disk: co-op said "start failed" at every
    // launch from then on) is put aside as coopnet_config.json.bad, and the last one that read well
    // (coopnet_config.json.bak, kept at every good start) takes its place - or new Steam settings, as the installer's.
    static bool ConfigReads(string text)
    {
        try { return !string.IsNullOrWhiteSpace(text) && JsonSerializer.Deserialize<Config>(text) != null; }
        catch (JsonException) { return false; }
    }
    static void WriteWhole(string path, string text)
    {
        for (int i = 0; i < 10; i++) { if (TryWriteFile(path, text)) return; Thread.Sleep(20); }      // (open elsewhere just then)
        throw new IOException("can't write " + Path.GetFileName(path) + ": another program has it open");
    }
    internal static string LoadConfigText(string path)
    {
        var text = File.ReadAllText(path);
        if (ConfigReads(text))
        {
            try { if (!File.Exists(path + ".bak") || File.ReadAllText(path + ".bak") != text) WriteWhole(path + ".bak", text); }
            catch (Exception) { }
            return text;
        }
        string kept = null;
        try { if (File.Exists(path + ".bak")) kept = File.ReadAllText(path + ".bak"); } catch (Exception) { }
        bool fromKept = kept != null && ConfigReads(kept);
        if (!fromKept) kept = JsonSerializer.Serialize(new Config { mode = "steam" }, new JsonSerializerOptions { WriteIndented = true });
        try { File.Move(path, path + ".bad", true); } catch (Exception) { }
        try { WriteWhole(path, kept); } catch (Exception) { }
        API.LogWarning("[CoopNet] coopnet_config.json couldn't be read (kept as coopnet_config.json.bad): "
            + (fromKept ? "the settings of the last good start are used" : "new Steam settings are used; pick your friend again (F9)"));
        return kept;
    }

    static void PumpEventsOut(string path)
    {
        // (2026-12-23) the same lines in the kept-open file, once Lua writes there (see OpenEvLink); the .txt first while the count
        // hasn't started (-1: this plugin was reloaded in the running game, what that file holds was sent before)
        var inPlace = s_evOutLast >= 0 ? s_evLink?.Take() : null;
        if (inPlace != null)
        {
            var stop = inPlace.LastIndexOf('\n');
            if (stop > 0) SendEvents(inPlace.Substring(0, stop).Split('\n'));
            if (s_evMarkPath == null) { s_evMarkPath = path; EvMark(path, s_evOutLast); }
            return;
        }
        if (!Touched(path, s_wEv)) return;   // v0.52: not written since the last look
        string[] lines;
        try
        {
            using var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            using var sr = new StreamReader(fs);
            var all = sr.ReadToEnd();
            // Lua rewrites the whole file for every batch, so a read can land halfway through
            // the write (v0.39). Only lines ended by '\n' are whole: a cut-off last line went
            // out cut off before (and its id was marked sent, so the rest was never sent).
            var end = all.LastIndexOf('\n');
            if (end < all.Length - 1) { s_evPartial++; s_wEv.Retry = true; }
            if (end < 0) return;
            lines = all.Substring(0, end).Split('\n');
        }
        catch (FileNotFoundException) { if (s_evOutLast < 0) s_evOutLast = 0; return; }   // nothing sent yet
        catch (IOException) { s_wEv.Retry = true; return; }
        catch (UnauthorizedAccessException) { s_wEv.Retry = true; return; }
        SendEvents(lines);
    }
    static void SendEvents(string[] lines)
    {
        foreach (var text in EvOutNew(lines, ref s_evOutLast))
        {
            // to every friend, the way its plugin takes them (EvFlush, see "Events in quick packets")
            if (IsSteam || s_sock != null) { EvTarget(text, out var said); if (WorldLane.AskedId(said) is var ask && ask != 0) s_worldAsked = ask; if (EvQueue(text)) s_evSent++; }
            // The bot copies our moves, so it also holds what we hold.
            else if (s_cfg.mode == "bot" && (text.StartsWith("weapon ") || text.StartsWith("bank ") || text.StartsWith("grip ")
                || text.StartsWith("talk ") || text.StartsWith("catchup ") || text.StartsWith("hp ")
                || text.StartsWith("gsnd ") || text.StartsWith("gshot ") || text.StartsWith("gfx ") || text.StartsWith("gswing ")))
                Bot.QueueEvent(s_cfg, text);
        }
    }

    // The lines of Lua's file not sent yet, in order (last: the highest id sent, kept by the caller). On the first look
    // after this plugin (re)started in a running game (last < 0) what's in the file was sent before: only noted.
    internal static List<string> EvOutNew(string[] lines, ref long last)
    {
        var send = new List<string>();
        bool first = last < 0;
        foreach (var line in lines)
        {
            var tab = line.IndexOf('\t');
            if (tab <= 0 || !long.TryParse(line.AsSpan(0, tab), NumberStyles.None, Inv, out var id)) continue;
            if (first) { last = Math.Max(last, id); continue; }
            if (id <= last) continue;
            last = id;
            send.Add(line.Substring(tab + 1).TrimEnd('\r'));
        }
        if (last < 0) last = 0;
        return send;
    }
    // Where the count of Lua's events starts when this plugin starts (audit 2026-12-18). A file an EARLIER run of the game
    // left holds that run's ids, and nothing in it is this run's: it is deleted and the count starts at 0, so every line
    // Lua writes is new. (Before, its highest id counted as "sent before". Lua's ids came from (os.time() % 1000000) * 1000
    // up to v0.5.16, starting again from 0 every 11.57 days: in the first run after such a moment every event was skipped,
    // all run long, with no word in the log - the moves and snapshots still flowed.) A file written in THIS run (the
    // plugin was reloaded in the running game) was sent before: -1, its lines are only noted (EvOutNew).
    internal static long EvOutStart(string path, DateTime processStartUtc)
    {
        try
        {
            var fi = new FileInfo(path);
            if (!fi.Exists) return 0;
            if (fi.LastWriteTimeUtc >= processStartUtc) return -1;
            fi.Delete();
            return 0;
        }
        catch (Exception) { return -1; }      // (can't tell: as before)
    }
    // 2026-12-23: every event Lua sent opened and rewrote coopnet_ev_out.txt (its newest 200 lines), 5 ms of a frame each: with
    // three in one frame the game stood for 15 ms, all through a fight. Lua writes the same lines in place into this one now, kept
    // open by both (LinkFile), once we say we read it ("@O 1" after the "@P" lines of what it reads): an older CoopNet never does,
    // and Lua keeps to the .txt. Opened = emptied, so it can't say what was sent before: the .txt does (EvMark).
    static LinkFile s_evLink;
    static string s_evMarkPath;                              // the .txt, once Lua's events come in place
    internal static void OpenEvLink(string path)
    {
        try { s_evLink = new LinkFile(path); lock (s_lock) s_evInDirty = true; }
        catch (Exception e) { s_evLink = null; API.LogWarning("[CoopNet] the events' file can't be kept open, the older way is used: " + e.Message); }
    }
    // "All up to this one was sent": left in the .txt when Lua's events begin to come in place and when we stop. The next CoopNet
    // started in this run of the game, an older one too, only notes what it finds there (EvOutStart, EvOutNew) and goes on from it.
    // (Without it Lua's kept lines, written whole each time, all went out again after a reload: t_ev_reload.)
    internal static void EvMark(string path, long last) { try { File.WriteAllText(path, last.ToString(Inv) + "\t\n"); } catch (Exception) { } }

    static void WriteEventsInIfDirty(string path)
    {
        string text;
        lock (s_lock)
        {
            if (!s_evInDirty) return;
            s_evInDirty = false;
            var sb = new StringBuilder();
            foreach (var (n, t, e) in s_evIn) sb.Append(n.ToString(Inv)).Append('\t').Append(t.ToString(Inv)).Append('\t').Append(e).Append('\n');
            text = sb.ToString();
        }
        File.WriteAllText(path + ".tmp", text);
        File.Move(path + ".tmp", path, true);
    }

    // Events in quick packets (playtest 2026-12-05) -----------------------------------------------------------------
    // For the friend's whole first session nothing its game sent reliably reached the owner's (its look, its knife, its
    // joins: ~1900 events) while its quick packets (its moves, its snapshots) kept coming, and the owner's events reached
    // it: Steam's reliable stream from the friend was dead. Both games had dropped and made again their link to the other
    // as the lobby formed (Steam.SetPeers closed the session then; it no longer does). Now a friend whose plugin says it
    // takes them so ("R8K2", sent with "R8K1") gets events as quick packets that its plugin answers; one not answered goes
    // again, and the friend's plugin hands them on in order and once each (EvSend, EvTake). A friend with an older plugin
    // gets "R8E1" on Steam's reliable channel, as before. A new friend's first events wait up to EvCapsWaitMs for its
    // plugin to say which.
    //   "R8E2" + u32 run + u32 base + u8 count + count x (u32 seq, u8 more, u16 length, text): base = the oldest event the
    //     friend still has to take; a long event goes in pieces ("more" = 1 on all but the last)
    //   "R8A2" + u32 run + u32 got: the friend has every event of that run up to got
    //   "R8K2": "I take R8E2" (every 2 s with "R8K1", when a friend is linked, and in answer to a friend's first)
    internal static readonly byte[] Ev2Magic = { (byte)'R', (byte)'8', (byte)'E', (byte)'2' };
    static readonly byte[] EvAckMagic = { (byte)'R', (byte)'8', (byte)'A', (byte)'2' };
    static readonly byte[] Caps2Magic = { (byte)'R', (byte)'8', (byte)'K', (byte)'2' };
    internal const int EvMaxPacket = Steam.P2PMaxUnreliable, Ev2Header = 13, Ev2RecHeader = 7;
    internal const int Ev2Room = EvMaxPacket - Ev2Header - Ev2RecHeader;      // the most text in one piece
    internal const long EvCapsWaitMs = 3000;
    static readonly object s_evLock = new object();      // (never held while taking s_lock)
    static readonly EvSend[] s_evOut = new EvSend[MaxSlots + 1];
    static readonly EvTake[] s_evTake = new EvTake[MaxSlots + 1];
    static readonly ulong[] s_caps2Peer = new ulong[MaxSlots + 1];   // who in each slot said "R8K2" (0: nobody yet)
    static readonly long[] s_caps2At = new long[MaxSlots + 1];       // and when it last did (Environment.TickCount64)
    static long s_evE1, s_evOldSent, s_evOldResent, s_evOldAcked, s_evOldExpired, s_evOldDup, s_evOldSkipped, s_evOldTooLong;

    internal static bool IsEv2(byte[] d) => HasMagic(d, Ev2Magic);
    static bool HasMagic(byte[] d, byte[] m) => d.Length >= 4 && d[0] == m[0] && d[1] == m[1] && d[2] == m[2] && d[3] == m[3];
    internal static void PutU32(byte[] b, int at, uint v)
    {
        b[at] = (byte)v; b[at + 1] = (byte)(v >> 8); b[at + 2] = (byte)(v >> 16); b[at + 3] = (byte)(v >> 24);
    }
    internal static uint GetU32(byte[] b, int at) => (uint)(b[at] | b[at + 1] << 8 | b[at + 2] << 16 | b[at + 3] << 24);
    internal static byte[] EvAckPacket(uint run, uint got)
    {
        var p = new byte[12];
        Buffer.BlockCopy(EvAckMagic, 0, p, 0, 4);
        PutU32(p, 4, run);
        PutU32(p, 8, got);
        return p;
    }
    internal static bool EvAckRead(byte[] d, out uint run, out uint got)
    {
        run = got = 0;
        if (d.Length < 12 || !HasMagic(d, EvAckMagic)) return false;
        run = GetU32(d, 4);
        got = GetU32(d, 8);
        return true;
    }

    // A slot that has a friend to send events to, and who: over Steam its friend's id; on a udp link the slot.
    static bool EvSlotLive(int i) => IsSteam ? s_slot[i] != 0 : s_sock != null && s_udpPeer[i] != null;
    static ulong EvPeerOf(int i) => IsSteam ? s_slot[i] : (ulong)i;
    // Quick-packet events to a slot's friend while its plugin keeps saying it takes them (every 2 s): one that stops
    // (another plugin took its place) gets them the old way CapsKeepMs after it last said so, as with snapshot parts.
    internal static bool EvQuickTo(ulong[] saidBy, long[] saidAt, ulong peerNow, int slot, long now) =>
        saidBy[slot] != 0 && saidBy[slot] == peerNow && saidAt[slot] != 0 && now - saidAt[slot] <= CapsKeepMs;
    static bool Caps2(int i) => EvQuickTo(s_caps2Peer, s_caps2At, EvPeerOf(i), i, Environment.TickCount64);
    static uint NewEvRun() => BitConverter.ToUInt32(Guid.NewGuid().ToByteArray(), 8) | 1u;
    // (with s_evLock held) a slot's link to its friend, or what it took from it, let go; its counts kept for the status
    static void RetireOut(int i)
    {
        var l = s_evOut[i];
        if (l != null) { s_evOldSent += l.Sent; s_evOldResent += l.Resent; s_evOldAcked += l.Acked; s_evOldExpired += l.Expired; }
        s_evOut[i] = null;
    }
    static void RetireTake(int i)
    {
        var t = s_evTake[i];
        if (t != null) { s_evOldDup += t.Dup; s_evOldSkipped += t.Skipped; s_evOldTooLong += t.TooLong; }
        s_evTake[i] = null;
    }

    // Who an event of ours is for: "@>2 text" for friend 2 alone (2026-12-22: 0 = everyone, -1 = a friend there can't be),
    // and the text without that mark.
    internal static int EvTarget(string text, out string body)
    {
        body = text;
        if (text.Length < 5 || text[0] != '@' || text[1] != '>' || text[3] != ' ' || !char.IsDigit(text[2])) return 0;
        body = text.Substring(4);
        int slot = text[2] - '0';
        return slot >= 1 && slot <= MaxSlots ? slot : -1;
    }

    // An event from Lua, for every friend or the one it is addressed to; EvFlush sends it the way each friend's plugin
    // takes it.
    static bool EvQueue(string line)
    {
        int only = EvTarget(line, out var text);
        if (only < 0) return false;
        var body = Encoding.UTF8.GetBytes(text);
        if (body.Length > MaxEventBytes)      // (the friend's plugin wouldn't take it either)
        {
            if (Interlocked.Increment(ref s_evTooLong) == 1) API.LogWarning($"[CoopNet] an event of {body.Length} bytes isn't sent (the most is {MaxEventBytes}): {text.Substring(0, Math.Min(40, text.Length))}...");
            return false;
        }
        long now = Environment.TickCount64;
        bool any = false;
        lock (s_evLock)
            for (int i = 1; i <= MaxSlots; i++)
            {
                if (!EvSlotLive(i) || (only != 0 && i != only)) continue;
                var l = s_evOut[i];
                if (l == null || l.Peer != EvPeerOf(i))
                {
                    RetireOut(i);
                    s_evOut[i] = l = new EvSend(EvPeerOf(i), now) { Run = NewEvRun() };
                }
                l.Add(body, now);
                any = true;
            }
        return any;
    }

    // Each friend's due events: in quick packets to one whose plugin takes them so; to the others, once they've had
    // EvCapsWaitMs to say so, each one whole on Steam's reliable channel ("R8E1"), as before.
    static void EvFlush()
    {
        long now = Environment.TickCount64;
        for (int i = 1; i <= MaxSlots; i++)
        {
            List<byte[]> quick = null;
            List<string> whole = null;
            lock (s_evLock)
            {
                var l = s_evOut[i];
                if (l == null || l.Waiting == 0) continue;
                if (!EvSlotLive(i) || l.Peer != EvPeerOf(i)) { RetireOut(i); continue; }
                long expired = l.Expired;
                bool said = s_caps2Peer[i] != 0 && s_caps2Peer[i] == EvPeerOf(i);
                long sinceSaid = now - s_caps2At[i];
                if (said && sinceSaid <= EvSend.GiveUpMs) quick = l.Due(l.Run, now);
                else if (EvOldWayNow(said, sinceSaid, now - l.Made))
                {
                    whole = l.TakeWhole();
                    s_evE1 += whole.Count;
                    if (!l.SaidOld) { l.SaidOld = true; API.LogInfo($"[CoopNet] events to friend {i} go on the reliable channel: its plugin doesn't say it takes quick ones"); }
                }
                if (l.Expired > expired)
                    API.LogWarning($"[CoopNet] events to friend {i}: no answer for {EvSend.GiveUpMs / 1000} s, {l.Expired - expired} dropped");
            }
            if (quick != null) foreach (var p in quick) SendToSlot(i, p, false);
            if (whole != null) foreach (var t in whole) SendToSlot(i, EncodeEvent(t), true);
        }
    }

    static void SendToSlot(int slot, byte[] pkt, bool reliable)
    {
        if (IsSteam)
        {
            ulong p = s_slot[slot];
            if (p == 0) return;
            if (reliable) Steam.SendToReliable(p, pkt); else Steam.SendTo(p, pkt);
        }
        else SendUdp(slot, pkt);
    }

    // "R8E2" from a friend: its events handed on in order, and answered.
    static void OnEv2(byte[] data, int slot)
    {
        List<string> texts;
        uint run, got;
        lock (s_evLock) texts = (s_evTake[slot] ??= new EvTake()).Take(data, out run, out got);
        if (texts == null) return;
        SendToSlot(slot, EvAckPacket(run, got), false);
        foreach (var t in texts) OnEvent(t, slot);
    }

    // "R8A2" from a friend: what it has of the events we sent it.
    static void OnEvAck(byte[] data, int slot)
    {
        if (!EvAckRead(data, out var run, out var got)) return;
        lock (s_evLock)
        {
            var l = s_evOut[slot];
            if (l != null && l.Run == run) l.Ack(got, Environment.TickCount64);
        }
    }

    // "R8K2" from a friend: its plugin takes events in quick packets. Said back at once the first time, so both know.
    static void OnCaps2(int slot)
    {
        bool first;
        lock (s_evLock)
        {
            first = !Caps2(slot);
            s_caps2Peer[slot] = EvPeerOf(slot);
            s_caps2At[slot] = Environment.TickCount64;
        }
        if (!first) return;
        API.LogInfo($"[CoopNet] friend {slot}'s plugin takes events in quick packets: they go so, answered, sent again till they're in");
        SendCaps();
    }

    // The host's world for a guest (2026-12-15) -----------------------------------------------------------------------
    // Lua -> coopnet_world_out.txt ("world <stamp>", the text, "end <stamp>"; deleted once read) goes to friend 1
    // (coopnet_world_out2.txt and 3: to friends 2 and 3, 2026-12-22), in quick
    // packets of its own (WorldSend); a world that came whole is written to coopnet_world_in.txt the same way. How far both
    // are is in coopnet_world_state.txt: "out <stamp> going|sent|failed <n>/<m>", "in <stamp> going|ready|bad <n>/<m>".
    static readonly object s_worldLock = new object();      // (never held while taking another lock)
    static readonly WorldSend[] s_worldSend = new WorldSend[MaxSlots + 1];         // (a guest each)
    static WorldTake s_worldTake;
    static volatile uint s_worldAsked;          // the world our game asked for last: no other is taken
    static readonly string[] s_worldOutState = { "", "", "", "" };
    static string s_worldInState = "", s_worldWritten = "";
    internal static string WorldOutFile(int slot) => slot == 1 ? "coopnet_world_out.txt" : $"coopnet_world_out{slot.ToString(Inv)}.txt";
    // the state file: friend 1's "out" line, "in", then friends 2's and 3's "out" lines, if any
    internal static string WorldStateText(string[] outs, string inn)
    {
        var s = outs[1] + "\n" + inn + "\n";
        for (int k = 2; k < outs.Length; k++) if (outs[k].Length > 0) s += outs[k] + " to " + k.ToString(Inv) + "\n";
        return s;
    }
    static long s_worldLook, s_worldSay;

    static void OnWorldPart(byte[] data, int slot)
    {
        if (slot != 1 || data.Length < WorldLane.Header || !WorldWanted(s_worldAsked, GetU32(data, 4))) return;
        byte[] answer, body;
        lock (s_worldLock)
        {
            var t = s_worldTake ??= new WorldTake();
            answer = t.Add(data, Environment.TickCount64, out body);
            if (answer != null) s_worldInState = $"in {t.Id} going {t.Have}/{t.Count}";
        }
        if (answer == null) return;
        SendToSlot(slot, answer, false);
        if (body == null) { if (s_worldTake is { Whole: true } w) lock (s_worldLock) s_worldInState = $"in {w.Id} ready {w.Count}/{w.Count}"; return; }
        uint id = GetU32(data, 4);
        var text = WorldLane.Unpack(body);
        if (text != null)
        {
            var path = Path.Combine(s_dataDir, "coopnet_world_in.txt");
            try { File.WriteAllText(path + ".tmp", "world " + id.ToString(Inv) + "\n" + text + "\nend " + id.ToString(Inv) + "\n"); File.Move(path + ".tmp", path, true); }
            catch (Exception e) { API.LogWarning("[CoopNet] the host's world couldn't be written: " + e.Message); text = null; }
        }
        lock (s_worldLock)
        {
            int n = s_worldTake?.Count ?? 0;
            if (text == null) s_worldTake = new WorldTake();      // (a state "bad" isn't written over by a late packet's "ready")
            s_worldInState = $"in {id} {(text != null ? "ready" : "bad")} {n}/{n}";
        }
        API.LogInfo($"[CoopNet] a world came in: {body.Length} bytes, {(text != null ? text.Length + " unpacked" : "not readable")}");
    }

    static void OnWorldAck(byte[] data, int slot)
    {
        if (slot >= 1 && slot <= MaxSlots) lock (s_worldLock) s_worldSend[slot]?.Ack(data, Environment.TickCount64);
    }

    static void PumpWorld()
    {
        long now = Environment.TickCount64;
        if (now - s_worldLook >= 50)
        {
            s_worldLook = now;
            for (int k = 1; k <= MaxSlots; k++)
            {
                var path = Path.Combine(s_dataDir, WorldOutFile(k));
                try
                {
                    if (!File.Exists(path) || !WorldLane.ReadOut(File.ReadAllText(path), out var stamp, out var text)) continue;
                    File.Delete(path);
                    var body = EvSlotLive(k) ? WorldLane.Pack(text) : null;
                    lock (s_worldLock)
                    {
                        s_worldSend[k] = body != null && body.Length <= WorldLane.Room * WorldLane.MaxParts ? new WorldSend(stamp, body) : null;
                        s_worldOutState[k] = s_worldSend[k] == null ? $"out {stamp} failed 0/0" : $"out {stamp} going 0/{s_worldSend[k].Count}";
                    }
                    API.LogInfo($"[CoopNet] a world to send{(k > 1 ? " to friend " + k : "")}: {text.Length} characters, {(body == null ? "no friend or not packed" : body.Length + " bytes")}");
                }
                catch (IOException) { }                     // Lua is writing it: next time
                catch (UnauthorizedAccessException) { }
            }
        }
        for (int k = 1; k <= MaxSlots; k++)
        {
            List<byte[]> due = null;
            lock (s_worldLock)
            {
                var w = s_worldSend[k];
                if (w == null) continue;
                if (w.Done) { s_worldOutState[k] = $"out {w.Id} sent {w.Count}/{w.Count}"; s_worldSend[k] = null; }
                else if (w.GaveUp(now)) { s_worldOutState[k] = $"out {w.Id} failed {w.Acked}/{w.Count}"; s_worldSend[k] = null; }
                else { due = w.Due(now); s_worldOutState[k] = $"out {w.Id} going {w.Acked}/{w.Count}"; }
            }
            if (due != null) foreach (var p in due) SendToSlot(k, p, false);
        }
        if (now - s_worldSay < 100) return;
        s_worldSay = now;
        string state;
        lock (s_worldLock) state = WorldStateText(s_worldOutState, s_worldInState);
        if (state == s_worldWritten || state == "\n\n") return;
        var sp = Path.Combine(s_dataDir, "coopnet_world_state.txt");
        try { File.WriteAllText(sp + ".tmp", state); File.Move(sp + ".tmp", sp, true); s_worldWritten = state; }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    static string EvStatus()
    {
        lock (s_evLock)
        {
            long sent = s_evOldSent, resent = s_evOldResent, acked = s_evOldAcked, expired = s_evOldExpired, dup = s_evOldDup,
                skipped = s_evOldSkipped, waiting = 0, on = 0, tooLong = Interlocked.Read(ref s_evTooLong) + s_evOldTooLong;
            for (int i = 1; i <= MaxSlots; i++)
            {
                var l = s_evOut[i];
                if (l != null) { sent += l.Sent; resent += l.Resent; acked += l.Acked; expired += l.Expired; waiting += l.Waiting; }
                var t = s_evTake[i];
                if (t != null) { dup += t.Dup; skipped += t.Skipped; tooLong += t.TooLong; }
                if (EvSlotLive(i) && Caps2(i)) on++;
            }
            return $"evE2On={on}\nevE2Sent={sent}\nevResent={resent}\nevAcked={acked}\nevExpired={expired}\nevWaiting={waiting}\n" +
                   $"evE1Sent={s_evE1}\nevDup={dup}\nevSkipped={skipped}\nevTooLong={tooLong}\n";
        }
    }

    // Enemy snapshots ------------------------------------------------------------------
    // The game that controls the enemies writes coopnet_es_out.txt (first line "seq <n>",
    // then one line per awake enemy) about 10 times a second. Each new seq goes out
    // unreliably as "R8S1" + UTF-8 text: only the newest matters, like player movement.
    // A received snapshot replaces coopnet_es_in.txt.
    static readonly byte[] SnapMagic = { (byte)'R', (byte)'8', (byte)'S', (byte)'1' };
    static string s_snapOutSeq = "";
    static long s_snapSent, s_snapRecv, s_snapPartial, s_snapTooBig;

    static bool IsSnap(byte[] d) =>
        d.Length >= 4 && d[0] == SnapMagic[0] && d[1] == SnapMagic[1] && d[2] == SnapMagic[2] && d[3] == SnapMagic[3];

    // Big fights (2026-12-02): Village's Steam (legacy P2P) sends a packet over 1200 bytes reliably and in order, so
    // a snapshot that big (a fight's many "e" lines) waited for every lost one before it to be sent again: the enemies
    // hitched, about 30 times a minute on the bots' bad link. Now a friend whose plugin says it can put parts together
    // ("R8K1", every 2 s) gets every snapshot as "R8S2" + u32 run + u32 id (little endian) + u8 index + u8 count + up
    // to 1186 bytes of its text, each part a quick packet; a small snapshot is one part. The run is new each time this
    // plugin starts and the ids count from 0 in it, so the friend keeps only the newest (SnapJoin), across restarts
    // too; it drops a snapshot missing a part, and the next one follows 1/12 s later. A friend with an older plugin
    // gets "R8S1" + the text, as before (it would drop the parts); each friend gets the format its own plugin reads.
    internal static readonly byte[] SnapPartMagic = { (byte)'R', (byte)'8', (byte)'S', (byte)'2' };
    internal const int SnapPartHeader = 14;
    internal const int SnapMaxBytes = 6000;                        // CoopNet sends no bigger snapshot
    internal const int SnapPartMaxBytes = Steam.P2PMaxUnreliable;  // nor a bigger part (a quick packet)
    internal const int SnapMaxParts = (SnapMaxBytes + SnapPartMaxBytes - SnapPartHeader - 1) / (SnapPartMaxBytes - SnapPartHeader);
    static readonly uint s_snapRun = BitConverter.ToUInt32(Guid.NewGuid().ToByteArray(), 0);
    static uint s_snapPartId;
    static long s_snapParts, s_snapJoined, s_snapLost;
    static readonly SnapJoin[] s_snapJoin = new SnapJoin[MaxSlots + 1];   // per friend slot, made at its first part
    static readonly byte[] CapsMagic = { (byte)'R', (byte)'8', (byte)'K', (byte)'1' };
    const long CapsKeepMs = 10000;   // no parts to a friend whose "R8K1" (every 2 s) hasn't come for this long
    // When each slot's plugin last said it can put parts together (Environment.TickCount64), and who was in the slot
    // then: a friend who takes the slot over later hasn't said so.
    static readonly long[] s_capsAt = new long[MaxSlots + 1];
    static readonly ulong[] s_capsId = new ulong[MaxSlots + 1];

    internal static bool IsSnapPart(byte[] d) => d.Length >= SnapPartHeader
        && d[0] == SnapPartMagic[0] && d[1] == SnapPartMagic[1] && d[2] == SnapPartMagic[2] && d[3] == SnapPartMagic[3];
    static bool IsCaps(byte[] d) =>
        d.Length >= 4 && d[0] == CapsMagic[0] && d[1] == CapsMagic[1] && d[2] == CapsMagic[2] && d[3] == CapsMagic[3];

    // One snapshot's packets: its parts ("R8S2", one at least) when the friends can put them together, else "R8S1" + its text.
    internal static List<byte[]> SnapPackets(byte[] body, bool parts, uint run, uint id)
    {
        var list = new List<byte[]>();
        if (!parts)
        {
            var pkt = new byte[4 + body.Length];
            Buffer.BlockCopy(SnapMagic, 0, pkt, 0, 4);
            Buffer.BlockCopy(body, 0, pkt, 4, body.Length);
            list.Add(pkt);
            return list;
        }
        const int room = Steam.P2PMaxUnreliable - SnapPartHeader;
        int count = Math.Max(1, (body.Length + room - 1) / room);
        if (count > 255) return list;   // (never: CoopNet sends at most 6000 bytes, 6 parts)
        for (int i = 0; i < count; i++)
        {
            int at = i * room, n = Math.Min(room, body.Length - at);
            var pkt = new byte[SnapPartHeader + n];
            Buffer.BlockCopy(SnapPartMagic, 0, pkt, 0, 4);
            pkt[4] = (byte)run; pkt[5] = (byte)(run >> 8); pkt[6] = (byte)(run >> 16); pkt[7] = (byte)(run >> 24);
            pkt[8] = (byte)id; pkt[9] = (byte)(id >> 8); pkt[10] = (byte)(id >> 16); pkt[11] = (byte)(id >> 24);
            pkt[12] = (byte)i; pkt[13] = (byte)count;
            Buffer.BlockCopy(body, at, pkt, SnapPartHeader, n);
            list.Add(pkt);
        }
        return list;
    }

    // A friend slot we send snapshots to: a udp link has slot 1 (and peerPorts'); over Steam, every slot with a friend in it.
    static bool SnapSlot(bool steam, ulong[] slots, int slot) => steam ? slots[slot] != 0 : slot == 1 || s_udpPeer[slot] != null;
    // Parts to a friend while its plugin keeps saying it can put them together; the snapshot whole to the others (an
    // older plugin drops parts). Per friend (review 2026-12-02): one who never says it, an older plugin or a friend
    // from an earlier game who isn't here, mustn't turn parts off for the rest.
    internal static bool PartsTo(bool steam, ulong[] slots, long[] heardAt, int slot, long now) =>
        SnapSlot(steam, slots, slot) && heardAt[slot] != 0 && now - heardAt[slot] <= CapsKeepMs;
    // For each friend slot: send it parts?
    static bool[] SnapPartsTo()
    {
        var heard = new long[MaxSlots + 1];
        lock (s_lock) for (int i = 1; i <= MaxSlots; i++) heard[i] = s_capsId[i] == s_slot[i] ? s_capsAt[i] : 0;
        var to = new bool[MaxSlots + 1];
        long now = Environment.TickCount64;
        for (int i = 1; i <= MaxSlots; i++) to[i] = PartsTo(IsSteam, s_slot, heard, i, now);
        return to;
    }
    // "R8K1" to every friend (every 2 s from the IO loop): send me parts; and "R8K2": send me events in quick packets.
    static void SendCaps()
    {
        if (IsSteam) { if (Steam.HasPeers) { Steam.Send(CapsMagic); Steam.Send(Caps2Magic); } }
        else { SendUdpAll(CapsMagic); SendUdpAll(Caps2Magic); }
    }

    // Forget what a friend slot received (its friend changed or left). With s_lock held.
    static void ForgetSlot(int i)
    {
        s_rx[i].Clear(); s_rxDirty[i] = true; s_snapLast[i] = null;
        s_snapJoin[i] = null; s_capsAt[i] = 0;
        lock (s_evLock) { RetireOut(i); RetireTake(i); s_caps2Peer[i] = 0; s_caps2At[i] = 0; }
        lock (s_worldLock) { s_worldSend[i] = null; if (i == 1) s_worldTake = null; }
    }

    static void PumpSnapshotOut(string path)
    {
        if (!Touched(path, s_wEs)) return;   // v0.52: not written since the last look
        string text;
        try
        {
            using var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            using var sr = new StreamReader(fs);
            text = sr.ReadToEnd();
        }
        catch (FileNotFoundException) { return; }
        catch (IOException) { s_wEs.Retry = true; return; }
        catch (UnauthorizedAccessException) { s_wEs.Retry = true; return; }
        if (!SendSnapshotText(text)) s_wEs.Retry = true;
    }

    // One snapshot's text out (from coopnet_tx.txt since v0.65). False when it was cut off (read again).
    static bool SendSnapshotText(string text)
    {
        // Lua's fs.write ends lines with "\r\n" on Windows, so the "\nend\n" check below never
        // matched: from v0.39 to v0.46 every snapshot was counted as cut off and none went out,
        // and each game ran its own enemies (found by the bot test, 2026-11-10; v0.47).
        text = text.Replace("\r\n", "\n");
        var nl = text.IndexOf('\n');
        if (nl <= 0 || !text.StartsWith("seq ")) return true;
        // Whole snapshots only (v0.39): Lua ends each with an "end" line. One read halfway
        // through a write would send a cut-off list (an enemy missing, a number cut short).
        if (!text.EndsWith("\nend\n")) { s_snapPartial++; return false; }
        var seq = text.Substring(0, nl);
        if (seq == s_snapOutSeq) return true;
        s_snapOutSeq = seq;
        var body = Encoding.UTF8.GetBytes(text);
        // Up to 6000 bytes (v0.39; was 1100, about 11 enemies: a bigger snapshot was dropped
        // whole, every time, so a room of Molded stopped following). In quick parts to friends
        // that can put them together (2026-12-02, SnapPackets): over 1200 bytes Village's Steam
        // sends a packet reliably, and in a big fight one loss stalled every snapshot after it.
        if (body.Length > SnapMaxBytes) { s_snapTooBig++; return true; }
        var to = SnapPartsTo();
        List<byte[]> parts = null, whole = null;
        bool sent = false;
        for (int i = 1; i <= MaxSlots; i++)
        {
            if (!SnapSlot(IsSteam, s_slot, i)) continue;
            var pkts = to[i] ? parts ??= SnapPackets(body, true, s_snapRun, s_snapPartId++) : whole ??= SnapPackets(body, false, 0, 0);
            foreach (var pkt in pkts)
            {
                if (IsSteam) Steam.SendTo(s_slot[i], pkt);
                else if (s_sock != null) SendUdp(i, pkt);
                else continue;
                sent = true;
            }
        }
        if (sent) { s_snapSent++; if (parts != null) s_snapParts += parts.Count; }
        return true;
    }

    static void WriteSnapshotInIfNew(string path, int slot)
    {
        string text;
        lock (s_lock) { text = s_snapInS[slot]; s_snapInS[slot] = null; }
        if (text == null) return;
        File.WriteAllText(path + ".tmp", text);
        File.Move(path + ".tmp", path, true);
    }

    // v0.65: everything received for Lua in one file, coopnet_rx.txt: for each friend slot "@S<k>" then its newest
    // samples (one per line, as coopnet_in.txt had them) and "@E<k>" then its newest enemy snapshot (as
    // coopnet_es_in.txt had it). Lua reads this one file per tick instead of up to six. Written when anything changed.
    static readonly string[] s_snapLast = new string[MaxSlots + 1];
    // v0.66: and "@V" then the received events Lua hasn't handled yet ("<n>\t<arrival>\t<text>", as coopnet_ev_in.txt
    // had them): those after the newest it reported handling ("A <n>" in coopnet_tx.txt). A report higher than any
    // event here is from before this plugin started (it counts from 1 again): then all of them, and Lua starts over.
    // 2026-12-05: first of all "@R <run>", this start's stamp: a new one tells Lua its CoopNet started over, so its ack
    // starts again from 0. Lua used to guess that from coopnet_status.txt's evRecv, written once a second: a burst of
    // events (a join's catch-up) right after a link started made it guess wrong, and handle every event here again.
    static readonly int s_rxRun = 1 + (int)(BitConverter.ToUInt32(Guid.NewGuid().ToByteArray(), 4) % 2000000000u);
    static long s_evAck;
    static long s_rxBusy;
    internal static long RxBusy => System.Threading.Interlocked.Read(ref s_rxBusy);
    // A file for Lua, written whole. false: Lua (or an antivirus) has it open just then - replacing it is refused, Access
    // denied or a sharing violation. That's no error (playtest 2026-12-19: ~28000 of them in the owner's game, each one
    // ending the quick loop's pass): the caller writes it again at its next turn. Anything else throws.
    internal static bool TryWriteFile(string path, string text)
    {
        try
        {
            File.WriteAllText(path + ".tmp", text);
            File.Move(path + ".tmp", path, true);
            return true;
        }
        catch (Exception e) when (e is UnauthorizedAccessException
            || (e is IOException && !(e is DirectoryNotFoundException) && !(e is FileNotFoundException))) { return false; }
    }
    // 2026-12-22 (parties of up to 4): then who is in which slot: "@P 0 <our own id>" ("-": not known) always, "@P <k> <id>" for each
    // friend we link to.
    // Another id in a slot, or none: Lua lets go of the one before (their body, clock and samples).
    // Steam: friends 2 and 3 only in a session (party): old extraPeers of the config, online or not, would turn a pair's game into
    // a party's on one side alone (review 2026-12-22).
    internal static string PartyLines(bool steam, ulong[] slots, IPEndPoint[] udp, string self = null, bool party = true)
    {
        var sb = new StringBuilder("@P 0 ").Append(string.IsNullOrEmpty(self) ? "-" : self).Append('\n');
        for (int k = 1; k <= MaxSlots; k++)
        {
            string id = steam ? (slots[k] != 0 && (k == 1 || party) ? slots[k].ToString(Inv) : null) : udp[k]?.ToString();
            if (id != null) sb.Append("@P ").Append(k.ToString(Inv)).Append(' ').Append(id).Append('\n');
        }
        return sb.ToString();
    }
    // (as the others name us: our Steam id; over the test link our address there, all of them on this computer)
    static string SelfText() => IsSteam ? (Steam.SelfId == 0 ? null : Steam.SelfId.ToString(Inv))
        : s_peer != null && s_cfg != null && s_cfg.mode == "udp" ? new IPEndPoint(s_peer.Address, s_cfg.localPort).ToString() : null;
    static string s_partyLast;

    // 2026-12-22: opening a file costs the game about 0.6 ms, and Lua did it 60 times a second (coopnet_tx.txt written,
    // coopnet_rx.txt read). coopnet_tx.dat and coopnet_rx.dat hold the same texts, but both sides keep them open and write in
    // place, which costs next to nothing: "L <n> <bytes>\n", the text, "\nE <n>\n" (what a longer one left behind it stays).
    // A new n is a new text; one whose end doesn't carry its n was caught halfway: read again. Neither side can delete or
    // replace them while the other has them open, so each start of ours empties them.
    internal sealed class LinkFile : IDisposable
    {
        const int MaxText = 4 << 20;
        readonly FileStream _f;
        byte[] _buf = new byte[16384];
        long _n, _seen = -1, _size;
        public long Torn;
        // first: where the count starts (another number each start, so that Lua never takes a new text for one it had)
        public LinkFile(string path, long first = 0)
        {
            _n = first;
            _f = new FileStream(path, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.ReadWrite | FileShare.Delete, 1);
            _f.SetLength(0);
        }
        public void Write(string text)
        {
            var body = Encoding.UTF8.GetByteCount(text);
            var all = Encoding.UTF8.GetBytes("L " + (++_n).ToString(Inv) + " " + body.ToString(Inv) + "\n" + text + "\nE " + _n.ToString(Inv) + "\n");
            RandomAccess.Write(_f.SafeFileHandle, all, 0);
            if (_size > 65536 && all.Length < _size / 2) { _f.SetLength(all.Length); _size = 0; }    // (a burst's length isn't kept)
            _size = Math.Max(_size, all.Length);
        }
        // the other side's newest text, once; null: nothing new, or not whole yet
        public string Take()
        {
            int got = RandomAccess.Read(_f.SafeFileHandle, _buf.AsSpan(0, 64), 0);
            int nl = _buf.AsSpan(0, got).IndexOf((byte)'\n');
            if (nl < 5 || _buf[0] != (byte)'L' || _buf[1] != (byte)' ') return null;
            var head = Encoding.ASCII.GetString(_buf, 2, nl - 2);
            int sp = head.IndexOf(' ');
            if (sp < 1 || !long.TryParse(head.AsSpan(0, sp), NumberStyles.None, Inv, out var n)
                || !int.TryParse(head.AsSpan(sp + 1), NumberStyles.None, Inv, out var len) || len > MaxText) return null;
            if (n == _seen) return null;
            var end = "\nE " + n.ToString(Inv) + "\n";
            int total = nl + 1 + len + end.Length;
            if (_buf.Length < total) _buf = new byte[total * 2];
            // the end mark first: it is there = that write is done (a write still going on as we read would else give its front,
            // the text before it in the middle, and its end just in time: cstest link_file_written_while_read)
            Span<byte> again = stackalloc byte[64];
            if (RandomAccess.Read(_f.SafeFileHandle, again[..end.Length], nl + 1 + len) < end.Length || Encoding.ASCII.GetString(again[..end.Length]) != end) { Torn++; return null; }
            got = 0;
            while (got < total)
            {
                int r = RandomAccess.Read(_f.SafeFileHandle, _buf.AsSpan(got, total - got), got);
                if (r <= 0) break;
                got += r;
            }
            if (got < total || !_buf.AsSpan(0, nl).SequenceEqual(Encoding.ASCII.GetBytes("L " + head))
                || Encoding.ASCII.GetString(_buf, nl + 1 + len, end.Length) != end) { Torn++; return null; }
            // (still this text: one written over it while we read leaves its old end standing)
            if (RandomAccess.Read(_f.SafeFileHandle, again, 0) < nl || !again[..nl].SequenceEqual(_buf.AsSpan(0, nl))) { Torn++; return null; }
            _seen = n;
            return Encoding.UTF8.GetString(_buf, nl + 1, len);
        }
        public void Dispose() => _f.Dispose();
    }
    static LinkFile s_txLink, s_rxLink;
    static bool s_luaLink;                                   // Lua writes the kept-open file (and so reads ours): no coopnet_rx.txt then
    static readonly Stopwatch s_oldTxLook = Stopwatch.StartNew();
    static void OpenLink()
    {
        s_luaLink = false;
        try { s_txLink = new LinkFile(Path.Combine(s_dataDir, "coopnet_tx.dat")); s_rxLink = new LinkFile(Path.Combine(s_dataDir, "coopnet_rx.dat"), s_rxRun); lock (s_lock) s_evInDirty = true; }
        catch (Exception e) { CloseLink(); API.LogWarning("[CoopNet] the link's files can't be kept open, the older way is used: " + e.Message); }
    }
    internal static void CloseLink()
    {
        if (s_evMarkPath != null) EvMark(s_evMarkPath, s_evOutLast);
        s_txLink?.Dispose(); s_rxLink?.Dispose(); s_evLink?.Dispose();
        s_txLink = s_rxLink = s_evLink = null; s_luaLink = false; s_evMarkPath = null;
    }

    internal static void WriteRxIfDirty(string path, LinkFile link = null, bool files = true)
    {
        string text;
        lock (s_lock)
        {
            bool dirty = s_evInDirty;
            s_evInDirty = false;
            for (int k = 1; k <= MaxSlots; k++)
            {
                if (s_snapInS[k] != null) { s_snapLast[k] = s_snapInS[k]; s_snapInS[k] = null; dirty = true; }
                if (s_rxDirty[k]) { s_rxDirty[k] = false; dirty = true; }
            }
            var party = IsLocal ? LocalPartyLines(LocalPlayer, Steam.SelfId) : PartyLines(IsSteam, s_slot, s_udpPeer, SelfText(), s_sessionLinked);
            if (!dirty && party == s_partyLast) return;
            s_partyLast = party;
            var sb = new StringBuilder();
            sb.Append("@R ").Append(s_rxRun.ToString(Inv)).Append('\n').Append(party);
            if (s_evLink != null) sb.Append("@O 1\n");                    // (we read Lua's events in the kept-open file)
            for (int k = 1; k <= MaxSlots; k++)
            {
                if (s_rx[k].Count == 0 && s_snapLast[k] == null) continue;
                sb.Append("@S").Append(k.ToString(Inv)).Append('\n');
                foreach (var s in s_rx[k]) sb.Append(FormatLine(s)).Append('\n');
                if (s_snapLast[k] != null) sb.Append("@E").Append(k.ToString(Inv)).Append('\n').Append(s_snapLast[k].Replace("\r\n", "\n"));
            }
            long ack = s_evAck > s_evInCount ? 0 : s_evAck;
            bool header = false;
            foreach (var (n, t, e) in s_evIn)
            {
                if (n <= ack) continue;
                if (!header) { sb.Append("@V\n"); header = true; }
                sb.Append(n.ToString(Inv)).Append('\t').Append(t.ToString(Inv)).Append('\t').Append(e).Append('\n');
            }
            text = sb.ToString();
        }
        try
        {
            link?.Write(text);
            if ((files || link == null) && !TryWriteFile(path, text))       // (Lua reads it 30 times a second) what was new waits for the next quick step
            {
                lock (s_lock) s_evInDirty = true;
                System.Threading.Interlocked.Increment(ref s_rxBusy);
            }
        }
        catch (Exception) { lock (s_lock) s_evInDirty = true; throw; }   // (what was new is still to write: the next pass)
    }

    // Save backups ------------------------------------------------------------------
    // Copies the game's Steam save folder (userdata\<id>\418370\remote) into
    // reframework/data/save_backups/<stamp>_<reason>/, keeping the newest N. Runs at
    // every plugin start and on the "backup" command (sent when saving is allowed).
    static string s_lastBackup = "-";
    static int s_backupCount;

    static readonly object s_backupLock = new object();

    // On a thread of its own (it stood on the network thread: nothing went to the friend while the saves were copied).
    static void BackupSaves(string reason)
    {
        s_lastBackup = "copying";
        var t = new Thread(() => { lock (s_backupLock) BackupSavesNow(reason); }) { IsBackground = true, Name = "CoopNet save backup" };
        t.Start();
    }
    static void BackupSavesNow(string reason)
    {
        try
        {
            var local = Steam.UserDataFolder();
            if (string.IsNullOrEmpty(local)) { s_lastBackup = "no Steam user folder"; return; }
            var remote = Path.Combine(Path.GetDirectoryName(local.TrimEnd('\\', '/')), "remote");
            if (IsCopy) remote = Path.Combine(remote, SaveDirFor(s_cfg.mode, s_cfg.localPlayer));      // (split screen: its own only)
            if (!Directory.Exists(remote)) { s_lastBackup = "no save folder yet"; return; }
            var root = Path.Combine(s_dataDir, "save_backups");
            var name = $"{DateTime.Now:yyyyMMdd_HHmmss}_{reason}";
            int keep = Math.Max(1, s_cfg.saveBackupsKeep);
            int files = CopySaves(remote, root, name, keep);
            s_backupCount = Math.Min(Directory.GetDirectories(root).Length, keep);
            s_lastBackup = $"{DateTime.Now:HH:mm:ss} {reason} ({files} files)";
            API.LogInfo("[CoopNet] save backup: " + Path.Combine(root, name) + " (" + files + " files)");
        }
        catch (Exception e) { s_lastBackup = "FAILED: " + e.Message; API.LogWarning("[CoopNet] save backup failed: " + e); }
    }
    // Everything in "from" copied to root/name, then the oldest removed down to "keep". Whole or not at all: copied beside
    // the backups and moved in when complete (a copy that failed halfway stayed, and pushed a whole one out).
    internal static int CopySaves(string from, string root, string name, int keep)
    {
        var part = root + ".part";
        if (Directory.Exists(part)) Directory.Delete(part, true);
        int files = 0;
        try
        {
            Directory.CreateDirectory(part);
            foreach (var src in Directory.GetFiles(from, "*", SearchOption.AllDirectories))
            {
                var to = Path.Combine(part, Path.GetRelativePath(from, src));
                Directory.CreateDirectory(Path.GetDirectoryName(to));
                File.Copy(src, to, true);
                files++;
            }
            Directory.CreateDirectory(root);
            var dest = Path.Combine(root, name);
            if (Directory.Exists(dest)) dest += "_2";         // (two in one second)
            Directory.Move(part, dest);
        }
        catch (Exception) { try { Directory.Delete(part, true); } catch (Exception) { } throw; }
        var all = Directory.GetDirectories(root);
        Array.Sort(all, StringComparer.Ordinal);
        for (int i = 0; i < all.Length - keep; i++) Directory.Delete(all[i], true);
        return files;
    }

    // Bug report: the co-op logs and settings plus REFramework's log, copied to a folder on
    // the desktop and zipped there. SteamIDs, Steam names (ours and the friend list's) and
    // the Windows user name are blanked out, so the zip can be posted as it is.
    static string MakeReport()
    {
        try
        {
            var stamp = DateTime.Now.ToString("yyyyMMdd-HHmmss", Inv);
            var desk = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
            var dir = Path.Combine(desk, "molded-together-report-" + stamp);
            Directory.CreateDirectory(dir);
            var names = new List<string>();
            var status = Path.Combine(s_dataDir, "coopnet_status.txt");
            foreach (var line in ReadShared(status).Split('\n'))
                if (line.StartsWith("steamName=")) names.Add(line.Substring(10).Trim());
            foreach (var line in ReadShared(Path.Combine(s_dataDir, "coopnet_friends.txt")).Split('\n'))
            {
                var cols = line.Split('\t');
                if (cols.Length >= 4 && cols[3].Trim().Length > 0) names.Add(cols[3].Trim());
            }
            var user = Environment.UserName;
            int n = 0;
            var files = new List<string>();
            // v0.24: also the catch-up list and the last events each way, so a story or world
            // mismatch (like Share story on for one player only) shows straight away.
            foreach (var pat in new[] { "coop_*_log.txt", "coop_dummy_log_prev.txt", "coop_settings.json",
                         "coop_story_played.json", "coopnet_status.txt", "coopnet_config.json",
                         "coop_catchup.txt", "coopnet_ev_in.txt", "coopnet_ev_out.txt" })
                files.AddRange(Directory.GetFiles(s_dataDir, pat));
            var fwLog = Path.GetFullPath(Path.Combine(s_dataDir, "..", "..", "re2_framework_log.txt"));
            if (File.Exists(fwLog)) files.Add(fwLog);
            foreach (var f in files)
            {
                var text = Scrub(ReadShared(f), names, user);
                File.WriteAllText(Path.Combine(dir, Path.GetFileName(f)), text);
                n++;
            }
            // v0.35: zipped here (no PowerShell: starting it showed Windows' busy pointer over the
            // game). Found by reflection so the plugin builds even where that library is missing;
            // PowerShell stays as the fallback.
            bool zipped = false;
            try
            {
                var zt = Type.GetType("System.IO.Compression.ZipFile, System.IO.Compression.ZipFile")
                      ?? Type.GetType("System.IO.Compression.ZipFile, System.IO.Compression");
                var mi = zt?.GetMethod("CreateFromDirectory", new[] { typeof(string), typeof(string) });
                if (mi != null)
                {
                    if (File.Exists(dir + ".zip")) File.Delete(dir + ".zip");
                    mi.Invoke(null, new object[] { dir, dir + ".zip" });
                    Directory.Delete(dir, true);
                    zipped = true;
                }
            }
            catch (Exception ze) { API.LogWarning("[CoopNet] bug report zip: " + ze.Message + " (using PowerShell)"); }
            if (!zipped)
            {
                string q(string x) => x.Replace("'", "''");
                var psi = new ProcessStartInfo("powershell",
                    $"-NoProfile -WindowStyle Hidden -Command \"Compress-Archive -Path '{q(dir)}\\*' -DestinationPath '{q(dir)}.zip' -Force; if ($?) {{ Remove-Item -Recurse -Force '{q(dir)}' }}\"")
                    { CreateNoWindow = true, UseShellExecute = false };
                Process.Start(psi);
            }
            API.LogInfo("[CoopNet] bug report: " + dir + ".zip (" + n + " files)");
            return "bug report on your desktop: molded-together-report-" + stamp + ".zip (" + n + " files)";
        }
        catch (Exception e) { API.LogWarning("[CoopNet] bug report failed: " + e); return "bug report FAILED: " + e.Message; }
    }

    static string ReadShared(string path)
    {
        try
        {
            using var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            using var sr = new StreamReader(fs);
            return sr.ReadToEnd();
        }
        catch (Exception) { return ""; }
    }

    internal static string Scrub(string text, List<string> names, string user)
    {
        var sb = new StringBuilder(text.Length);
        for (int i = 0; i < text.Length; i++)
        {
            // SteamID64s: 7656119 followed by 10 more digits; 7656120: the newest accounts', and a split-screen player 2's (LocalId)
            if (i + 17 <= text.Length && (string.CompareOrdinal(text, i, "7656119", 0, 7) == 0 || string.CompareOrdinal(text, i, "7656120", 0, 7) == 0))
            {
                int j = i + 7;
                while (j < i + 17 && char.IsDigit(text[j])) j++;
                if (j == i + 17 && (j == text.Length || !char.IsDigit(text[j]))) { sb.Append("<steamid>"); i = j - 1; continue; }
            }
            sb.Append(text[i]);
        }
        var outText = sb.ToString();
        foreach (var nm in names) if (nm.Length >= 2) outText = outText.Replace(nm, "<name>");
        if (!string.IsNullOrEmpty(user) && user.Length >= 2) outText = outText.Replace(user, "<user>");
        return outText;
    }

    static void SaveConfig()
    {
        var path = Path.Combine(s_dataDir, "coopnet_config.json");
        // (whole or not at all: a crash halfway through writing in place left a file that stopped co-op for good)
        WriteWhole(path, JsonSerializer.Serialize(s_cfg, new JsonSerializerOptions { WriteIndented = true }));
    }
    static bool IsSteam => s_cfg != null && s_cfg.mode == "steam" && !IsLocal;
    static string PeerText => IsSteam ? $"steam:{s_peerSteam}" : (s_udpPeer[1] ?? s_peer)?.ToString() ?? "-";
    static string SlotFile(string baseName, int slot) => slot <= 1 ? baseName + ".txt" : baseName + "_" + slot.ToString(Inv) + ".txt";

    internal static void OnPacket(byte[] data, string from, int slot)
    {
        if (slot < 1 || slot > MaxSlots) return;
        if (LocalLobby.IsPacket(data)) { s_localLobby?.On(data); return; }
        if (data.Length >= 4 && data[0] == PartyMagic[0] && data[1] == PartyMagic[1] && data[2] == PartyMagic[2] && data[3] == PartyMagic[3])
        {
            OnParty(Encoding.UTF8.GetString(data, 4, data.Length - 4));
            return;
        }
        if (IsEvent(data))
        {
            if (data.Length - 4 > MaxEventBytes) { Interlocked.Increment(ref s_evTooLong); return; }
            OnEvent(Encoding.UTF8.GetString(data, 4, data.Length - 4), slot);
            return;
        }
        if (IsSnap(data))
        {
            if (data.Length - 4 > MaxEventBytes) { Interlocked.Increment(ref s_snapTooBig); return; }
            lock (s_lock) { s_snapInS[slot] = Encoding.UTF8.GetString(data, 4, data.Length - 4); s_snapRecv++; }
            return;
        }
        if (IsSnapPart(data))   // a snapshot's part (2026-12-02); whole when its last part comes in
        {
            lock (s_lock)
            {
                var join = s_snapJoin[slot] ??= new SnapJoin();
                long lost = join.Lost;
                var text = join.Add(data);
                s_snapLost += join.Lost - lost;
                if (text != null) { s_snapInS[slot] = text; s_snapRecv++; s_snapJoined++; }
            }
            return;
        }
        if (IsEv2(data)) { OnEv2(data, slot); return; }                    // (playtest 2026-12-05, see OnEv2)
        if (HasMagic(data, EvAckMagic)) { OnEvAck(data, slot); return; }
        if (HasMagic(data, Caps2Magic)) { OnCaps2(slot); return; }
        if (HasMagic(data, WorldLane.Magic)) { OnWorldPart(data, slot); return; }          // (2026-12-15, see WorldLane)
        if (HasMagic(data, WorldLane.AckMagic)) { OnWorldAck(data, slot); return; }
        if (IsCaps(data))   // the friend's plugin can put snapshot parts together: send it parts (SnapPartsTo)
        {
            lock (s_lock) { s_capsAt[slot] = Environment.TickCount64; s_capsId[slot] = s_slot[slot]; }
            return;
        }
        if (!TryDecode(data, out var s)) { Interlocked.Increment(ref s_bad); return; }
        lock (s_lock)
        {
            s_rx[slot].AddLast(s);
            while (s_rx[slot].Count > KeepSamples) s_rx[slot].RemoveFirst();
            s_rxDirty[slot] = true;
            s_recv++;
            s_lastFrom = from;
        }
    }

    // Extra bots (v0.29, bot mode with botCount 2-3): copies of the bot's packets, offset to its
    // left and right and with their own sequence, delivered as friends 2 and 3.
    static void DeliverBot(byte[] pkt)
    {
        OnPacket(pkt, "bot", 1);
        int n = Math.Max(1, Math.Min(MaxSlots, s_cfg.botCount));
        for (int k = 2; k <= n; k++)
        {
            if (IsEvent(pkt)) { OnPacket(pkt, "bot" + k, k); continue; }
            if (IsSnap(pkt) || !TryDecode(pkt, out var s)) continue;
            double side = k == 2 ? 1.6 : -1.6;
            // The bot's right: rotate (1,0,0) by its quaternion, flattened.
            double qx = s.Qx, qy = s.Qy, qz = s.Qz, qw = s.Qw;
            double rx = 1 - 2 * (qy * qy + qz * qz), rz = 2 * (qx * qz - qw * qy);
            double len = Math.Sqrt(rx * rx + rz * rz);
            if (len > 1e-3) { rx /= len; rz /= len; } else { rx = 1; rz = 0; }
            s.Px += (float)(rx * side);
            s.Pz += (float)(rz * side);
            OnPacket(Encode(s), "bot" + k, k);
        }
    }

    static Config LoadConfig()
    {
        var path = Path.Combine(s_dataDir, "coopnet_config.json");
        if (!File.Exists(path))
        {
            var def = new Config();
            File.WriteAllText(path, JsonSerializer.Serialize(def, new JsonSerializerOptions { WriteIndented = true }));
            return def;
        }
        return JsonSerializer.Deserialize<Config>(LoadConfigText(path)) ?? new Config();
    }

    // Receive thread ----------------------------------------------------------

    // (dev) the slot of the udp friend a packet came from: with one friend everything is theirs, with more by its port
    internal static int UdpSlotOf(IPEndPoint[] peers, IPEndPoint from)
    {
        int n = 0;
        for (int i = 1; i < peers.Length; i++)
        {
            if (peers[i] == null) continue;
            n++;
            if (peers[i].Port == from.Port) return i;
        }
        return n == 1 && peers[1] != null ? 1 : 0;
    }
    static void SendUdp(int slot, byte[] pkt)
    {
        var sock = s_sock;
        var to = sock != null && slot >= 1 && slot <= MaxSlots ? s_udpPeer[slot] : null;
        if (to != null) sock.Send(pkt, pkt.Length, to);
    }
    static void SendUdpAll(byte[] pkt) { for (int i = 1; i <= MaxSlots; i++) SendUdp(i, pkt); }

    static void RecvLoop(UdpClient sock)
    {
        var from = new IPEndPoint(IPAddress.Any, 0);
        while (s_running)
        {
            byte[] data;
            try { data = sock.Receive(ref from); }
            catch (SocketException) { if (!s_running || sock != s_sock) return; continue; }
            catch (ObjectDisposedException) { return; }

            int slot = UdpSlotOf(s_udpPeer, from);
            if (slot == 0 || sock != s_sock) continue;
            if (s_cfg.udpSim) SimEnqueue(data, from.ToString(), slot);
            else OnPacket(data, from.ToString(), slot);
        }
    }

    // village-coop (dev, 2026-11-28): a bad connection on the "udp" test link (config udpSim, with simLatencyMs,
    // simJitterMs, simLossPct). Like Steam: events and party lines (Steam's reliable channel in real play) are
    // never lost, arrive in order, and each simulated loss costs them a resend delay; samples and snapshots
    // (unreliable) are dropped at simLossPct and arrive after latency +/- jitter, possibly out of order.
    // (2026-12-02) Any packet over 1200 bytes is reliable too, as Village's Steam sends it (legacy P2P, SendLegacy):
    // before, a big fight's snapshots went through this link as quick packets, so the hitch they caused over Steam
    // (one lost packet held back every snapshot after it) never showed on the bots.
    static readonly object s_simLock = new object();
    static readonly List<(double at, byte[] data, string from, int slot)> s_simQ = new List<(double, byte[], string, int)>();
    static readonly Random s_simRng = new Random();
    static readonly Stopwatch s_simClock = Stopwatch.StartNew();
    static double s_simLastReliable;
    static long s_simKilled;
    static Thread s_simThread;
    internal static bool SimReliable(byte[] data) =>
        IsEvent(data) || data.Length > Steam.P2PMaxUnreliable || (data.Length >= 4 && data[0] == PartyMagic[0]
            && data[1] == PartyMagic[1] && data[2] == PartyMagic[2] && data[3] == PartyMagic[3]);
    static void SimEnqueue(byte[] data, string from, int slot)
    {
        double now = s_simClock.Elapsed.TotalSeconds;
        double lat = s_cfg.simLatencyMs / 1000.0, jit = s_cfg.simJitterMs / 1000.0;
        bool reliable = SimReliable(data);
        lock (s_simLock)
        {
            double at;
            if (reliable && s_cfg.simKillReliable) { s_simKilled++; return; }
            if (reliable)
            {
                at = now + lat;
                for (int k = 0; k < 5 && s_simRng.NextDouble() * 100 < s_cfg.simLossPct; k++) at += Math.Max(0.2, 2 * lat);
                at = Math.Max(at, s_simLastReliable + 1e-6);      // in order
                s_simLastReliable = at;
            }
            else
            {
                if (s_simRng.NextDouble() * 100 < s_cfg.simLossPct) return;
                at = now + Math.Max(0, lat + (s_simRng.NextDouble() * 2 - 1) * jit);
            }
            s_simQ.Add((at, data, from, slot));
            if (s_simThread == null)
            {
                s_simThread = new Thread(SimLoop) { IsBackground = true, Name = "CoopNet.Sim" };
                s_simThread.Start();
                API.LogInfo($"[CoopNet] udp link simulation on: {s_cfg.simLatencyMs} ms +/- {s_cfg.simJitterMs} ms, {s_cfg.simLossPct} percent loss");
            }
        }
    }
    static void SimLoop()
    {
        var due = new List<(double at, byte[] data, string from, int slot)>();
        while (s_running)
        {
            double now = s_simClock.Elapsed.TotalSeconds;
            lock (s_simLock)
            {
                for (int i = s_simQ.Count - 1; i >= 0; i--)
                    if (s_simQ[i].at <= now) { due.Add(s_simQ[i]); s_simQ.RemoveAt(i); }
            }
            if (due.Count > 0)
            {
                due.Sort((a, b) => a.at.CompareTo(b.at));
                foreach (var d in due)
                {
                    try { OnPacket(d.data, d.from, d.slot); } catch (Exception e) { API.LogWarning("[CoopNet] sim delivery: " + e.Message); }
                }
                due.Clear();
            }
            Thread.Sleep(1);
        }
    }

    // IO thread: Lua out-file -> socket, received samples -> Lua in-file ---------

    // v0.52 (ping): the IO loop used to look at everything once per 1/sendHz (33 ms): our sample sat in
    // coopnet_out.txt, and the friend's packet in Steam's queue, until the next look, and the file for Lua
    // was written after that. That is up to 66 ms of waiting on every trip that has nothing to do with the
    // network. Now a short pass every FastStepMs does only what must not wait (our sample out, the socket
    // in, the files for Lua, events), and a file is opened only when it was written to since the last
    // look (a stat is far cheaper than an open + read, and this runs 500 times a second). The full pass
    // (bot, status, party, friends) still runs at sendHz.
    const int FastStepMs = 2;
    [DllImport("winmm.dll")] static extern uint timeBeginPeriod(uint ms);
    [DllImport("winmm.dll")] static extern uint timeEndPeriod(uint ms);
    static bool s_timerRaised;   // Windows sleeps in 15 ms steps unless a process asks for 1 ms ones

    sealed class Watch
    {
        public long Ticks = -1, Len = -1;
        public bool Retry;        // the last read caught the file half-written: look again at once
        public readonly Stopwatch Since = Stopwatch.StartNew();
    }
    static readonly Watch s_wOut = new Watch(), s_wEv = new Watch(), s_wEs = new Watch();

    // True when the file changed since the last true (or on its first look, or every 250 ms as a safety
    // net against a write that left the same time stamp and size).
    static bool Touched(string path, Watch w)
    {
        try
        {
            var fi = new FileInfo(path);
            bool there = fi.Exists;
            long t = there ? fi.LastWriteTimeUtc.Ticks : 0, n = there ? fi.Length : 0;
            if (w.Retry && there) { w.Retry = false; w.Ticks = t; w.Len = n; w.Since.Restart(); return true; }
            if (t != w.Ticks || n != w.Len || w.Since.ElapsedMilliseconds >= 250)
            {
                w.Ticks = t; w.Len = n; w.Since.Restart();
                return true;
            }
            return false;
        }
        catch (Exception) { return true; }
    }

    // v0.65: one file from Lua per tick, coopnet_tx.txt: "S <our sample>" (optional), then the newest enemy snapshot
    // (optional, "seq <n>" ... "end"). It replaces coopnet_out.txt and coopnet_es_out.txt: every file the game opens
    // costs it 1-2 ms of a frame on Windows (measured from Lua, 2026-11-25), so two files a tick were twice that.
    static readonly Watch s_wTx = new Watch();
    static void PumpTx(string path)
    {
        var inPlace = s_txLink?.Take();
        if (inPlace != null)
        {
            if (!s_luaLink) { s_luaLink = true; try { File.Delete(path); File.Delete(Path.Combine(s_dataDir, "coopnet_rx.txt")); } catch (Exception) { } }
            HandleTx(inPlace);
            return;
        }
        if (s_luaLink)                                       // (Lua back to the older file: so are we)
        {
            if (s_oldTxLook.ElapsedMilliseconds < 250) return;
            s_oldTxLook.Restart();
            if (!File.Exists(path)) return;
            s_luaLink = false;
            lock (s_lock) s_evInDirty = true;
        }
        if (!Touched(path, s_wTx)) return;
        string text;
        try
        {
            using var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            using var sr = new StreamReader(fs);
            text = sr.ReadToEnd();
        }
        catch (FileNotFoundException) { return; }
        catch (IOException) { s_wTx.Retry = true; return; }
        catch (UnauthorizedAccessException) { s_wTx.Retry = true; return; }
        HandleTx(text);
    }
    static void HandleTx(string text)
    {
        text = text.Replace("\r\n", "\n");
        var rest = text;
        if (text.StartsWith("S "))
        {
            var nl = text.IndexOf('\n');
            if (nl < 0) { s_wTx.Retry = true; return; }   // caught halfway through Lua's write
            if (TryParseLine(text.Substring(2, nl - 2), out var s)) SendSample(s);
            rest = text.Substring(nl + 1);
        }
        // v0.66: "A <n>": the newest received event Lua has handled (see WriteRxIfDirty's "@V").
        if (rest.StartsWith("A "))
        {
            var nl = rest.IndexOf('\n');
            if (nl < 0) { s_wTx.Retry = true; return; }
            if (long.TryParse(rest.AsSpan(2, nl - 2), NumberStyles.None, Inv, out var ack))
                lock (s_lock) { if (ack != s_evAck) { s_evAck = ack; s_evInDirty = true; } }
            rest = rest.Substring(nl + 1);
        }
        if (rest.StartsWith("seq ") && !SendSnapshotText(rest)) s_wTx.Retry = true;
    }

    // Our newest sample (Lua's coopnet_out.txt) to the friend, or to the bot.
    static void SendLocalSample(string outPath)
    {
        if (!Touched(outPath, s_wOut)) return;
        if (!TryReadOut(outPath, out var s)) { s_wOut.Retry = true; return; }
        SendSample(s);
    }

    static void SendSample(Sample s)
    {
        if (s.Seq == s_lastSentSeq) return;
        s_lastSentSeq = s.Seq;
        var pkt = Encode(s);
        if (IsSteam)
        {
            if (Steam.HasPeers) { Steam.Send(pkt); s_sent++; }
        }
        else if (s_cfg.mode == "bot")
        {
            Bot.SetCenter(s);   // circle mode: the bot circles where we first stood
            Bot.Record(s);      // follow mode: our path is the bot's trail
            Bot.LastLocal = s;
        }
        else
        {
            SendUdpAll(pkt);
            s_sent++;
        }
    }

    static void IoLoop()
    {
        var outPath = Path.Combine(s_dataDir, "coopnet_out.txt");
        var inPath = Path.Combine(s_dataDir, "coopnet_in.txt");
        var evOutPath = Path.Combine(s_dataDir, "coopnet_ev_out.txt");
        try { s_evOutLast = EvOutStart(evOutPath, Process.GetCurrentProcess().StartTime.ToUniversalTime()); }
        catch (Exception) { }                 // (the process's start can't be read: as before)
        var esOutPath = Path.Combine(s_dataDir, "coopnet_es_out.txt");
        var esInPath = Path.Combine(s_dataDir, "coopnet_es_in.txt");
        try { File.Delete(esInPath); } catch (Exception) { }   // no stale enemy positions from a past session
        var evInPath = Path.Combine(s_dataDir, "coopnet_ev_in.txt");
        try { File.Delete(evInPath); } catch (Exception) { }   // a new count starts at 1; Lua notices the reset
        var txPath = Path.Combine(s_dataDir, "coopnet_tx.txt");   // v0.65: Lua's sample + snapshot (see PumpTx)
        var rxPath = Path.Combine(s_dataDir, "coopnet_rx.txt");   // v0.65: everything received for Lua (WriteRxIfDirty)
        try { File.Delete(txPath); } catch (Exception) { }
        try { File.Delete(rxPath); } catch (Exception) { }
        OpenLink();
        if (s_rxLink != null) OpenEvLink(Path.Combine(s_dataDir, "coopnet_ev_out.dat"));
        try { IoPasses(txPath, rxPath, evOutPath); } finally { CloseLink(); }
    }
    static void IoPasses(string txPath, string rxPath, string evOutPath)
    {
        foreach (var f in new[] { "coopnet_world_out.txt", "coopnet_world_out2.txt", "coopnet_world_out3.txt", "coopnet_world_in.txt", "coopnet_world_state.txt" })
            try { File.Delete(Path.Combine(s_dataDir, f)); } catch (Exception) { }
        var period = TimeSpan.FromMilliseconds(1000.0 / Math.Max(1, s_cfg.sendHz));
        var lastStatus = Stopwatch.StartNew();
        var lastFriends = Stopwatch.StartNew();
        var lastParty = Stopwatch.StartNew();
        var lastCaps = Stopwatch.StartNew();
        for (int k = 2; k <= MaxSlots; k++)
        {
            try { File.Delete(Path.Combine(s_dataDir, SlotFile("coopnet_es_in", k))); } catch (Exception) { }
            try { File.Delete(Path.Combine(s_dataDir, SlotFile("coopnet_in", k))); } catch (Exception) { }
        }
        // The per-friend file names, built once (the fast pass runs 500 times a second).
        var inPaths = new string[MaxSlots + 1];
        var esInPaths = new string[MaxSlots + 1];
        for (int k = 1; k <= MaxSlots; k++)
        {
            inPaths[k] = Path.Combine(s_dataDir, SlotFile("coopnet_in", k));
            esInPaths[k] = Path.Combine(s_dataDir, SlotFile("coopnet_es_in", k));
        }
        var fastStep = TimeSpan.FromMilliseconds(FastStepMs);
        Action<byte[], ulong> onSteam = (data, from) => OnPacket(data, "steam:" + from, SlotOf(from));
        try { SendCaps(); } catch (Exception) { }      // what we take, said at once (then every 2 s)

        while (s_running)
        {
            var started = Stopwatch.StartNew();
            try
            {
                PumpTx(txPath);
                PollCommand();
                if (s_session != null)
                {
                    s_session.Tick();
                    s_localLobby?.Tick();
                    ApplySessionLink();
                    WriteSessionFiles();
                }
                if (IsSteam) Steam.Poll(onSteam);
                if (s_cfg.mode == "bot") { Bot.Tick(s_cfg, DeliverBot); s_sent++; }
                PumpEventsOut(evOutPath);
                EvFlush();                     // new events, and those due again (even when Lua wrote none)
                PumpWorld();                   // the host's world for a guest that asked (2026-12-15)
                WriteRxIfDirty(rxPath, s_rxLink, !s_luaLink);
                // v0.66: the received events go to Lua in coopnet_rx.txt ("@V", WriteRxIfDirty)
                if (lastParty.ElapsedMilliseconds > 3000) { lastParty.Restart(); SendParty(); }
                if (lastCaps.ElapsedMilliseconds > 2000) { lastCaps.Restart(); SendCaps(); }
                if (lastStatus.ElapsedMilliseconds > 1000 || (s_front != OwnWindow.InFront() && lastStatus.ElapsedMilliseconds > 100))
                {
                    lastStatus.Restart();
                    WriteStatus("running");
                }
                if (s_steamReady && !IsLocal && lastFriends.ElapsedMilliseconds > 2000)
                {
                    lastFriends.Restart();
                    WriteFriends();
                }
            }
            catch (ObjectDisposedException) { return; }
            catch (Exception e) { NoteIoError(e); }

            // Until the next full pass, look every FastStepMs at what must not wait (see FastStepMs).
            while (s_running)
            {
                var left = period - started.Elapsed;
                if (left <= TimeSpan.Zero) break;
                Thread.Sleep(left < fastStep ? left : fastStep);
                try
                {
                    PumpTx(txPath);
                    if (IsSteam) Steam.Poll(onSteam);
                    PumpEventsOut(evOutPath);
                    EvFlush();
                    WriteRxIfDirty(rxPath, s_rxLink, !s_luaLink);
                    // (events: in coopnet_rx.txt since v0.66)
                }
                catch (ObjectDisposedException) { return; }
                catch (Exception e) { NoteIoError(e); break; }   // once per pass, not 500 times a second
            }
        }
    }

    static bool TryReadOut(string path, out Sample s)
    {
        s = default;
        string line;
        try
        {
            using var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            using var sr = new StreamReader(fs);
            var all = sr.ReadToEnd();
            // A whole line only (v0.39): a read halfway through Lua's write could cut the last
            // number short (the stance flags, the look direction) and still parse.
            var nl = all.IndexOf('\n');
            line = nl > 0 ? all.Substring(0, nl) : null;
        }
        catch (IOException) { return false; }
        catch (UnauthorizedAccessException) { return false; }
        return line != null && TryParseLine(line, out s);
    }

    static void WriteInFileIfDirty(string path, int slot)
    {
        string text;
        lock (s_lock)
        {
            if (!s_rxDirty[slot]) return;
            s_rxDirty[slot] = false;
            var sb = new StringBuilder();
            foreach (var s in s_rx[slot]) sb.AppendLine(FormatLine(s));
            text = sb.ToString();
        }
        // Replace atomically so Lua never reads a half-written file.
        var tmp = path + ".tmp";
        File.WriteAllText(tmp, text);
        File.Move(tmp, path, true);
    }

    // How many game saves are on the disk (a guest with none, 2026-12-16): every .bin in remote/win64_save but data00-1.bin,
    // the settings, which every player has. "-": not known (no Steam, no settings file there: maybe not the right folder).
    static string s_saveFiles = "-";
    static long s_saveFilesT = -10000;
    static string SaveFiles()
    {
        long now = Environment.TickCount64;
        if (now - s_saveFilesT < 2000) return s_saveFiles;
        s_saveFilesT = now;
        s_saveFiles = "-";
        try
        {
            var local = s_steamReady ? Steam.UserDataFolder() : null;
            if (string.IsNullOrEmpty(local)) return s_saveFiles;
            var dir = Path.Combine(Path.GetDirectoryName(local.TrimEnd('\\', '/')), "remote", SaveDirFor(s_cfg.mode, s_cfg.localPlayer));
            if (!File.Exists(Path.Combine(dir, "data00-1.bin"))) return s_saveFiles;
            s_saveFiles = (Directory.GetFiles(dir, "*.bin").Length - 1).ToString();
        }
        catch { }
        return s_saveFiles;
    }

    static bool s_front;
    static void WriteStatus(string state)
    {
        string text, window = OwnWindow.Text();
        s_front = OwnWindow.InFront();
        int partsOn = 0;   // friends that get snapshots in parts
        foreach (var on in SnapPartsTo()) if (on) partsOn++;
        lock (s_lock)
        {
            text = $"state={state}\nmode={(IsLocal ? "local" : s_cfg.mode)}\nsplit={(IsLocal && !IsCopy ? 1 : 0)}\nsplitHelper={(!IsCopy && SplitHelper.There(GameDir) ? 1 : 0)}\nfront={(s_front ? 1 : 0)}\nwindow={window}\npeer={PeerText}\nsent={s_sent}\nrecv={s_recv}\nbad={s_bad}\nlastFrom={s_lastFrom}\n" +
                   $"time={DateTime.Now:HH:mm:ss}\n";
            if (s_cfg.mode == "bot") text += $"botExpect={Bot.Expect}\n";
            if (s_steamReady)
                text += $"steamSelf={Steam.SelfId}\nsteamName={Steam.SelfName}\nrelayStatus={Steam.RelayStatus()}\n";
            if (IsSteam) text += $"lastSendResult={Steam.LastSendResult}\npeerName={CoopSession.Short(Steam.PeerName(s_slot[1]), 32)}\n";
            for (int k = 2; k <= MaxSlots; k++)
                if (IsSteam && s_slot[k] != 0) text += $"peer{k}=steam:{s_slot[k]}\npeer{k}Name={CoopSession.Short(Steam.PeerName(s_slot[k]), 32)}\n";
            if (s_cfg.mode == "bot") text += $"botCount={Math.Max(1, Math.Min(MaxSlots, s_cfg.botCount))}\n";
            text += $"lastCommand={s_lastCommand}\nlastBackup={s_lastBackup}\nbackups={s_backupCount}\nsaveFiles={SaveFiles()}\nversion={Version}\nevSent={s_evSent}\nevRecv={s_evRecv}\nsnapSent={s_snapSent}\nsnapRecv={s_snapRecv}\n"
                + $"evPartial={s_evPartial}\nsnapPartial={s_snapPartial}\nsnapTooBig={s_snapTooBig}\n";
            // snapshots in parts (2026-12-02): sent, put together, lost a part; and whether this plugin sends parts now
            text += $"snapParts={s_snapParts}\nsnapJoined={s_snapJoined}\nsnapLost={s_snapLost}\nsnapPartsOn={partsOn}\n";
            if (s_cfg.udpSim) text += $"simKilled={s_simKilled}\n";
            text += EvStatus();     // events in quick packets (playtest 2026-12-05)
            text += $"evInLost={s_evInLost}\nioErrors={s_ioErrors}\nioError={s_ioError}\nrxBusy={RxBusy}\nlinkInPlace={(s_luaLink ? 1 : 0)}\nevInPlace={(s_evMarkPath != null ? 1 : 0)}\nlinkTorn={s_txLink?.Torn ?? 0}\n";
            text += $"fullModels={FullModels()}\n";
            text += $"modelsMoved={s_modelsMoved}\n";
        }
        WriteStatusSafe(text);
    }

    // "Third Person Full Model Placeholders" (Nexus RE7 mod 86, installed as loose files)
    // replaces the players' incomplete shadow models with complete ones under the same
    // paths. REFramework only reads loose files with its Loose File Loader on, so:
    // "1" = files present and loader on, "off" = files present but loader off, "0" = none.
    // Re-checked every 10 s (players copy the files in while the game runs).
    // Full-model files back in the game's own folders (v0.48). The installer (Install.cmd, step 5; before v0.52 "Use full models.cmd") moves the
    // mod's models to natives\stm\coop so only the friend's character uses them. In the
    // 2026-11-10 session they were in the game's own folders again (as well as under coop), and
    // the player saw their own character's face in first person. At every start, a model file
    // that also exists under coop is moved out of the game's way, to natives\stm\coop_spare
    // (nothing is deleted; a file the setup never moved is left alone, it may be another mod's).
    static int s_modelsMoved, s_modelsLeft;
    static void HealFullModels()
    {
        try
        {
            var game = Path.GetFullPath(Path.Combine(s_dataDir, "..", ".."));
            var stm = Path.Combine(game, "natives", "stm");
            foreach (var top in new[] { "character", "ch8", "ch9" })
            {
                var src = Path.Combine(stm, top);
                if (!Directory.Exists(src)) continue;
                foreach (var f in Directory.GetFiles(src, "*", SearchOption.AllDirectories))
                {
                    var name = Path.GetFileName(f);
                    if (!name.Contains(".mesh.") && !name.Contains(".mdf2.")) continue;
                    var rel = f.Substring(stm.Length + 1);
                    if (!File.Exists(Path.Combine(stm, "coop", rel))) continue;
                    try
                    {
                        var spare = Path.Combine(stm, "coop_spare", rel);
                        Directory.CreateDirectory(Path.GetDirectoryName(spare));
                        if (File.Exists(spare)) File.Delete(spare);
                        File.Move(f, spare);
                        s_modelsMoved++;
                    }
                    catch (Exception) { s_modelsLeft++; }
                }
            }
            if (s_modelsMoved + s_modelsLeft > 0)
                API.LogInfo($"[CoopNet] full models: {s_modelsMoved} files moved out of the game's own folders, {s_modelsLeft} could not be moved");
        }
        catch (Exception e) { API.LogWarning("[CoopNet] full models check: " + e.Message); }
    }

    static string s_fullModels = "0";
    static DateTime s_fullModelsAt = DateTime.MinValue;
    static string FullModels()
    {
        if ((DateTime.Now - s_fullModelsAt).TotalSeconds < 10) return s_fullModels;
        s_fullModelsAt = DateTime.Now;
        try
        {
            var game = Path.GetFullPath(Path.Combine(s_dataDir, "..", ".."));
            // The installer moves the mod's models under natives\stm\coop (left in
            // place they also replace the player's own first-person body).
            var f = Path.Combine(game, "natives", "stm", "coop", "character", "player", "pl2000", "pl2001", "pl2001.mesh.220128762");
            var unmoved = Path.Combine(game, "natives", "stm", "character", "player", "pl2000", "pl2001", "pl2001.mesh.220128762");
            if (!File.Exists(f)) { s_fullModels = File.Exists(unmoved) ? "move" : "0"; return s_fullModels; }
            // Set up, but a copy is in the game's own folder too (and couldn't be moved at start):
            // the player sees the inside of their own character's head.
            if (File.Exists(unmoved)) { s_fullModels = "move"; return s_fullModels; }
            var cfg = ReadShared(Path.Combine(game, "re2_fw_config.txt"));
            s_fullModels = cfg.Contains("LooseFileLoader_Enabled=true") ? "1" : "off";
        }
        catch (Exception) { s_fullModels = "0"; }
        return s_fullModels;
    }

    // coopnet_friends.txt for the Connect list: id<TAB>flags<TAB>coop version<TAB>name,
    // flags R = in RE7, C = co-op running, I = inviting us. Online friends only.
    static void WriteFriends()
    {
        var sb = new StringBuilder();
        var friends = Steam.Friends();
        s_friendsCache = friends;            // v0.80: the session's friends (SteamLobby.Friends), on this same thread
        if (s_session != null) TryWriteFile(Path.Combine(s_dataDir, "coopnet_invites.txt"), s_session.InvitesText());   // (every 2 s: a refused one comes again)
        foreach (var f in friends)
        {
            var flags = (f.InRe7 ? "R" : "") + (f.CoopVersion != "" ? "C" : "") + (f.InvitesMe ? "I" : "") + (f.HostsLobby ? "L" : "");
            var name = f.Name.Replace('\t', ' ').Replace('\r', ' ').Replace('\n', ' ');
            sb.Append(f.Id.ToString(Inv)).Append('\t').Append(flags == "" ? "-" : flags).Append('\t')
              .Append(f.CoopVersion == "" ? "-" : f.CoopVersion).Append('\t').Append(name).Append('\n');
        }
        TryWriteFile(Path.Combine(s_dataDir, "coopnet_friends.txt"), sb.ToString());
    }

    // Sessions (v0.80) ------------------------------------------------------------------------------------------------
    static CoopSession s_session;
    static readonly Stopwatch s_sessionClock = Stopwatch.StartNew();
    static int s_sessionWritten = -1, s_findWritten = -1;
    static bool s_sessionLinked;                     // the slots follow the session (not the configured friends)
    static List<Steam.Friend> s_friendsCache = new List<Steam.Friend>();

    // While a session is on, CoopNet links only to its other members (on a guest the owner is friend 1); party lists are ignored (OnParty) and nothing is saved to coopnet_config.json. When it ends, the
    // configured friends come back. Only in "steam" mode (the test copies link over "udp"; their lobbies still work).
    static void ApplySessionLink()
    {
        if (s_session == null || !IsSteam || !s_steamReady) return;
        if (s_session.Active)
        {
            // The friends of a session keep their slots while they're in it (2026-12-22, SlotMap): what came from the
            // others isn't touched by one who comes or goes. The first link lets go of the configured friends' data.
            var next = SlotMap.Assign(s_sessionLinked ? s_slot : new ulong[MaxSlots + 1], s_session.LinkPeers, s_session.LinkFirst, out var changed);
            if (s_sessionLinked && changed.Count == 0) return;
            if (!s_sessionLinked) changed = new List<int> { 1, 2, 3 };
            s_sessionLinked = true;
            for (int i = 1; i <= MaxSlots; i++) s_slot[i] = next[i];
            s_peerSteam = s_slot[1];
            Steam.SetPeers(new[] { s_slot[1], s_slot[2], s_slot[3] });
            lock (s_lock) foreach (var i in changed) ForgetSlot(i);
            if (Steam.HasPeers) SendCaps();      // (so the member's events needn't wait for our next "R8K2")
            var linked = new List<string>();
            for (int i = 1; i <= MaxSlots; i++) if (s_slot[i] != 0) linked.Add(i == 1 ? s_slot[i].ToString(Inv) : i.ToString(Inv) + ":" + s_slot[i].ToString(Inv));
            API.LogInfo("[CoopNet] session: linked to " + (linked.Count == 0 ? "nobody yet" : string.Join(", ", linked)));
        }
        else if (s_sessionLinked)
        {
            s_sessionLinked = false;
            RebuildSlots();
            lock (s_lock) for (int i = 1; i <= MaxSlots; i++) ForgetSlot(i);
            API.LogInfo("[CoopNet] session over: back to the configured friends (" + PeerText + ")");
        }
    }

    static void WriteSessionFiles()
    {
        if (s_session == null) return;
        try
        {
            if (s_session.Changes != s_sessionWritten)
            {
                int n = s_session.Changes;
                var text = s_session.StateText();
                if (TryWriteFile(Path.Combine(s_dataDir, "coopnet_session.txt"), text))
                {
                    s_sessionWritten = n;
                    API.LogInfo("[CoopNet] session: " + text.Replace("\n", " ").Trim());
                }
            }
            if (s_session.FindChanges != s_findWritten)
            {
                int n = s_session.FindChanges;
                if (TryWriteFile(Path.Combine(s_dataDir, "coopnet_sessions.txt"), s_session.SessionsText())) s_findWritten = n;
            }
        }
        catch (IOException) { s_sessionWritten = s_findWritten = -1; }      // tried again next pass
    }

    // ILobbySteam over the game's steam_api64.dll.
    sealed class SteamLobby : ILobbySteam
    {
        public bool Ready => s_steamReady && Steam.LobbiesReady;
        public ulong SelfId => Steam.SelfId;
        public string SelfName => Steam.SelfName;
        public ulong CreateLobby(int type, int maxMembers) => Steam.CreateLobby(type, maxMembers);
        public ulong JoinLobby(ulong lobby) => Steam.JoinLobby(lobby);
        public void LeaveLobby(ulong lobby) => Steam.LeaveLobby(lobby);
        public ulong RequestLobbyList(string version, string code) => Steam.RequestLobbyList(version, code);
        public ulong GetLobbyByIndex(int index) => Steam.GetLobbyByIndex(index);
        public string GetLobbyData(ulong lobby, string key) => Steam.GetLobbyData(lobby, key);
        public bool SetLobbyData(ulong lobby, string key, string value) => Steam.SetLobbyData(lobby, key, value);
        public string GetLobbyMemberData(ulong lobby, ulong member, string key) => Steam.GetLobbyMemberData(lobby, member, key);
        public void SetLobbyMemberData(ulong lobby, string key, string value) => Steam.SetLobbyMemberData(lobby, key, value);
        public ulong GetLobbyOwner(ulong lobby) => Steam.GetLobbyOwner(lobby);
        public int GetNumLobbyMembers(ulong lobby) => Steam.GetNumLobbyMembers(lobby);
        public ulong GetLobbyMemberByIndex(ulong lobby, int index) => Steam.GetLobbyMemberByIndex(lobby, index);
        public bool InviteUserToLobby(ulong lobby, ulong invitee) => Steam.InviteUserToLobby(lobby, invitee);
        public bool TryCallResult(ulong call, int callbackId, int size, out bool failed, out byte[] data) =>
            Steam.TryCallResult(call, callbackId, size, out failed, out data);
        public void SetPresence(string key, string value) => Steam.SetPresence(key, value);
        public IReadOnlyList<LobbyFriend> Friends()
        {
            var list = new List<LobbyFriend>();
            foreach (var f in s_friendsCache) list.Add(new LobbyFriend(f.Id, f.Name, f.CoopVersion, f.Lobby, f.InvitesMe));
            return list;
        }
        public string PersonaName(ulong id) => Steam.PeerName(id);
    }

    static void WriteStatusSafe(string text)
    {
        // (whole: written in place, Lua could read half of it, and find no friend in it; a refused one comes again in 1 s)
        try { if (s_dataDir != null) TryWriteFile(Path.Combine(s_dataDir, "coopnet_status.txt"), text); } catch { }
    }
    // An error in the IO loop's pass: counted, in the log (at most every 10 s) and in the status file's ioError line.
    // (It replaced the whole status file with one line: Lua read no friend, no version and no save count from it.)
    static long s_ioErrors, s_ioErrorSaidAt;
    static string s_ioError = "";
    static void NoteIoError(Exception e)
    {
        s_ioErrors++;
        s_ioError = e.GetType().Name + ": " + e.Message.Replace('\n', ' ').Replace('\r', ' ')
            + (e.TargetSite != null ? " (in " + e.TargetSite.Name + ")" : "");
        long now = Environment.TickCount64;
        if (s_ioErrorSaidAt != 0 && now - s_ioErrorSaidAt < 10000) return;
        s_ioErrorSaidAt = now;
        API.LogWarning($"[CoopNet] io error ({s_ioErrors} so far): {s_ioError}");
    }

    // Text line <-> sample: "seq t px py pz qx qy qz qw bank id frame" ----------

    static readonly CultureInfo Inv = CultureInfo.InvariantCulture;

    static bool TryParseLine(string line, out Sample s)
    {
        s = default;
        var p = line.Trim().Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (p.Length < 14) return false;
        try
        {
            s.Seq = uint.Parse(p[0], Inv);
            s.T = double.Parse(p[1], Inv);
            s.Px = float.Parse(p[2], Inv); s.Py = float.Parse(p[3], Inv); s.Pz = float.Parse(p[4], Inv);
            s.Qx = float.Parse(p[5], Inv); s.Qy = float.Parse(p[6], Inv); s.Qz = float.Parse(p[7], Inv); s.Qw = float.Parse(p[8], Inv);
            s.Bank = uint.Parse(p[9], Inv); s.Id = uint.Parse(p[10], Inv);
            s.Frame = float.Parse(p[11], Inv);
            s.LookYaw = float.Parse(p[12], Inv); s.LookPitch = float.Parse(p[13], Inv);
            return true;
        }
        catch (FormatException) { return false; }
        catch (OverflowException) { return false; }
    }

    static string FormatLine(Sample s) => string.Format(Inv,
        "{0} {1:R} {2:R} {3:R} {4:R} {5:R} {6:R} {7:R} {8:R} {9} {10} {11:R} {12:R} {13:R}",
        s.Seq, s.T, s.Px, s.Py, s.Pz, s.Qx, s.Qy, s.Qz, s.Qw, s.Bank, s.Id, s.Frame, s.LookYaw, s.LookPitch);

    // Binary packet <-> sample ----------------------------------------------------

    static byte[] Encode(Sample s)
    {
        var b = new byte[PacketSize];
        var w = new BinaryWriter(new MemoryStream(b));
        w.Write(Magic);
        w.Write(s.Seq); w.Write(s.T);
        w.Write(s.Px); w.Write(s.Py); w.Write(s.Pz);
        w.Write(s.Qx); w.Write(s.Qy); w.Write(s.Qz); w.Write(s.Qw);
        w.Write(s.Bank); w.Write(s.Id); w.Write(s.Frame);
        w.Write(s.LookYaw); w.Write(s.LookPitch);
        return b;
    }

    static bool TryDecode(byte[] b, out Sample s)
    {
        s = default;
        if (b.Length != PacketSize || b[0] != Magic[0] || b[1] != Magic[1] || b[2] != Magic[2] || b[3] != Magic[3])
            return false;
        var r = new BinaryReader(new MemoryStream(b, 4, PacketSize - 4));
        s.Seq = r.ReadUInt32(); s.T = r.ReadDouble();
        s.Px = r.ReadSingle(); s.Py = r.ReadSingle(); s.Pz = r.ReadSingle();
        s.Qx = r.ReadSingle(); s.Qy = r.ReadSingle(); s.Qz = r.ReadSingle(); s.Qw = r.ReadSingle();
        s.Bank = r.ReadUInt32(); s.Id = r.ReadUInt32(); s.Frame = r.ReadSingle();
        s.LookYaw = r.ReadSingle(); s.LookPitch = r.ReadSingle();
        return SaneSample(s.T, s.Px, s.Py, s.Pz, s.Qx, s.Qy, s.Qz, s.Qw, s.Frame, s.LookYaw, s.LookPitch);
    }
}

// Sessions (v0.80, 2026-11-29) ----------------------------------------------------------------------------------
// A host opens a Steam lobby for two: Public (anyone with the mod finds it), Friends only (the host's Steam friends
// find it) or Invite only (nobody finds it; the host invites friends). The lobby's owner is the session's host.
// Lua sends "session ..." lines (coopnet_command.txt) and reads coopnet_session.txt, coopnet_sessions.txt and
// coopnet_invites.txt; CoopNet links only to the session's other member while a session is on (ApplySessionLink).

// A Steam friend as a session sees them: their mod version ("coop_re8" presence) and hosted lobby ("coop_re8_lobby":
// "<lobby> <type> <members> <mode> <chapter>"), and whether they invite us ("coop_re8_to" holds our id).
internal readonly struct LobbyFriend
{
    public readonly ulong Id;
    public readonly string Name, Version, Lobby;
    public readonly bool InvitesMe;
    public LobbyFriend(ulong id, string name, string version, string lobby, bool invitesMe)
    { Id = id; Name = name ?? ""; Version = version ?? ""; Lobby = lobby ?? ""; InvitesMe = invitesMe; }
}

// A friend's snapshots in parts ("R8S2", CoopNet.SnapPackets) put back together, newest only (2026-12-02). Each part
// carries its run (new each time the friend's plugin starts) and the snapshot's id in that run (from 0). Parts can come
// in any order; a snapshot is whole when its last part comes in. A part of an older snapshot than the newest begun came
// too late and is dropped, and so is a late part from an earlier run. A snapshot still missing a part when a newer one
// begins is lost (Lost counts them): quick packets aren't sent again, and the next snapshot is newer anyway.
internal sealed class SnapJoin
{
    const int KeepRuns = 16;   // earlier runs remembered, so their late parts never start a run again
    // Parts in a row with no snapshot put together, after which the next part starts again whatever its run and id
    // (review 2026-12-02): a far-off id (garbled, or a stranger's), or a late part of a run this slot never saw, held
    // every later snapshot back for good. A few snapshots' worth: 32 parts is 1-3 s.
    const int StallParts = 32;
    public long Lost;
    uint _run, _id;
    bool _any, _done;
    int _sinceDone;
    readonly List<uint> _oldRuns = new List<uint>();
    byte[][] _parts;
    int _have;

    // One part in; the snapshot's text when this part completed it, else null.
    public string Add(byte[] pkt)
    {
        if (!CoopNet.IsSnapPart(pkt)) return null;
        uint run = (uint)(pkt[4] | pkt[5] << 8 | pkt[6] << 16 | pkt[7] << 24);
        uint id = (uint)(pkt[8] | pkt[9] << 8 | pkt[10] << 16 | pkt[11] << 24);
        int index = pkt[12], count = pkt[13];
        if (count < 1 || index >= count) return null;
        if (pkt.Length > CoopNet.SnapPartMaxBytes || count > CoopNet.SnapMaxParts) return null;   // never sent so
        bool stalled = ++_sinceDone > StallParts;
        if (stalled) { _oldRuns.Clear(); _sinceDone = 0; }
        if (!_any || run != _run)
        {
            if (_oldRuns.Contains(run)) return null;   // a late part from before the friend's plugin started again
            if (_any)
            {
                _oldRuns.Add(_run);
                if (_oldRuns.Count > KeepRuns) _oldRuns.RemoveAt(0);
            }
            Begin(run, id, count);
        }
        else if (id != _id)
        {
            if (id < _id && !stalled) return null;   // a late part of an older snapshot
            Begin(run, id, count);
        }
        if (_done || count != _parts.Length || _parts[index] != null) return null;   // a copy, or doesn't match its parts
        _parts[index] = pkt;
        if (++_have < count) return null;
        _done = true;
        _sinceDone = 0;
        int len = 0;
        foreach (var p in _parts) len += p.Length - CoopNet.SnapPartHeader;
        var body = new byte[len];
        int at = 0;
        foreach (var p in _parts)
        {
            Buffer.BlockCopy(p, CoopNet.SnapPartHeader, body, at, p.Length - CoopNet.SnapPartHeader);
            at += p.Length - CoopNet.SnapPartHeader;
        }
        _parts = null;
        return Encoding.UTF8.GetString(body);
    }

    void Begin(uint run, uint id, int count)
    {
        if (_any && !_done) Lost++;   // the one being put together never got whole
        _any = true; _run = run; _id = id; _done = false; _have = 0;
        _parts = new byte[count][];
    }
}

// One big text to one friend (2026-12-15: the host's world, coop8_hostworld.lua): deflated, in parts of one quick packet
// each. Its own lane: through the events it would have held back every door and item behind it, and been rewritten with
// them in coopnet_rx.txt. "R8W2" + u32 id + u32 sum of the whole + u16 index + u16 count + bytes; the answer "R8X2" + u32
// id + u16 count + a bit per part here.
internal static class WorldLane
{
    internal static readonly byte[] Magic = { (byte)'R', (byte)'8', (byte)'W', (byte)'2' };
    internal static readonly byte[] AckMagic = { (byte)'R', (byte)'8', (byte)'X', (byte)'2' };
    internal const int Header = 16, AckHeader = 10, Room = CoopNet.EvMaxPacket - Header, MaxParts = 1024;
    internal const int MaxText = 16 * 1024 * 1024;      // bytes unpacked: the text comes from another PC (a real one is ~0.6 MB)

    // The stamp in our game's "worldask <stamp> <format>" (0: another event).
    internal static uint AskedId(string ev)
    {
        if (!ev.StartsWith("worldask ", StringComparison.Ordinal)) return 0;
        var p = ev.Split(' ');
        return p.Length == 3 && uint.TryParse(p[1], System.Globalization.NumberStyles.None, System.Globalization.CultureInfo.InvariantCulture, out var id) ? id : 0;
    }

    // (System.IO.Compression isn't among the assemblies REFramework compiles plugins against: found at run time, as
    // ZipFile is for the save backups)
    static Stream Deflate(Stream inner, bool pack)
    {
        var t = Type.GetType("System.IO.Compression.DeflateStream, System.IO.Compression", true);
        var mode = Type.GetType("System.IO.Compression.CompressionMode, System.IO.Compression", true);
        return (Stream)Activator.CreateInstance(t, inner, Enum.Parse(mode, pack ? "Compress" : "Decompress"), true);
    }
    internal static byte[] Pack(string text)
    {
        try
        {
            var ms = new MemoryStream();
            using (var d = Deflate(ms, true)) { var b = Encoding.UTF8.GetBytes(text); d.Write(b, 0, b.Length); }
            return ms.ToArray();
        }
        catch (Exception) { return null; }
    }
    // null: not readable, or more than MaxText
    internal static string Unpack(byte[] body)
    {
        try
        {
            var ms = new MemoryStream();
            using (var d = Deflate(new MemoryStream(body), false))
            {
                var b = new byte[65536];
                int n;
                while ((n = d.Read(b, 0, b.Length)) > 0)
                {
                    if (ms.Length + n > MaxText) return null;
                    ms.Write(b, 0, n);
                }
            }
            return ms.Length == 0 ? null : Encoding.UTF8.GetString(ms.GetBuffer(), 0, (int)ms.Length);
        }
        catch (Exception) { return null; }
    }
    // Lua's file: "world <stamp>", the text, "end <stamp>"; false while it is half-written.
    internal static bool ReadOut(string all, out uint stamp, out string text)
    {
        stamp = 0; text = null;
        all = all.Replace("\r", "").TrimEnd('\n');
        int a = all.IndexOf('\n'), z = all.LastIndexOf('\n');
        if (a <= 0 || z <= a || !all.StartsWith("world ")) return false;
        var st = all.Substring(6, a - 6);
        if (all.Substring(z + 1) != "end " + st || !uint.TryParse(st, out stamp)) return false;
        text = all.Substring(a + 1, z - a - 1);
        return true;
    }
    internal static uint Sum(byte[] b)
    {
        uint h = 2166136261;
        foreach (var x in b) h = (h ^ x) * 16777619;
        return h;
    }
}

internal sealed class WorldSend
{
    internal const int Burst = 4;             // packets at once,
    internal const long EveryMs = 20;         // this often: ~240 KB a second at most (a world is ~65 KB)
    internal const long ResendMs = 400, GiveUpMs = 30000;
    public readonly uint Id;
    readonly byte[] _body;
    readonly uint _sum;
    readonly long[] _at;      // when each part last went (0: never)
    readonly bool[] _got;
    long _last = long.MinValue / 2, _progress = -1;
    int _next;
    public int Count => _at.Length;
    public int Acked { get; private set; }
    public bool Done => Acked == Count;

    public WorldSend(uint id, byte[] body)
    {
        Id = id; _body = body; _sum = WorldLane.Sum(body);
        int n = Math.Max(1, (body.Length + WorldLane.Room - 1) / WorldLane.Room);
        _at = new long[n]; _got = new bool[n];
        for (int i = 0; i < n; i++) _at[i] = long.MinValue / 2;
    }
    public bool GaveUp(long now) => !Done && _progress >= 0 && now - _progress > GiveUpMs;

    public List<byte[]> Due(long now)
    {
        var list = new List<byte[]>();
        if (_progress < 0) _progress = now;
        if (Done || now - _last < EveryMs) return list;
        for (int k = 0; k < Count && list.Count < Burst; k++)
        {
            int i = (_next + k) % Count;
            if (_got[i] || now - _at[i] < ResendMs) continue;
            _at[i] = now;
            list.Add(Part(i));
            if (list.Count == Burst) { _next = (i + 1) % Count; break; }
        }
        if (list.Count > 0) _last = now;
        return list;
    }
    byte[] Part(int i)
    {
        int at = i * WorldLane.Room, n = Math.Min(WorldLane.Room, _body.Length - at);
        var p = new byte[WorldLane.Header + n];
        Buffer.BlockCopy(WorldLane.Magic, 0, p, 0, 4);
        CoopNet.PutU32(p, 4, Id);
        CoopNet.PutU32(p, 8, _sum);
        p[12] = (byte)i; p[13] = (byte)(i >> 8);
        p[14] = (byte)Count; p[15] = (byte)(Count >> 8);
        Buffer.BlockCopy(_body, at, p, WorldLane.Header, n);
        return p;
    }
    public void Ack(byte[] d, long now)
    {
        if (d.Length < WorldLane.AckHeader || CoopNet.GetU32(d, 4) != Id || (d[8] | d[9] << 8) != Count) return;
        if (d.Length < WorldLane.AckHeader + (Count + 7) / 8) return;
        // (the answer is the truth, a part it no longer has included: a world damaged on the way is taken anew)
        bool any = false;
        Acked = 0;
        for (int i = 0; i < Count; i++)
        {
            bool has = (d[WorldLane.AckHeader + i / 8] & (1 << (i % 8))) != 0;
            any |= has && !_got[i];
            _got[i] = has;
            if (has) Acked++;
        }
        if (any) _progress = now;
    }
}

internal sealed class WorldTake
{
    byte[][] _parts;
    uint _sum, _before;
    bool _any;
    public uint Id { get; private set; }
    public int Count => _parts?.Length ?? 0;
    public int Have { get; private set; }
    public bool Whole { get; private set; }

    // One packet in: the answer to send (null: not one of ours), and the whole body once, when its last part is here.
    public byte[] Add(byte[] d, long now, out byte[] body)
    {
        body = null;
        if (d.Length < WorldLane.Header || d.Length > CoopNet.EvMaxPacket) return null;
        uint id = CoopNet.GetU32(d, 4), sum = CoopNet.GetU32(d, 8);
        int index = d[12] | d[13] << 8, count = d[14] | d[15] << 8;
        if (count < 1 || count > WorldLane.MaxParts || index >= count) return null;
        if (!_any || id != Id || sum != _sum || count != Count)
        {
            if (_any && id == _before && id != Id) return null;      // a late one of the world before this one
            if (_any && id == Id && Whole) return null;              // this world is in: no other body under its id
            if (_any) _before = Id;
            _any = true;
            Id = id; _sum = sum; _parts = new byte[count][]; Have = 0; Whole = false;
        }
        if (!Whole && _parts[index] == null)
        {
            var b = new byte[d.Length - WorldLane.Header];
            Buffer.BlockCopy(d, WorldLane.Header, b, 0, b.Length);
            _parts[index] = b;
            Have++;
            if (Have == count)
            {
                var ms = new MemoryStream();
                foreach (var p in _parts) ms.Write(p, 0, p.Length);
                var all = ms.ToArray();
                if (WorldLane.Sum(all) == _sum) { Whole = true; body = all; for (int i = 0; i < count; i++) _parts[i] = Array.Empty<byte>(); }
                else { _parts = new byte[count][]; Have = 0; }       // damaged on the way: all of it again
            }
        }
        var a = new byte[WorldLane.AckHeader + (count + 7) / 8];
        Buffer.BlockCopy(WorldLane.AckMagic, 0, a, 0, 4);
        CoopNet.PutU32(a, 4, Id);
        a[8] = (byte)count; a[9] = (byte)(count >> 8);
        for (int i = 0; i < count; i++) if (_parts[i] != null) a[WorldLane.AckHeader + i / 8] |= (byte)(1 << (i % 8));
        return a;
    }
}

// Events in quick packets to one friend (playtest 2026-12-05; see CoopNet's "Events in quick packets"). Each event gets
// the next number (seq) of this link's run; one longer than a packet goes in pieces, each its own seq, "more" set on all
// but the last. New events go at once; one the friend hasn't answered goes again after 0.25 s, 0.5 s, 1 s, then every
// 2 s. At most Window are out at a time. With no answer for GiveUpMs the friend is gone: what waited is dropped
// (Expired), and the next packets' base tells the friend's plugin to skip it.
internal sealed class EvSend
{
    internal const int Window = 256;
    internal const long GiveUpMs = 30000;
    sealed class Msg { public uint Seq; public byte More; public byte[] Body; public long SentAt; public int Sends; public bool Got; }
    public readonly ulong Peer;      // the friend it is for (made again when another friend takes the slot)
    public readonly long Made;       // when (ms): the friend's plugin has CoopNet.EvCapsWaitMs to say how it takes them
    public uint Run;                 // this link's run (CoopNet: random, so a late answer meant for another link fits none)
    public bool SaidOld;             // (CoopNet logged that this friend gets them the old way)
    uint _next = 1;
    long _progress;
    readonly List<Msg> _q = new List<Msg>();
    public long Sent, Resent, Acked, Expired;

    public EvSend(ulong peer, long now) { Peer = peer; Made = now; _progress = now; }
    public int Waiting => _q.Count;
    // the oldest event the friend still has to take
    public uint Base { get { foreach (var m in _q) if (!m.Got) return m.Seq; return _next; } }

    public void Add(byte[] text, long now)
    {
        if (_q.Count == 0) _progress = now;
        int at = 0;
        do
        {
            int n = Math.Min(CoopNet.Ev2Room, text.Length - at);
            var body = new byte[n];
            Buffer.BlockCopy(text, at, body, 0, n);
            at += n;
            _q.Add(new Msg { Seq = _next++, More = (byte)(at < text.Length ? 1 : 0), Body = body });
        } while (at < text.Length);
    }

    // The friend has every event up to got. The answered pieces of an event it doesn't have whole yet stay (Got), so
    // TakeWhole can still send that event whole (audit 2026-12-18: its tail alone went out as an event of its own).
    public void Ack(uint got, long now)
    {
        int k = 0, fresh = 0;
        for (; k < _q.Count && _q[k].Seq <= got; k++)
            if (!_q[k].Got) { _q[k].Got = true; fresh++; }
        if (fresh == 0) return;
        int cut = k;
        while (cut > 0 && _q[cut - 1].More != 0) cut--;
        _q.RemoveRange(0, cut);
        Acked += fresh;
        _progress = now;
    }

    static long Rto(int sends) => Math.Min(2000L, 250L << Math.Min(3, sends - 1));

    // The packets to send now ("R8E2"): new events and those due again, in seq order, as many to a packet as fit.
    public List<byte[]> Due(uint run, long now)
    {
        var list = new List<byte[]>();
        if (_q.Count > 0 && now - _progress > GiveUpMs)
        {
            foreach (var m in _q) if (!m.Got) Expired++;
            _q.Clear();
            _progress = now;
            return list;
        }
        uint baseSeq = Base;
        List<Msg> cur = null;
        int size = CoopNet.Ev2Header, first = 0;
        while (first < _q.Count && _q[first].Got) first++;      // (answered pieces kept for TakeWhole: not in the window)
        int n = Math.Min(_q.Count, first + Window);
        for (int i = first; i < n; i++)
        {
            var m = _q[i];
            if (m.Sends > 0 && now - m.SentAt < Rto(m.Sends)) continue;
            int need = CoopNet.Ev2RecHeader + m.Body.Length;
            if (cur != null && (size + need > CoopNet.EvMaxPacket || cur.Count == 255))
            {
                list.Add(Pack(run, baseSeq, cur, size));
                cur = null;
                size = CoopNet.Ev2Header;
            }
            (cur ??= new List<Msg>()).Add(m);
            size += need;
            if (m.Sends > 0) Resent++; else Sent++;
            m.Sends++;
            m.SentAt = now;
        }
        if (cur != null) list.Add(Pack(run, baseSeq, cur, size));
        return list;
    }

    static byte[] Pack(uint run, uint baseSeq, List<Msg> ms, int size)
    {
        var p = new byte[size];
        Buffer.BlockCopy(CoopNet.Ev2Magic, 0, p, 0, 4);
        CoopNet.PutU32(p, 4, run);
        CoopNet.PutU32(p, 8, baseSeq);
        p[12] = (byte)ms.Count;
        int at = CoopNet.Ev2Header;
        foreach (var m in ms)
        {
            CoopNet.PutU32(p, at, m.Seq);
            p[at + 4] = m.More;
            p[at + 5] = (byte)m.Body.Length;
            p[at + 6] = (byte)(m.Body.Length >> 8);
            Buffer.BlockCopy(m.Body, 0, p, at + CoopNet.Ev2RecHeader, m.Body.Length);
            at += CoopNet.Ev2RecHeader + m.Body.Length;
        }
        return p;
    }

    // Everything waiting, each event whole (pieces put back together), for a friend whose plugin takes them only on
    // Steam's reliable channel ("R8E1").
    public List<string> TakeWhole()
    {
        var list = new List<string>();
        var buf = new MemoryStream();
        foreach (var m in _q)
        {
            buf.Write(m.Body, 0, m.Body.Length);
            if (m.More == 0) { list.Add(Encoding.UTF8.GetString(buf.ToArray())); buf.SetLength(0); }
        }
        _q.Clear();
        return list;
    }
}

// Events in quick packets from one friend (see EvSend), handed on in order and once each. A packet of a new run (the
// friend's plugin started again, or made a new link to us) starts over from that packet's base; a late packet of the
// run before is dropped. A base past what we have means the friend gave up on those (no answer for EvSend.GiveUpMs):
// they're skipped (Skipped).
internal sealed class EvTake
{
    const int MaxHeld = 4096;
    uint _run, _oldRun, _next;
    bool _any;
    readonly Dictionary<uint, (byte more, byte[] body)> _held = new Dictionary<uint, (byte, byte[])>();
    MemoryStream _piece;
    bool _tooLong;      // the rest of an event dropped for its size is still coming
    public long Dup, Skipped, TooLong;

    // One "R8E2" packet in: the events it lets us hand on, in order (maybe none); null when it isn't one to answer (not
    // whole, or a late one of the friend's earlier run). The answer ("R8A2"): every event of run up to got is here.
    public List<string> Take(byte[] pkt, out uint run, out uint got)
    {
        run = 0;
        got = 0;
        if (!CoopNet.IsEv2(pkt) || pkt.Length < CoopNet.Ev2Header) return null;
        uint r = CoopNet.GetU32(pkt, 4), baseSeq = CoopNet.GetU32(pkt, 8);
        int count = pkt[12], p = CoopNet.Ev2Header;
        var recs = new List<(uint seq, byte more, int at, int len)>(count);
        for (int k = 0; k < count; k++)      // every record read first: a packet that doesn't add up hands nothing on
        {
            if (p + CoopNet.Ev2RecHeader > pkt.Length) return null;
            int len = pkt[p + 5] | pkt[p + 6] << 8;
            if (p + CoopNet.Ev2RecHeader + len > pkt.Length) return null;
            recs.Add((CoopNet.GetU32(pkt, p), pkt[p + 4], p + CoopNet.Ev2RecHeader, len));
            p += CoopNet.Ev2RecHeader + len;
        }
        if (p != pkt.Length) return null;
        if (!_any || r != _run)
        {
            if (_any && r == _oldRun) return null;
            if (_any) _oldRun = _run;
            _any = true;
            _run = r;
            _next = baseSeq;
            _held.Clear();
            _piece = null;
            _tooLong = false;
        }
        if (baseSeq > _next)
        {
            Skipped += baseSeq - _next;
            foreach (var k in new List<uint>(_held.Keys)) if (k < baseSeq) _held.Remove(k);
            _next = baseSeq;
            _piece = null;
            _tooLong = false;
        }
        foreach (var rec in recs)
        {
            if (rec.seq < _next || _held.ContainsKey(rec.seq)) { Dup++; continue; }
            if (_held.Count >= MaxHeld) continue;      // (sent again later)
            var body = new byte[rec.len];
            Buffer.BlockCopy(pkt, rec.at, body, 0, rec.len);
            _held[rec.seq] = (rec.more, body);
        }
        var list = new List<string>();
        while (_held.TryGetValue(_next, out var m))
        {
            _held.Remove(_next);
            _next++;
            // An event in pieces past CoopNet.MaxEventBytes is dropped whole (it grew without end while every piece said
            // "more"); the pieces still coming are answered and thrown away up to its last.
            if (_tooLong) { if (m.more == 0) _tooLong = false; continue; }
            if ((_piece?.Length ?? 0) + m.body.Length > CoopNet.MaxEventBytes)
            {
                _piece = null;
                TooLong++;
                _tooLong = m.more != 0;
                continue;
            }
            if (m.more != 0) { (_piece ??= new MemoryStream()).Write(m.body, 0, m.body.Length); continue; }
            if (_piece == null) { list.Add(Encoding.UTF8.GetString(m.body)); continue; }
            _piece.Write(m.body, 0, m.body.Length);
            list.Add(Encoding.UTF8.GetString(_piece.ToArray()));
            _piece = null;
        }
        run = r;
        got = _next - 1;
        return list;
    }
}

// The Steam calls a session needs: the game's steam_api64.dll in game (CoopNet.SteamLobby), a fake in dev/cstest.
internal interface ILobbySteam
{
    bool Ready { get; }
    ulong SelfId { get; }
    string SelfName { get; }
    ulong CreateLobby(int type, int maxMembers);      // a SteamAPICall_t; 0 = refused
    ulong JoinLobby(ulong lobby);
    void LeaveLobby(ulong lobby);
    ulong RequestLobbyList(string version, string code);   // with the filters: coop8 = 1, ver, a free slot, worldwide; a code: coop8 = code, ver, code
    ulong GetLobbyByIndex(int index);
    string GetLobbyData(ulong lobby, string key);
    bool SetLobbyData(ulong lobby, string key, string value);
    string GetLobbyMemberData(ulong lobby, ulong member, string key);   // "" when not set
    void SetLobbyMemberData(ulong lobby, string key, string value);    // our own, in a lobby we're in
    ulong GetLobbyOwner(ulong lobby);
    int GetNumLobbyMembers(ulong lobby);
    ulong GetLobbyMemberByIndex(ulong lobby, int index);
    bool InviteUserToLobby(ulong lobby, ulong invitee);
    bool TryCallResult(ulong call, int callbackId, int size, out bool failed, out byte[] data);   // false: still running
    void SetPresence(string key, string value);
    IReadOnlyList<LobbyFriend> Friends();
    string PersonaName(ulong id);
}

// Split screen (2026-12-26): the two games' own "lobby" on this PC, in place of Steam's. Player 1 has it, player 2 is in it while player 1's
// game is heard. Each game says all it has - whether it is in, the host's words (D) and its own (M) - when any of it changes and every
// 0.5 s, as "R8L1" + lines; so a lost packet or a game started again needs no more than the next one.
internal sealed class LocalLobby : ILobbySteam
{
    internal const ulong Id = (1UL << 56) | (8UL << 52) | 1;         // (reads as a lobby's number)
    const double Every = 0.5, GoneAfter = 5;
    const int MaxPacket = 4096;
    static readonly byte[] Magic = { (byte)'R', (byte)'8', (byte)'L', (byte)'1' };
    static readonly CultureInfo Inv = CultureInfo.InvariantCulture;
    readonly int _me;
    readonly ulong _base;
    readonly string _ver;
    readonly Action<byte[]> _send;
    readonly Func<double> _now;
    readonly object _lock = new object();                       // (packets come in on the socket's thread)
    readonly SortedDictionary<string, string> _data = new SortedDictionary<string, string>(StringComparer.Ordinal), _mine = new SortedDictionary<string, string>(StringComparer.Ordinal);
    Dictionary<string, string> _theirs = new Dictionary<string, string>();
    double _heardAt = double.NegativeInfinity, _saidAt = double.NegativeInfinity;
    bool _in, _changed = true;
    ulong _create, _join;

    // steamId: the account both play on (CoopNet.LocalId)
    public LocalLobby(int player, ulong steamId, string version, Action<byte[]> send, Func<double> clock) { _me = player; _base = steamId; _ver = version; _send = send; _now = clock; }

    internal static bool IsPacket(byte[] d) => d.Length >= 4 && d[0] == Magic[0] && d[1] == Magic[1] && d[2] == Magic[2] && d[3] == Magic[3];
    internal void On(byte[] d)
    {
        if (!IsPacket(d) || d.Length > MaxPacket) return;
        var t = new Dictionary<string, string>();
        foreach (var line in Encoding.UTF8.GetString(d, 4, d.Length - 4).Split('\n'))
        {
            int e = line.IndexOf('=');
            if (e > 0) t[line.Substring(0, e)] = line.Substring(e + 1);
        }
        if (!t.TryGetValue("from", out var from) || from != (3 - _me).ToString(Inv) || !t.TryGetValue("ver", out var ver) || ver != _ver) return;
        lock (_lock) { _theirs = t; _heardAt = _now(); }
    }
    internal void Tick()
    {
        double now = _now();
        byte[] pkt;
        lock (_lock)
        {
            if (!_changed && now - _saidAt < Every && now >= _saidAt) return;
            _changed = false; _saidAt = now;
            var sb = new StringBuilder("R8L1from=").Append(_me.ToString(Inv)).Append("\nver=").Append(_ver).Append("\nin=").Append(_in ? 1 : 0);
            if (_me == 1) foreach (var kv in _data) sb.Append("\nD ").Append(kv.Key).Append('=').Append(kv.Value);
            foreach (var kv in _mine) sb.Append("\nM ").Append(kv.Key).Append('=').Append(kv.Value);
            pkt = Encoding.UTF8.GetBytes(sb.ToString());
        }
        if (pkt.Length <= MaxPacket) _send(pkt);
    }
    bool Heard => _now() - _heardAt < GoneAfter;
    string Theirs(string key) { lock (_lock) return Heard && _theirs.TryGetValue(key, out var v) ? v : ""; }
    void Put(SortedDictionary<string, string> d, string key, string value)
    {
        value = (value ?? "").Replace('\r', ' ').Replace('\n', ' ');
        lock (_lock) { if (d.TryGetValue(key, out var was) && was == value) return; d[key] = value; _changed = true; }
    }
    void SetIn(bool on) { lock (_lock) { if (_in != on) { _in = on; _changed = true; } } }

    public bool Ready => true;
    internal int Player => _me;
    public ulong SelfId => CoopNet.LocalId(_base, _me);
    public string SelfName => PersonaName(SelfId);
    public string PersonaName(ulong id) => id == CoopNet.LocalId(_base, 2) ? "Player 2" : "Player 1";
    public ulong CreateLobby(int type, int maxMembers) => _create = 1;
    public ulong JoinLobby(ulong lobby) => _join = 2;
    public void LeaveLobby(ulong lobby) => SetIn(false);
    public bool TryCallResult(ulong call, int callbackId, int size, out bool failed, out byte[] data)
    {
        failed = false; data = null;
        if (call == _create && _create != 0)
        {
            _create = 0; SetIn(true);
            data = new byte[16]; BitConverter.GetBytes(1).CopyTo(data, 0); BitConverter.GetBytes(Id).CopyTo(data, 8);
            return true;
        }
        // (in once player 1's game has said it has the session)
        if (call != _join || _join == 0 || Theirs("in") != "1" || Theirs("D coop8") != "1") return false;
        _join = 0; SetIn(true);
        data = new byte[24]; BitConverter.GetBytes(Id).CopyTo(data, 0); BitConverter.GetBytes(1u).CopyTo(data, 16);
        return true;
    }
    public string GetLobbyData(ulong lobby, string key)
    {
        if (_me != 1) return Theirs("D " + key);
        lock (_lock) return _data.TryGetValue(key, out var v) ? v : "";
    }
    public bool SetLobbyData(ulong lobby, string key, string value) { if (_me == 1) Put(_data, key, value); return _me == 1; }
    public string GetLobbyMemberData(ulong lobby, ulong member, string key)
    {
        if (member != SelfId) return Theirs("M " + key);
        lock (_lock) return _mine.TryGetValue(key, out var v) ? v : "";
    }
    public void SetLobbyMemberData(ulong lobby, string key, string value) => Put(_mine, key, value);
    public ulong GetLobbyOwner(ulong lobby) => CoopNet.LocalId(_base, 1);
    List<ulong> Here()
    {
        var l = new List<ulong>();
        for (int p = 1; p <= 2; p++) if (p == _me ? _in : Theirs("in") == "1") l.Add(CoopNet.LocalId(_base, p));
        return l;
    }
    public int GetNumLobbyMembers(ulong lobby) => Here().Count;
    public ulong GetLobbyMemberByIndex(ulong lobby, int index) { var l = Here(); return index >= 0 && index < l.Count ? l[index] : 0; }
    public ulong RequestLobbyList(string version, string code) => 0;
    public ulong GetLobbyByIndex(int index) => 0;
    public bool InviteUserToLobby(ulong lobby, ulong invitee) => false;
    public void SetPresence(string key, string value) { }
    public IReadOnlyList<LobbyFriend> Friends() => Array.Empty<LobbyFriend>();
}

// Which friend sits in which slot (1-3) through a session (2026-12-22). One who stays keeps theirs; one who leaves leaves
// a hole, and the next to come takes the first; nobody else's data has to be let go. "first" (a guest's host) has slot 1
// for itself, also while it isn't in the list yet.
internal static class SlotMap
{
    internal static ulong[] Assign(ulong[] now, IReadOnlyList<ulong> members, ulong first, out List<int> changed)
    {
        var next = new ulong[now.Length];
        var want = new List<ulong>();
        foreach (var m in members) if (m != 0 && !want.Contains(m)) want.Add(m);
        for (int i = 1; i < now.Length; i++)
            if (now[i] != 0 && want.Contains(now[i]) && (first == 0 || (i == 1) == (now[i] == first)) && Array.IndexOf(next, now[i]) < 0) next[i] = now[i];
        foreach (var m in want)
        {
            if (Array.IndexOf(next, m, 1) >= 1) continue;
            for (int i = 1; i < next.Length; i++)
                if (next[i] == 0 && (first == 0 || (i == 1) == (m == first))) { next[i] = m; break; }
        }
        changed = new List<int>();
        for (int i = 1; i < now.Length; i++) if (next[i] != now[i]) changed.Add(i);
        return next;
    }
}

// Split screen's helper (split-screen.ps1, in reframework/village-coop; not on Linux): makes and runs player 2's game beside this one.
// Hidden, one at a time; it ends with this game.
internal static class SplitHelper
{
    static Process s_p;
    static string Script(string gameDir) => Path.Combine(gameDir, "reframework", "village-coop", "split-screen.ps1");
    public static bool There(string gameDir) { try { return File.Exists(Script(gameDir)); } catch (Exception) { return false; } }
    public static string Start(string gameDir, int pid)
    {
        if (!There(gameDir)) return "split: no helper";
        try
        {
            if (s_p != null && !s_p.HasExited) return "split: helper runs already";
            var i = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "WindowsPowerShell", "v1.0", "powershell.exe")) { UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = gameDir };
            foreach (var a in new[] { "-NoProfile", "-ExecutionPolicy", "Bypass", "-STA", "-File", Script(gameDir), "-Do", "serve", "-GameDir", gameDir, "-GamePid", pid.ToString(CultureInfo.InvariantCulture) })
                i.ArgumentList.Add(a);
            s_p = Process.Start(i);
            return "split: helper started";
        }
        catch (Exception e) { return "split: helper: " + e.GetType().Name; }
    }
}

// The game's own window: is it the one in front, where it is, and back to a place it had (split screen: player 1's game goes to half the screen and
// back; coop8_split.lua keeps the place). Nothing here ever brings it to the front.
internal static class OwnWindow
{
    [StructLayout(LayoutKind.Sequential)] struct Rect { public int L, T, R, B; }
    delegate bool EnumProc(IntPtr w, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr w);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr w);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr w, out Rect r);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] static extern IntPtr GetLong(IntPtr w, int i);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] static extern IntPtr SetLong(IntPtr w, int i, IntPtr v);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr w, IntPtr after, int x, int y, int cx, int cy, uint flags);
    static IntPtr s_w;
    static IntPtr Find()
    {
        if (s_w != IntPtr.Zero && IsWindow(s_w)) return s_w;
        long best = 0; uint me = (uint)Environment.ProcessId; IntPtr found = IntPtr.Zero;
        EnumWindows((w, _p) =>
        {
            GetWindowThreadProcessId(w, out uint pid);
            if (pid == me && IsWindowVisible(w) && GetWindowRect(w, out var r))
            {
                long a = (long)(r.R - r.L) * (r.B - r.T);
                if (a > best) { best = a; found = w; }
            }
            return true;
        }, IntPtr.Zero);
        return s_w = found;
    }
    public static bool InFront()
    {
        try { var w = Find(); return w != IntPtr.Zero && GetForegroundWindow() == w; } catch (Exception) { return false; }
    }
    public static string Text()
    {
        try
        {
            var w = Find();
            if (w == IntPtr.Zero || !GetWindowRect(w, out var r)) return "-";
            return string.Join(",", r.L, r.T, r.R - r.L, r.B - r.T, GetLong(w, -16).ToInt64() & 0xFFFFFFFFL);
        }
        catch (Exception) { return "-"; }
    }
    internal static bool Parse(string text, out int[] p, out long style)
    {
        p = new int[4]; style = 0;
        var t = text.Trim().Split(',');
        if (t.Length != 5 || !long.TryParse(t[4], NumberStyles.None, CultureInfo.InvariantCulture, out style) || style > 0xFFFFFFFFL) return false;
        for (int i = 0; i < 4; i++) if (!int.TryParse(t[i], NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out p[i]) || Math.Abs((long)p[i]) > 32767) return false;
        return p[2] >= 200 && p[3] >= 150;
    }
    public static string Put(string text)
    {
        if (!Parse(text, out var p, out long style)) return "window: no place";
        try
        {
            var w = Find();
            if (w == IntPtr.Zero) return "window: none";
            SetLong(w, -16, (IntPtr)style);
            // (not activated, order kept, the frame drawn anew, and never waiting for the game's own thread)
            return SetWindowPos(w, IntPtr.Zero, p[0], p[1], p[2], p[3], 0x4000 | 0x10 | 0x4 | 0x200 | 0x20) ? "window: put back" : "window: refused";
        }
        catch (Exception e) { return "window: " + e.GetType().Name; }
    }
}

// The second player on this PC (docs/superpowers/specs/2026-12-26-split-in-lobby-design.md): player 1's game changes from its Steam session to one
// inside the PC and back. Only while nobody online is in it; back again, it hosts as it did before.
internal sealed class SplitSwitch
{
    readonly CoopSession _online;
    readonly Func<CoopSession> _open;
    string _type;
    public SplitSwitch(CoopSession online, Func<CoopSession> open) { _online = Session = online; _open = open; }
    public CoopSession Session { get; private set; }
    public bool On => Session != _online;
    public string TurnOn()
    {
        if (On) return "split: already on";
        if (!_online.Alone) return "split: not while friends online are in the session";
        CoopSession local;
        try { local = _open(); }
        catch (System.Net.Sockets.SocketException) { return "split: port in use"; }
        _type = _online.Active ? _online.Type : null;
        _online.Leave(null);
        Session = local;
        return "split: on";
    }
    public string TurnOff()
    {
        if (!On) return "split: already off";
        Session = _online;
        if (_type != null) _online.Command("host " + _type);
        return "split: off";
    }
}

// One session at a time. Everything runs on CoopNet's IO thread (commands and Tick).
internal sealed class CoopSession
{
    // Players in a session (docs/superpowers/specs/2026-12-22-four-players-design.md): CoopNet has room for 4 (MaxSlots
    // friends). CoopNet.Version keeps v0.80's games, which link to the owner alone, out of these sessions.
    internal static int MaxMembers = 4;
    int Max => _local ? 2 : MaxMembers;
    const double Timeout = 15;                 // s for Steam to answer a call
    const double MembersEvery = 1.0;           // s between reads of the member list
    const double OrphanFor = 120;              // s to watch a call we gave up on (its lobby is left if it comes)
    const double LostAfter = 5;                // s without our own place in the lobby: the session is over
    const int CbLobbyEnter = 504, CbLobbyMatchList = 510, CbLobbyCreated = 513;   // Steam callback ids
    // = Steam lobby types 0 / 1 / 2 / 3. "code" (2026-12-26): Steam's invisible lobby, found by searches only. It says coop8 = "code", not
    // "1", so no plain search finds it (nor an older version's): only one for its four digits, which the host gives to whom they like.
    static readonly string[] TypeNames = { "invite", "friends", "public", "code" };
    static bool IsCode(string s) => s != null && s.Length == 4 && int.TryParse(s, NumberStyles.None, CultureInfo.InvariantCulture, out int n) && n >= 1000;
    static readonly CultureInfo Inv = CultureInfo.InvariantCulture;

    readonly ILobbySteam _s;
    readonly string _ver;
    readonly Func<double> _now;
    string _state = "none", _type = "-", _error = "-", _code = "-", _findCode;
    ulong _lobby, _owner;
    readonly List<ulong> _others = new List<ulong>();      // the lobby's members but us
    int _members;
    ulong _call;
    bool _callIsCreate;
    double _callAt, _membersAt = -1000, _goneSince = -1;
    readonly List<(ulong call, int cb, double at)> _orphans = new List<(ulong, int, double)>();
    readonly List<ulong> _invited = new List<ulong>();
    string _mode = "-", _chapter = "-";
    ulong _findCall;
    double _findAt;
    string _find = "none";
    long _findTime;
    int _findRaw;
    readonly List<(ulong lobby, string row)> _found = new List<(ulong, string)>();
    // The co-op lobby (2026-12-21): each game's own character, view, ready and difficulty as Steam lobby member data
    // ("session me <key> <value>"), kept here and set again on entering a lobby; every member's read each MembersEvery.
    static readonly string[] MeKeys = { "look", "view", "ready", "diff", "ver" };
    readonly bool _local;                      // split screen: the session is simply there, for as long as both games run ("pads": whose controller; "scr": where a game stands and what the screen shows)
    readonly Dictionary<string, string> _me = new Dictionary<string, string>();
    string _hostChapter = "-";        // the lobby's "chapter": where its host plays ("-": at the menu)
    string _place = "-";              // the lobby's "place", its host's word: the picture and chapter they play, or played last
    string _game = "-";               // the lobby's "game", its host's word: "story", "rose", "merc <stage>"
    readonly List<string> _memberRows = new List<string>();

    public int Changes { get; private set; }        // grows whenever StateText() changes
    public int FindChanges { get; private set; }    // grows whenever the found list changes

    public CoopSession(ILobbySteam steam, string version, Func<double> clock) { _s = steam; _ver = version; _now = clock; _local = steam is LocalLobby; }

    public string State => _state;
    public string Type => _type;
    public bool Alone => _state != "joining" && _state != "joined" && _others.Count == 0;      // nobody else's session, nobody in ours
    public bool Active => _state == "creating" || _state == "hosting" || _state == "joining" || _state == "joined";
    // whom CoopNet links to: a host every member; a guest the owner, and the other guests when more than two may play
    public IReadOnlyList<ulong> LinkPeers
    {
        get
        {
            var l = new List<ulong>();
            if (_state == "joined" && _owner != 0) l.Add(_owner);
            if (_state == "hosting" || (_state == "joined" && Max > 2))
                foreach (var m in _others) if (!l.Contains(m) && l.Count < Max - 1) l.Add(m);
            return l;
        }
    }
    public ulong LinkFirst => _state == "joined" ? _owner : 0;      // who must be friend 1 (SlotMap)
    public ulong LinkPeer { get { var l = LinkPeers; return l.Count > 0 ? l[0] : 0; } }      // the one the state file names

    // A lobby's Steam id: universe 1 (public), account type 8 (chat).
    public static bool IsLobbyId(ulong id) => (id >> 56) == 1 && ((id >> 52) & 0xF) == 8;
    static string Clean(string s)
    {
        s = (s ?? "").Replace('\t', ' ').Replace('\r', ' ').Replace('\n', ' ').Trim();
        return s == "" ? "-" : s;
    }
    static long UnixNow() => DateTimeOffset.UtcNow.ToUnixTimeSeconds();
    // Text another player wrote (a public lobby's data, a friend's presence or name): printable only, no invisible or
    // direction marks, and short (final review 2026-11-29: a stranger's lobby could carry kilobytes or fake a name).
    internal static string Short(string s, int max)
    {
        var sb = new StringBuilder();
        foreach (char ch in s ?? "")
        {
            if (ch < 0x20 || ch == 0x7F || (ch >= 0x200B && ch <= 0x200F) || (ch >= 0x202A && ch <= 0x202E)
                || (ch >= 0x2066 && ch <= 0x2069) || ch == 0x2028 || ch == 0x2029 || ch == 0xFEFF) continue;
            if (ch == '<' || ch == '>') continue;      // the game's text takes <tags> (audit 2026-12-18: a name could carry them)
            if (sb.Length >= max) break;
            sb.Append(ch);
        }
        if (sb.Length > 0 && char.IsHighSurrogate(sb[sb.Length - 1])) sb.Length--;
        var t = sb.ToString().Trim();
        return t == "" ? "-" : t;
    }
    static string ModeText(string s) => s == "fps" || s == "tps" ? s : "-";
    static string IdText(string s) => ulong.TryParse(s, NumberStyles.None, Inv, out var id) && id != 0 ? id.ToString(Inv) : "-";

    // "host public", "leave", "find", "join <lobby>", "invite <SteamID64>", "data chapter|mode <value...>"
    public string Command(string args)
    {
        var a = (args ?? "").Trim();
        int sp = a.IndexOf(' ');
        string verb = sp < 0 ? a : a.Substring(0, sp), rest = sp < 0 ? "" : a.Substring(sp + 1).Trim();
        if (_local && verb != "data" && verb != "me") return "session: split screen, not '" + verb + "'";
        switch (verb)
        {
            case "host": return Host(rest);
            case "leave": End("none", null); return "session: left";
            case "find": return Find(rest);
            case "join": return Join(rest);
            case "invite": return Invite(rest);
            case "data": return Data(rest);
            case "me": return Me(rest);
            default: return "session: unknown command '" + a + "'";
        }
    }

    // "me look rose": our own member data, at once when in a lobby, and again on every lobby entered
    string Me(string rest)
    {
        int sp = rest.IndexOf(' ');
        string key = sp < 0 ? rest : rest.Substring(0, sp), val = sp < 0 ? "" : rest.Substring(sp + 1).Trim();
        if ((Array.IndexOf(MeKeys, key) < 0 && !(_local && (key == "pads" || key == "scr"))) || val == "") return "session: me look|view|ready|diff|ver <value>";
        val = Short(val, 24);
        _me[key] = val;
        if ((_state == "hosting" || _state == "joined") && _lobby != 0) _s.SetLobbyMemberData(_lobby, key, val);
        return "session: me " + key + " " + val;
    }
    void ApplyMe() { foreach (var kv in _me) _s.SetLobbyMemberData(_lobby, kv.Key, kv.Value); }

    string Host(string type)
    {
        int t = Array.IndexOf(TypeNames, type);
        if (t < 0) return "session: host public|friends|invite|code";
        if (Active) End("none", null);
        if (!_s.Ready) { End("failed", "Steam isn't running"); return "session: " + _error; }
        ulong call = _s.CreateLobby(t, Max);
        if (call == 0) { End("failed", "Steam said no"); return "session: " + _error; }
        _state = "creating"; _type = TypeNames[t]; _error = "-";
        _call = call; _callIsCreate = true; _callAt = _now();
        Changes++;
        return "session: opening a session (" + _type + ")";
    }

    string Join(string arg)
    {
        if (!ulong.TryParse(arg, NumberStyles.None, Inv, out var lobby) || !IsLobbyId(lobby))
        {
            if (Active) return "session: not a session (" + Short(arg, 24) + "); the current one stays";
            End("failed", "not a session");
            return "session: " + _error;
        }
        if (Active) End("none", null);
        if (!_s.Ready) { End("failed", "Steam isn't running"); return "session: " + _error; }
        ulong call = _s.JoinLobby(lobby);
        if (call == 0) { End("failed", "Steam said no"); return "session: " + _error; }
        _state = "joining"; _type = "-"; _error = "-";
        _lobby = lobby; _owner = 0; _others.Clear(); _members = 0;
        _call = call; _callIsCreate = false; _callAt = _now();
        Changes++;
        return "session: joining " + lobby.ToString(Inv);
    }

    // "find": friends' and public sessions; "find 4821": the one with that code
    string Find(string code)
    {
        if (code != "" && !IsCode(code)) return "session: find [four digits]";
        _findCode = code == "" ? null : code;
        _found.Clear(); _findRaw = 0; _findTime = UnixNow();
        _findCall = _s.Ready ? _s.RequestLobbyList(_ver, _findCode) : 0;
        _find = _findCall != 0 ? "searching" : "failed";
        _findAt = _now();
        FindChanges++;
        return "session: " + (_find == "searching" ? "searching" : "can't search (Steam isn't running)");
    }

    string Invite(string arg)
    {
        if (_state != "hosting") return "session: not hosting";
        if (!ulong.TryParse(arg, NumberStyles.None, Inv, out var who) || who == 0) return "session: invite <SteamID64>";
        _s.InviteUserToLobby(_lobby, who);
        if (!_invited.Contains(who)) _invited.Add(who);
        _s.SetPresence("coop_re8_to", string.Join(",", _invited.ConvertAll(x => x.ToString(Inv))));
        return "session: invited " + who.ToString(Inv);
    }

    string Data(string rest)
    {
        int sp = rest.IndexOf(' ');
        string key = sp < 0 ? rest : rest.Substring(0, sp), val = Clean(sp < 0 ? "" : rest.Substring(sp + 1));
        if (key == "chapter") _chapter = val;
        else if (key == "mode") _mode = val;
        else if (key == "game" || key == "place") val = Short(val, 24);
        else return "session: data chapter|mode|game|place <value>";
        if (_state == "hosting") { _s.SetLobbyData(_lobby, key, val); Presence(); }
        return "session: " + key + " " + val;
    }

    void Presence() =>
        _s.SetPresence("coop_re8_lobby", $"{_lobby.ToString(Inv)} {_type} {Math.Max(1, _members)} {_mode} {_chapter}");

    // Leaves whatever session there is; state "none" (you left, the host left) or "failed" (with why).
    void End(string state, string error)
    {
        if (_call != 0) _orphans.Add((_call, _callIsCreate ? CbLobbyCreated : CbLobbyEnter, _now()));
        _call = 0;
        if ((_state == "hosting" || _state == "joined") && _lobby != 0) _s.LeaveLobby(_lobby);
        if (_state == "hosting" || _state == "creating") { _s.SetPresence("coop_re8_lobby", ""); _s.SetPresence("coop_re8_to", ""); }
        _invited.Clear();
        _lobby = _owner = 0;
        _others.Clear();
        _members = 0;
        _memberRows.Clear();
        _me.Remove("ready");          // (it belongs to that session: put on again at the next one's entry, its host saw us ready)
        _hostChapter = _game = _place = "-";
        _goneSince = -1;
        _code = "-";
        _state = state; _type = "-"; _error = error ?? "-";
        Changes++;
    }
    public void Leave(string error) => End("none", error);

    // Split screen: player 1 has the session, player 2 is on the way in until player 1's game is there
    void StartLocal()
    {
        _type = "local"; _error = "-"; _callAt = _now();
        _callIsCreate = ((LocalLobby)_s).Player == 1;
        _state = _callIsCreate ? "creating" : "joining";
        _call = _callIsCreate ? _s.CreateLobby(0, Max) : _s.JoinLobby(LocalLobby.Id);
        Changes++;
    }

    public void Tick()
    {
        double now = _now();
        if (_local && !Active) StartLocal();
        for (int i = _orphans.Count - 1; i >= 0; i--)
        {
            var o = _orphans[i];
            if (_s.TryCallResult(o.call, o.cb, o.cb == CbLobbyCreated ? 16 : 24, out bool of, out byte[] od))
            {
                _orphans.RemoveAt(i);
                ulong got = 0;
                if (!of && od != null && o.cb == CbLobbyCreated && BitConverter.ToInt32(od, 0) == 1) got = BitConverter.ToUInt64(od, 8);
                if (!of && od != null && o.cb == CbLobbyEnter && BitConverter.ToUInt32(od, 16) == 1) got = BitConverter.ToUInt64(od, 0);
                if (got != 0 && got != _lobby) _s.LeaveLobby(got);
            }
            else if (now - o.at > OrphanFor) _orphans.RemoveAt(i);
        }
        if (_call != 0)
        {
            bool create = _callIsCreate;
            if (_s.TryCallResult(_call, create ? CbLobbyCreated : CbLobbyEnter, create ? 16 : 24, out bool failed, out byte[] data))
            {
                _call = 0;
                if (create) Created(failed, data); else Entered(failed, data);
            }
            else if (!_local && (now - _callAt > Timeout || now < _callAt)) End("failed", "no answer from Steam");
        }
        if (_findCall != 0)
        {
            if (_s.TryCallResult(_findCall, CbLobbyMatchList, 4, out bool ff, out byte[] fd))
            {
                _findCall = 0;
                if (ff || fd == null || fd.Length < 4) _find = "failed";
                else { Found((int)BitConverter.ToUInt32(fd, 0)); _find = "done"; }
                _findTime = UnixNow();
                FindChanges++;
            }
            else if (now - _findAt > Timeout || now < _findAt) { _findCall = 0; _find = "failed"; FindChanges++; }
        }
        if ((_state == "hosting" || _state == "joined") && (now - _membersAt >= (_local ? 0.2 : MembersEvery) || now < _membersAt))
        {
            _membersAt = now;
            ReadMembers();
        }
    }

    void Created(bool failed, byte[] data)
    {
        if (failed || data == null || data.Length < 16) { End("failed", "Steam couldn't open it"); return; }
        int result = BitConverter.ToInt32(data, 0);
        ulong lobby = BitConverter.ToUInt64(data, 8);
        if (result != 1 || lobby == 0) { End("failed", "Steam said no (" + result.ToString(Inv) + ")"); return; }
        _lobby = lobby; _owner = _s.SelfId; _others.Clear();
        if (_type == "code") { _code = new Random().Next(1000, 10000).ToString(Inv); _s.SetLobbyData(lobby, "code", _code); }
        _s.SetLobbyData(lobby, "coop8", _type == "code" ? "code" : "1");
        _s.SetLobbyData(lobby, "ver", _ver);
        _s.SetLobbyData(lobby, "host", Clean(_s.SelfName));
        _s.SetLobbyData(lobby, "hostid", _s.SelfId.ToString(Inv));
        _s.SetLobbyData(lobby, "type", _type);
        _s.SetLobbyData(lobby, "chapter", _chapter);
        _s.SetLobbyData(lobby, "mode", _mode);
        _state = "hosting";
        ApplyMe();
        _s.SetPresence("coop_re8_to", "");
        _membersAt = _now();
        ReadMembers();
        Presence();
        Changes++;
    }

    void Entered(bool failed, byte[] data)
    {
        if (failed || data == null || data.Length < 20) { End("failed", "couldn't join"); return; }
        ulong lobby = BitConverter.ToUInt64(data, 0);
        uint resp = BitConverter.ToUInt32(data, 16);
        if (resp != 1)
        {
            End("failed", resp == 2 ? "the session is gone" : resp == 3 ? "not allowed (invite only?)" : resp == 4 ? "the session is full"
                : "couldn't join (" + resp.ToString(Inv) + ")");
            return;
        }
        if (lobby != 0) _lobby = lobby;
        string coop = _s.GetLobbyData(_lobby, "coop8");
        if ((coop != "1" && coop != "code") || _s.GetLobbyData(_lobby, "ver") != _ver)
        {
            _s.LeaveLobby(_lobby);
            _lobby = 0;
            End("failed", "another version of the mod");
            return;
        }
        _owner = _s.GetLobbyOwner(_lobby);
        var t = _s.GetLobbyData(_lobby, "type");
        _type = _local ? "local" : Array.IndexOf(TypeNames, t) >= 0 ? t : "-";
        var code = _s.GetLobbyData(_lobby, "code");
        _code = _type == "code" && IsCode(code) ? code : "-";
        _state = "joined";
        ApplyMe();
        _membersAt = _now();
        ReadMembers();
        Changes++;
    }

    void ReadMembers()
    {
        int n = _s.GetNumLobbyMembers(_lobby);
        var list = new List<ulong>();
        for (int i = 0; i < n; i++) { ulong m = _s.GetLobbyMemberByIndex(_lobby, i); if (m != 0) list.Add(m); }
        // our own place in the lobby lost (Steam dropped us, the Steam client restarted): the list reads empty or
        // without us. After LostAfter s the session is over (final review 2026-11-29: it stayed "joined" for good).
        if (n <= 0 || !list.Contains(_s.SelfId))
        {
            double now = _now();
            if (_goneSince < 0 || now < _goneSince) _goneSince = now;
            else if (now - _goneSince >= LostAfter) End("none", "lost the session (Steam)");
            return;
        }
        _goneSince = -1;
        if (_state == "joined")
        {
            ulong owner = _s.GetLobbyOwner(_lobby);
            // the host left (Steam hands the lobby to the one left, us) or quit
            if (owner == _s.SelfId || !list.Contains(_owner)) { End("none", _local ? null : "the host left"); if (_local) StartLocal(); return; }
        }
        var others = list.FindAll(m => m != _s.SelfId);
        bool sameOthers = others.Count == _others.Count && others.TrueForAll(m => _others.Contains(m));
        bool rowsChanged = ReadMemberRows(list);
        string ch = Short(_s.GetLobbyData(_lobby, "chapter"), 24);        // where the host plays ("-": at the menu)
        if (ch != _hostChapter) { _hostChapter = ch; rowsChanged = true; }
        string game = Short(_s.GetLobbyData(_lobby, "game"), 24);
        if (game != _game) { _game = game; rowsChanged = true; }
        string place = Short(_s.GetLobbyData(_lobby, "place"), 24);
        if (place != _place) { _place = place; rowsChanged = true; }
        if (n == _members && sameOthers) { if (rowsChanged) Changes++; return; }
        _members = n; _others.Clear(); _others.AddRange(others);
        if (_state == "hosting") Presence();
        Changes++;
    }

    // "<id>\t<name>\t<host 0|1>\t<look>\t<view>\t<ready>\t<diff>" per member, in lobby order; true when any changed
    bool ReadMemberRows(List<ulong> list)
    {
        ulong owner = _state == "hosting" ? _s.SelfId : _owner;
        var rows = new List<string>();
        foreach (var m in list)
        {
            string name = m == _s.SelfId ? _s.SelfName : _s.PersonaName(m);
            string Val(string k) => Short(_s.GetLobbyMemberData(_lobby, m, k), 24);
            rows.Add($"{m.ToString(Inv)}\t{Short(name, 32)}\t{(m == owner ? 1 : 0)}\t{Val("look")}\t{Val("view")}\t{Val("ready")}\t{Val("diff")}" + (_local ? "\t" + Val("pads") + "\t" + Val("scr") : ""));
        }
        bool same = rows.Count == _memberRows.Count;
        for (int i = 0; same && i < rows.Count; i++) same = rows[i] == _memberRows[i];
        if (same) return false;
        _memberRows.Clear(); _memberRows.AddRange(rows);
        return true;
    }

    void Found(int count)
    {
        _findRaw = count;
        _found.Clear();
        string self = _s.SelfId.ToString(Inv);
        for (int i = 0; i < count; i++)
        {
            ulong l = _s.GetLobbyByIndex(i);
            if (l == 0 || l == _lobby) continue;
            if (_findCode != null && _s.GetLobbyData(l, "code") != _findCode) continue;
            if (_s.GetLobbyData(l, "coop8") != (_findCode == null ? "1" : "code") || _s.GetLobbyData(l, "ver") != _ver) continue;
            string host = _s.GetLobbyData(l, "hostid");
            if (host == self) continue;                               // our own (two copies on one Steam account)
            _found.Add((l, $"{l.ToString(Inv)}\t{(_findCode == null ? "public" : "code")}\t{IdText(host)}\t{Math.Max(1, Math.Min(Max, _s.GetNumLobbyMembers(l)))}/{Max}\t" +
                $"{ModeText(_s.GetLobbyData(l, "mode"))}\t{Short(_s.GetLobbyData(l, "chapter"), 24)}\t{Short(_s.GetLobbyData(l, "host"), 32)}\n"));
        }
    }

    // "<lobby> <type> <members> <mode> <chapter...>" (a friend's coop_re8_lobby presence)
    bool TryParsePresence(string s, out ulong lobby, out string type, out string members, out string mode, out string chapter)
    {
        lobby = 0; type = "-"; members = "1"; mode = "-"; chapter = "-";
        var p = (s ?? "").Split(new[] { ' ' }, 5, StringSplitOptions.RemoveEmptyEntries);
        if (p.Length < 2 || !ulong.TryParse(p[0], NumberStyles.None, Inv, out lobby) || !IsLobbyId(lobby)) return false;
        if (Array.IndexOf(TypeNames, p[1]) < 0) return false;
        type = p[1];
        if (p.Length > 2 && int.TryParse(p[2], NumberStyles.None, Inv, out int m)) members = Math.Max(1, Math.Min(Max, m)).ToString(Inv);
        if (p.Length > 3) mode = ModeText(p[3]);
        if (p.Length > 4) chapter = Short(p[4], 24);
        return true;
    }

    public string StateText()
    {
        string ownerName = _owner == 0 ? "-" : _owner == _s.SelfId ? _s.SelfName : _s.PersonaName(_owner);
        ulong peer = LinkPeer;
        string peerName = peer == 0 ? "-" : _s.PersonaName(peer);
        return $"state={_state}\ntype={_type}\ncode={_code}\nlobby={(_lobby == 0 ? "-" : _lobby.ToString(Inv))}\n" +
               $"owner={(_owner == 0 ? "-" : _owner.ToString(Inv))}\nownerName={Short(ownerName, 32)}\n" +
               $"peer={(peer == 0 ? "-" : peer.ToString(Inv))}\npeerName={Short(peerName, 32)}\nmembers={_members.ToString(Inv)}\nmax={Max.ToString(Inv)}\nerror={Clean(_error)}\n" +
               $"chapter={_hostChapter}\ngame={_game}\nplace={_place}\nself={_s.SelfId.ToString(Inv)}\n" + MemberLines();
    }
    string MemberLines()
    {
        var sb = new StringBuilder();
        for (int i = 0; i < _memberRows.Count; i++) sb.Append("member").Append((i + 1).ToString(Inv)).Append('=').Append(_memberRows[i]).Append('\n');
        return sb.ToString();
    }

    // Friends' sessions first (from their presence; Invite only ones and ones with a code only through "Invites"), then public ones.
    public string SessionsText()
    {
        var sb = new StringBuilder();
        sb.Append($"find={_find} {_findTime.ToString(Inv)} raw={_findRaw.ToString(Inv)}\n");
        if (_find == "none" || _find == "failed") return sb.ToString();
        var listed = new HashSet<ulong>();
        if (_findCode == null) foreach (var f in _s.Friends())
        {
            if (f.Version != _ver || !TryParsePresence(f.Lobby, out ulong l, out string type, out string members, out string mode, out string chapter)) continue;
            if (type == "invite" || type == "code" || l == _lobby || !listed.Add(l)) continue;
            sb.Append($"{l.ToString(Inv)}\tfriend\t{f.Id.ToString(Inv)}\t{members}/{Max}\t{mode}\t{chapter}\t{Short(f.Name, 32)}\n");
        }
        foreach (var row in _found) if (listed.Add(row.lobby)) sb.Append(row.row);
        return sb.ToString();
    }

    public string InvitesText()
    {
        var sb = new StringBuilder();
        foreach (var f in _s.Friends())
        {
            if (!f.InvitesMe || f.Version != _ver) continue;
            // (no "out _" discards: REFramework's game types include a namespace "_", CS0118 in game)
            if (!TryParsePresence(f.Lobby, out ulong l, out string type, out string members, out string mode, out string chapter) || l == _lobby) continue;
            sb.Append($"{l.ToString(Inv)}\t{f.Id.ToString(Inv)}\t{mode}\t{chapter}\t{Short(f.Name, 32)}\n");
        }
        return sb.ToString();
    }
}
