// Program.cs (dev/cstest only, not shipped): tests for CoopNet.cs's Steam lobby sessions (CoopSession) against a fake
// Steam. Run: dotnet run --project dev/cstest. One PASS / FAIL line per test; exit code 1 if any failed.
using System;
using System.Collections.Generic;
using System.Linq;

class FakeSteam : ILobbySteam
{
    public bool Ready { get; set; } = true;
    public ulong SelfId { get; set; } = 76561198000000001UL;
    public string SelfName { get; set; } = "Me";
    ulong _nextCall = 1000;
    public readonly Dictionary<ulong, (int cb, bool failed, byte[] data)> Done = new Dictionary<ulong, (int, bool, byte[])>();
    public readonly List<string> Calls = new List<string>();
    public (int type, int max, ulong call)? Created;
    public ulong JoinCall, JoinedLobby, ListCall;
    public string ListVersion;
    public readonly List<ulong> Left = new List<ulong>();
    public readonly Dictionary<ulong, Dictionary<string, string>> Data = new Dictionary<ulong, Dictionary<string, string>>();
    public readonly Dictionary<ulong, List<ulong>> Members = new Dictionary<ulong, List<ulong>>();
    public readonly Dictionary<ulong, ulong> Owners = new Dictionary<ulong, ulong>();
    public readonly List<ulong> ListResult = new List<ulong>();
    public readonly Dictionary<string, string> Presence = new Dictionary<string, string>();
    public List<LobbyFriend> FriendList = new List<LobbyFriend>();
    public readonly List<(ulong lobby, ulong who)> Invites = new List<(ulong, ulong)>();
    public readonly Dictionary<ulong, string> Names = new Dictionary<ulong, string>();

    public ulong CreateLobby(int type, int max) { var c = _nextCall++; Created = (type, max, c); Calls.Add($"create {type} {max}"); return c; }
    public ulong JoinLobby(ulong lobby) { var c = _nextCall++; JoinCall = c; JoinedLobby = lobby; Calls.Add($"join {lobby}"); return c; }
    public void LeaveLobby(ulong lobby) { Left.Add(lobby); Calls.Add($"leave {lobby}"); }
    public ulong RequestLobbyList(string version) { ListVersion = version; ListCall = _nextCall++; Calls.Add("list " + version); return ListCall; }
    public ulong GetLobbyByIndex(int i) => i < ListResult.Count ? ListResult[i] : 0;
    public string GetLobbyData(ulong lobby, string key) => Data.TryGetValue(lobby, out var d) && d.TryGetValue(key, out var v) ? v : "";
    public bool SetLobbyData(ulong lobby, string key, string value)
    {
        if (!Data.ContainsKey(lobby)) Data[lobby] = new Dictionary<string, string>();
        Data[lobby][key] = value;
        return true;
    }
    public ulong GetLobbyOwner(ulong lobby) => Owners.TryGetValue(lobby, out var o) ? o : 0;
    public int GetNumLobbyMembers(ulong lobby) => Members.TryGetValue(lobby, out var m) ? m.Count : 0;
    public ulong GetLobbyMemberByIndex(ulong lobby, int i) => Members.TryGetValue(lobby, out var m) && i < m.Count ? m[i] : 0;
    public bool InviteUserToLobby(ulong lobby, ulong who) { Invites.Add((lobby, who)); return true; }
    public bool TryCallResult(ulong call, int callbackId, int size, out bool failed, out byte[] data)
    {
        failed = false; data = null;
        if (!Done.TryGetValue(call, out var d)) return false;
        failed = d.failed || d.cb != callbackId;
        data = d.data;
        return true;
    }
    public void SetPresence(string key, string value) => Presence[key] = value;
    public IReadOnlyList<LobbyFriend> Friends() => FriendList;
    public string PersonaName(ulong id) => Names.TryGetValue(id, out var n) ? n : "";

    // Steam's answers
    public void AnswerCreated(int result, ulong lobby)
    {
        var b = new byte[16];
        BitConverter.GetBytes(result).CopyTo(b, 0);
        BitConverter.GetBytes(lobby).CopyTo(b, 8);
        Done[Created.Value.call] = (513, false, b);
        if (result == 1) { Members[lobby] = new List<ulong> { SelfId }; Owners[lobby] = SelfId; }
    }
    public void AnswerEnter(ulong lobby, uint resp)
    {
        var b = new byte[24];
        BitConverter.GetBytes(lobby).CopyTo(b, 0);
        BitConverter.GetBytes(resp).CopyTo(b, 16);
        Done[JoinCall] = (504, false, b);
    }
    public void AnswerList(int count) => Done[ListCall] = (510, false, BitConverter.GetBytes((uint)count));
}

static class Tests
{
    const ulong LobbyBase = 0x0186000000000000UL;           // universe 1, account type 8 (chat): a lobby
    const ulong L1 = LobbyBase + 12345, L2 = LobbyBase + 777, L3 = LobbyBase + 888, L4 = LobbyBase + 999,
        L5 = LobbyBase + 555, L6 = LobbyBase + 666;
    const ulong Pal = 76561198000000002UL, Stranger = 76561198000000003UL, Old = 76561198000000004UL,
        Shy = 76561198000000005UL, Idle = 76561198000000006UL;
    static double s_now;
    static int s_failed;

    static (FakeSteam f, CoopSession s) Make()
    {
        s_now = 100;
        var f = new FakeSteam();
        f.Names[f.SelfId] = "Me"; f.Names[Pal] = "Pal"; f.Names[Stranger] = "Stranger";
        return (f, new CoopSession(f, "0.80", () => s_now));
    }
    static Dictionary<string, string> Kv(string text) =>
        text.Split('\n', StringSplitOptions.RemoveEmptyEntries).Select(l => l.Split('=', 2)).Where(p => p.Length == 2)
            .ToDictionary(p => p[0], p => p[1]);
    static string Get(Dictionary<string, string> d, string k) => d.TryGetValue(k, out var v) ? v : "(none)";
    static void Expect(List<string> bad, bool ok, string what) { if (!ok) bad.Add(what); }
    static void Hosting(FakeSteam f, CoopSession s, string type, ulong lobby)
    {
        s.Command("host " + type);
        f.AnswerCreated(1, lobby);
        s.Tick();
    }

    static void Run(string name, Func<List<string>> test)
    {
        List<string> bad;
        try { bad = test(); }
        catch (Exception e) { bad = new List<string> { "threw " + e.GetType().Name + ": " + e.Message }; }
        Console.WriteLine(bad.Count == 0 ? "PASS " + name : "FAIL " + name + ": " + string.Join("; ", bad));
        if (bad.Count > 0) s_failed++;
    }

    static int Main()
    {
        Run("host_public", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("data mode tps");
            s.Command("data chapter Chapter 2-1");
            s.Command("host public");
            Expect(bad, Get(Kv(s.StateText()), "state") == "creating", "state after host: " + Get(Kv(s.StateText()), "state"));
            Expect(bad, f.Created.HasValue && f.Created.Value.type == 2 && f.Created.Value.max == 2, "CreateLobby(public 2, 2 members)");
            f.AnswerCreated(1, L1);
            s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "hosting", "state " + Get(st, "state"));
            Expect(bad, Get(st, "type") == "public", "type " + Get(st, "type"));
            Expect(bad, Get(st, "lobby") == L1.ToString(), "lobby " + Get(st, "lobby"));
            Expect(bad, Get(st, "owner") == f.SelfId.ToString(), "owner " + Get(st, "owner"));
            Expect(bad, Get(st, "members") == "1", "members " + Get(st, "members"));
            foreach (var (k, v) in new[] { ("coop8", "1"), ("ver", "0.80"), ("host", "Me"), ("hostid", f.SelfId.ToString()),
                         ("chapter", "Chapter 2-1"), ("mode", "tps") })
                Expect(bad, f.GetLobbyData(L1, k) == v, $"lobby data {k}='{f.GetLobbyData(L1, k)}'");
            Expect(bad, f.Presence.GetValueOrDefault("coop_re8_lobby") == $"{L1} public 1 tps Chapter 2-1",
                "presence '" + f.Presence.GetValueOrDefault("coop_re8_lobby") + "'");
            Expect(bad, s.Active && s.LinkPeer == 0, "active with no link yet");
            return bad;
        });
        Run("host_links_member", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "invite", L1);
            Expect(bad, f.Created.Value.type == 0, "invite only = private lobby (0)");
            f.Members[L1].Add(Pal);
            s_now += 1.1; s.Tick();
            Expect(bad, s.LinkPeer == Pal, "linked to the member: " + s.LinkPeer);
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "peer") == Pal.ToString() && Get(st, "members") == "2", "peer/members " + Get(st, "peer") + "/" + Get(st, "members"));
            Expect(bad, f.Presence["coop_re8_lobby"].StartsWith($"{L1} invite 2 "), "presence members: " + f.Presence["coop_re8_lobby"]);
            f.Members[L1].Remove(Pal);
            s_now += 1.1; s.Tick();
            Expect(bad, s.LinkPeer == 0, "member left: link ends (" + s.LinkPeer + ")");
            Expect(bad, Get(Kv(s.StateText()), "state") == "hosting", "still hosting");
            return bad;
        });
        Run("host_fails", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("host friends");
            Expect(bad, f.Created.Value.type == 1, "friends only = lobby type 1");
            f.AnswerCreated(2, 0);
            s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "failed" && Get(st, "error") == "Steam said no (2)", "state/error " + Get(st, "state") + "/" + Get(st, "error"));
            Expect(bad, !s.Active, "not active");
            return bad;
        });
        Run("host_times_out", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("host public");
            s_now += 14; s.Tick();
            Expect(bad, Get(Kv(s.StateText()), "state") == "creating", "still creating at 14 s");
            s_now += 1.5; s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "failed" && Get(st, "error") == "no answer from Steam", "state/error " + Get(st, "state") + "/" + Get(st, "error"));
            f.AnswerCreated(1, L2);                     // the late answer: that lobby is left at once
            s_now += 1; s.Tick();
            Expect(bad, f.Left.Contains(L2), "a lobby made after giving up is left");
            Expect(bad, Get(Kv(s.StateText()), "state") == "failed", "still failed");
            return bad;
        });
        Run("join_links_owner", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("join " + L1);
            Expect(bad, Get(Kv(s.StateText()), "state") == "joining" && f.JoinedLobby == L1, "joining L1");
            f.Owners[L1] = Pal; f.Members[L1] = new List<ulong> { Pal, f.SelfId };
            f.SetLobbyData(L1, "coop8", "1"); f.SetLobbyData(L1, "ver", "0.80");
            f.AnswerEnter(L1, 1);
            s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "joined", "state " + Get(st, "state"));
            Expect(bad, Get(st, "owner") == Pal.ToString() && Get(st, "ownerName") == "Pal", "owner " + Get(st, "owner") + " " + Get(st, "ownerName"));
            Expect(bad, s.LinkPeer == Pal && s.Active, "linked to the owner");
            return bad;
        });
        Run("join_full", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("join " + L1);
            f.AnswerEnter(L1, 4);
            s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "failed" && Get(st, "error") == "the session is full", "state/error " + Get(st, "state") + "/" + Get(st, "error"));
            Expect(bad, !s.Active && s.LinkPeer == 0, "not active, no link");
            return bad;
        });
        Run("join_not_a_lobby", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("join 1");
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "failed" && Get(st, "error") == "not a session", "state/error " + Get(st, "state") + "/" + Get(st, "error"));
            Expect(bad, !f.Calls.Any(c => c.StartsWith("join")), "JoinLobby never called");
            return bad;
        });
        Run("join_other_version", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("join " + L1);
            f.Owners[L1] = Stranger; f.Members[L1] = new List<ulong> { Stranger, f.SelfId };
            f.SetLobbyData(L1, "coop8", "1"); f.SetLobbyData(L1, "ver", "0.70");
            f.AnswerEnter(L1, 1);
            s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "failed" && Get(st, "error") == "another version of the mod", "state/error " + Get(st, "state") + "/" + Get(st, "error"));
            Expect(bad, f.Left.Contains(L1) && s.LinkPeer == 0, "left, never linked");
            return bad;
        });
        Run("guest_host_left", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("join " + L1);
            f.Owners[L1] = Pal; f.Members[L1] = new List<ulong> { Pal, f.SelfId };
            f.SetLobbyData(L1, "coop8", "1"); f.SetLobbyData(L1, "ver", "0.80");
            f.AnswerEnter(L1, 1);
            s.Tick();
            f.Members[L1] = new List<ulong> { f.SelfId }; f.Owners[L1] = f.SelfId;      // Steam hands the lobby to us
            s_now += 1.1; s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "none" && Get(st, "error") == "the host left", "state/error " + Get(st, "state") + "/" + Get(st, "error"));
            Expect(bad, f.Left.Contains(L1), "the lobby is left");
            Expect(bad, !s.Active && s.LinkPeer == 0, "no link to anyone");
            return bad;
        });
        Run("leave_hosting", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "public", L1);
            s.Command("invite " + Pal);
            s.Command("leave");
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "none" && Get(st, "error") == "-", "state/error " + Get(st, "state") + "/" + Get(st, "error"));
            Expect(bad, f.Left.Contains(L1), "the lobby is left");
            Expect(bad, f.Presence.GetValueOrDefault("coop_re8_lobby") == "" && f.Presence.GetValueOrDefault("coop_re8_to") == "", "presence cleared");
            return bad;
        });
        Run("host_again_leaves_first", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "public", L1);
            s.Command("host invite");
            Expect(bad, f.Left.Contains(L1), "the old lobby is left first");
            Expect(bad, Get(Kv(s.StateText()), "state") == "creating", "creating the new one");
            return bad;
        });
        Run("find_lists", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            f.FriendList = new List<LobbyFriend> {
                new LobbyFriend(Pal, "Pal", "0.80", $"{L2} friends 1 fps Chapter 3", false),
                new LobbyFriend(Old, "Old", "0.70", $"{L3} public 1 tps Chapter 1", false),       // another version
                new LobbyFriend(Shy, "Shy", "0.80", $"{L4} invite 1 tps Chapter 1", false),       // invite only: not listed
                new LobbyFriend(Idle, "Idle", "0.80", "", false),                                  // no session
            };
            Hosting(f, s, "public", L1);
            s.Command("find");
            Expect(bad, f.ListVersion == "0.80", "searched for version " + f.ListVersion);
            Expect(bad, s.SessionsText().StartsWith("find=searching"), "searching first: " + s.SessionsText().Split('\n')[0]);
            foreach (var (l, host, ver) in new[] { (L5, Stranger, "0.80"), (L1, f.SelfId, "0.80"), (L6, Stranger, "0.70"), (L2, Pal, "0.80") })
            {
                f.ListResult.Add(l);
                f.SetLobbyData(l, "coop8", "1"); f.SetLobbyData(l, "ver", ver); f.SetLobbyData(l, "hostid", host.ToString());
                f.SetLobbyData(l, "host", f.PersonaName(host)); f.SetLobbyData(l, "mode", "tps"); f.SetLobbyData(l, "chapter", "Chapter 2-1");
                if (!f.Members.ContainsKey(l)) f.Members[l] = new List<ulong> { host };
            }
            f.AnswerList(4);
            s.Tick();
            var lines = s.SessionsText().Split('\n', StringSplitOptions.RemoveEmptyEntries);
            Expect(bad, lines[0].StartsWith("find=done ") && lines[0].EndsWith(" raw=4"), "first line " + lines[0]);
            var rows = lines.Skip(1).Select(l => l.Split('\t')).ToList();
            Expect(bad, rows.Count == 2, "2 sessions listed, got " + rows.Count + ": " + string.Join(" | ", lines.Skip(1)));
            if (rows.Count == 2)
            {
                Expect(bad, rows[0][0] == L2.ToString() && rows[0][1] == "friend" && rows[0][2] == Pal.ToString() && rows[0][5] == "Chapter 3" && rows[0][6] == "Pal",
                    "friend first: " + string.Join(",", rows[0]));
                Expect(bad, rows[1][0] == L5.ToString() && rows[1][1] == "public" && rows[1][4] == "tps" && rows[1][6] == "Stranger",
                    "then the public one: " + string.Join(",", rows[1]));
            }
            return bad;
        });
        Run("invite", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            var r = s.Command("invite " + Pal);
            Expect(bad, f.Invites.Count == 0, "no invite while not hosting (" + r + ")");
            Hosting(f, s, "invite", L1);
            s.Command("invite " + Pal);
            s.Command("invite " + Stranger);
            Expect(bad, f.Invites.Contains((L1, Pal)) && f.Invites.Contains((L1, Stranger)), "InviteUserToLobby for both");
            Expect(bad, f.Presence.GetValueOrDefault("coop_re8_to") == $"{Pal},{Stranger}", "coop_re8_to '" + f.Presence.GetValueOrDefault("coop_re8_to") + "'");
            return bad;
        });
        Run("data_chapter", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "friends", L1);
            s.Command("data chapter Chapter 4-1 Castle");
            s.Command("data mode fps");
            Expect(bad, f.GetLobbyData(L1, "chapter") == "Chapter 4-1 Castle" && f.GetLobbyData(L1, "mode") == "fps", "lobby data");
            Expect(bad, f.Presence["coop_re8_lobby"] == $"{L1} friends 1 fps Chapter 4-1 Castle", "presence " + f.Presence["coop_re8_lobby"]);
            return bad;
        });
        Run("invites_text", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            f.FriendList = new List<LobbyFriend> {
                new LobbyFriend(Pal, "Pal", "0.80", $"{L2} invite 1 tps Chapter 2-1", true),
                new LobbyFriend(Old, "Old", "0.70", $"{L3} invite 1 - -", true),              // another version
                new LobbyFriend(Shy, "Shy", "0.80", "", true),                                // invites us, no session
                new LobbyFriend(Idle, "Idle", "0.80", $"{L4} friends 1 fps Chapter 3", false), // a session, not inviting us
            };
            var lines = s.InvitesText().Split('\n', StringSplitOptions.RemoveEmptyEntries);
            Expect(bad, lines.Length == 1 && lines[0] == $"{L2}\t{Pal}\ttps\tChapter 2-1\tPal", "invites: " + string.Join(" | ", lines));
            return bad;
        });
        Run("not_ready", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            f.Ready = false;
            s.Command("host public");
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "failed" && Get(st, "error") == "Steam isn't running", "state/error " + Get(st, "state") + "/" + Get(st, "error"));
            Expect(bad, f.Calls.Count == 0, "no Steam calls: " + string.Join(",", f.Calls));
            s.Command("find");
            Expect(bad, s.SessionsText().StartsWith("find=failed"), "find: " + s.SessionsText().Split('\n')[0]);
            return bad;
        });
        Run("changes_counted", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            int c0 = s.Changes;
            s.Tick();
            Expect(bad, s.Changes == c0, "a quiet tick changes nothing");
            s.Command("host public");
            Expect(bad, s.Changes > c0, "a command that changes the state counts");
            int c1 = s.Changes, f0 = s.FindChanges;
            s.Command("find");
            Expect(bad, s.FindChanges > f0 && s.Changes == c1, "find counts for the list file only");
            return bad;
        });
        // final review (2026-11-29) ----------------------------------------------------------------------------
        Run("host_lost_membership", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "public", L1);
            f.Members[L1] = new List<ulong>();                 // Steam dropped us: the list reads empty
            s_now += 1.1; s.Tick();
            Expect(bad, Get(Kv(s.StateText()), "state") == "hosting", "still hosting after 1 s");
            s_now += 5.5; s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "none" && Get(st, "error") == "lost the session (Steam)", "state/error " + Get(st, "state") + "/" + Get(st, "error"));
            Expect(bad, f.Presence.GetValueOrDefault("coop_re8_lobby") == "", "presence cleared");
            return bad;
        });
        Run("guest_lost_membership", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("join " + L1);
            f.Owners[L1] = Pal; f.Members[L1] = new List<ulong> { Pal, f.SelfId };
            f.SetLobbyData(L1, "coop8", "1"); f.SetLobbyData(L1, "ver", "0.80");
            f.AnswerEnter(L1, 1);
            s.Tick();
            f.Members[L1] = new List<ulong>(); f.Owners.Remove(L1);
            s_now += 1.1; s.Tick();
            s_now += 5.5; s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "none" && !s.Active && s.LinkPeer == 0, "state " + Get(st, "state") + ", link " + s.LinkPeer);
            return bad;
        });
        Run("find_caps_strangers_text", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("find");
            f.ListResult.Add(L5);
            f.SetLobbyData(L5, "coop8", "1"); f.SetLobbyData(L5, "ver", "0.80"); f.SetLobbyData(L5, "hostid", "x123");
            f.SetLobbyData(L5, "host", new string('A', 5000) + "‮\u0007evil");
            f.SetLobbyData(L5, "chapter", new string('C', 1000));
            f.SetLobbyData(L5, "mode", "bogus");
            f.Members[L5] = new List<ulong> { Stranger };
            f.AnswerList(1);
            s.Tick();
            var row = s.SessionsText().Split('\n', StringSplitOptions.RemoveEmptyEntries).Skip(1).FirstOrDefault() ?? "";
            var c = row.Split('\t');
            Expect(bad, c.Length == 7, "row: " + row.Length + " chars, " + c.Length + " fields");
            if (c.Length == 7)
            {
                Expect(bad, c[6].Length <= 32 && !c[6].Any(ch => ch < 0x20 || ch == '‮'), "host name " + c[6].Length + " chars");
                Expect(bad, c[5].Length <= 24, "chapter " + c[5].Length + " chars");
                Expect(bad, c[4] == "-", "mode '" + c[4] + "'");
                Expect(bad, c[2] == "-", "host id '" + c[2] + "'");
            }
            return bad;
        });
        Run("bad_join_keeps_hosting", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "invite", L1);
            s.Command("join 1");
            Expect(bad, Get(Kv(s.StateText()), "state") == "hosting" && !f.Left.Contains(L1), "a bad join id ended the hosted session");
            return bad;
        });
        Run("member_name_in_state", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "public", L1);
            f.Members[L1].Add(Stranger);
            s_now += 1.1; s.Tick();
            Expect(bad, Get(Kv(s.StateText()), "peerName") == "Stranger", "peerName '" + Get(Kv(s.StateText()), "peerName") + "'");
            return bad;
        });
        Console.WriteLine(s_failed == 0 ? "ALL PASS" : s_failed + " FAILED");
        return s_failed == 0 ? 0 : 1;
    }
}
