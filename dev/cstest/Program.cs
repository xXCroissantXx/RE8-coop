// Program.cs (dev/cstest only, not shipped): tests for CoopNet.cs's Steam lobby sessions (CoopSession) against a fake
// Steam. Run: dotnet run --project dev/cstest. One PASS / FAIL line per test; exit code 1 if any failed.
using System;
using System.Collections.Generic;
using System.Linq;

// Two split-screen games: each one's lobby stand-in sends to the other's, while both are up
class LocalPair
{
    public bool Up1 = true, Up2 = true, Heard = true; public int Sent;
    public double Now = 100;
    public const ulong One = 76561198000000001UL, Two = 76561202294967297UL;       // (two = one + 2^32: the same Steam account)
    public readonly LocalLobby L1, L2; public readonly CoopSession S1, S2;
    public LocalPair()
    {
        L1 = new LocalLobby(1, One, "0.90", b => { Sent++; if (Up1 && Up2 && Heard) L2.On(b); }, () => Now);
        L2 = new LocalLobby(2, One, "0.90", b => { Sent++; if (Up1 && Up2 && Heard) L1.On(b); }, () => Now);
        S1 = new CoopSession(L1, "0.90", () => Now); S2 = new CoopSession(L2, "0.90", () => Now);
    }
    public void Go(double seconds)
    {
        for (double end = Now + seconds; Now < end; Now += 1.0 / 30)
        {
            if (Up1) { S1.Tick(); L1.Tick(); }
            if (Up2) { S2.Tick(); L2.Tick(); }
        }
    }
}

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
    public string ListVersion, ListCode;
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
    public ulong RequestLobbyList(string version, string code) { ListVersion = version; ListCode = code; ListCall = _nextCall++; Calls.Add("list " + version); return ListCall; }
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
    public readonly Dictionary<(ulong lobby, ulong member), Dictionary<string, string>> MemberData =
        new Dictionary<(ulong, ulong), Dictionary<string, string>>();
    public void SetLobbyMemberData(ulong lobby, string key, string value)
    {
        if (!MemberData.ContainsKey((lobby, SelfId))) MemberData[(lobby, SelfId)] = new Dictionary<string, string>();
        MemberData[(lobby, SelfId)][key] = value;
        Calls.Add($"memberdata {key} {value}");
    }
    public string GetLobbyMemberData(ulong lobby, ulong member, string key) =>
        MemberData.TryGetValue((lobby, member), out var d) && d.TryGetValue(key, out var v) ? v : "";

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
            Expect(bad, f.Created.HasValue && f.Created.Value.type == 2 && f.Created.Value.max == 4, "CreateLobby(public 2, 4 members)");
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
        Run("the_hosts_place", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Expect(bad, Get(Kv(s.StateText()), "place") == "-", "none at first");
            Hosting(f, s, "public", L1);
            s.Command("data place 017 Chapter2_6"); s_now += 2; s.Tick();
            Expect(bad, f.GetLobbyData(L1, "place") == "017 Chapter2_6" && Get(Kv(s.StateText()), "place") == "017 Chapter2_6", "said and read: " + Get(Kv(s.StateText()), "place"));
            f.SetLobbyData(L1, "place", new string('x', 400)); s_now += 2; s.Tick();
            Expect(bad, Get(Kv(s.StateText()), "place").Length == 24, "kept short");
            s.Command("leave");
            Expect(bad, Get(Kv(s.StateText()), "place") == "-", "gone with the session");
            return bad;
        });
        Run("host_with_a_code", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            f.FriendList = new List<LobbyFriend> { new LobbyFriend(Pal, "Pal", "0.80", $"{L2} code 1 fps Chapter 3", false) };
            Hosting(f, s, "code", L1);
            Expect(bad, f.Created.Value.type == 3, "Steam's invisible lobby (3), got " + f.Created.Value.type);
            var st = Kv(s.StateText()); string code = Get(st, "code");
            Expect(bad, Get(st, "type") == "code", "type " + Get(st, "type"));
            Expect(bad, code.Length == 4 && code.All(char.IsDigit) && code[0] != '0', "4 digits, got " + code);
            Expect(bad, f.GetLobbyData(L1, "code") == code, "the lobby says it");
            // a plain search asks for coop8 = 1: this one mustn't be found by it
            Expect(bad, f.GetLobbyData(L1, "coop8") == "code", "coop8=" + f.GetLobbyData(L1, "coop8"));
            s.Command("find");
            Expect(bad, f.ListCode == null, "a plain search has no code");
            f.AnswerList(0); s.Tick();
            Expect(bad, !s.SessionsText().Contains("friend"), "a friend's session with a code isn't listed: " + s.SessionsText());
            s.Command("leave");
            Expect(bad, Get(Kv(s.StateText()), "code") == "-", "the code goes with the session");
            Hosting(f, s, "public", L3);
            Expect(bad, f.GetLobbyData(L3, "coop8") == "1" && f.GetLobbyData(L3, "code") == "" && Get(Kv(s.StateText()), "code") == "-", "none for the others");
            return bad;
        });
        Run("find_by_code", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            f.FriendList = new List<LobbyFriend> { new LobbyFriend(Pal, "Pal", "0.80", $"{L2} friends 1 fps Chapter 3", false) };
            foreach (var junk in new[] { "find 12", "find 12345", "find abcd", "find 12 4" })
            { s.Command(junk); Expect(bad, f.ListCall == 0, "asked Steam for '" + junk + "'"); }
            s.Command("find 4821");
            Expect(bad, f.ListCode == "4821" && f.ListVersion == "0.80", "asked for " + f.ListCode);
            foreach (var (l, coop, code) in new[] { (L5, "code", "4821"), (L6, "code", "4822"), (L4, "1", "4821") })
            {
                f.ListResult.Add(l);
                f.SetLobbyData(l, "coop8", coop); f.SetLobbyData(l, "code", code); f.SetLobbyData(l, "ver", "0.80");
                f.SetLobbyData(l, "hostid", Stranger.ToString()); f.SetLobbyData(l, "host", "Stranger"); f.Members[l] = new List<ulong> { Stranger };
            }
            f.AnswerList(3); s.Tick();
            var rows = s.SessionsText().Split('\n', StringSplitOptions.RemoveEmptyEntries).Skip(1).Select(x => x.Split('\t')).ToList();
            Expect(bad, rows.Count == 1 && rows[0][0] == L5.ToString() && rows[0][1] == "code" && rows[0][6] == "Stranger", "only that one: " + s.SessionsText());
            s.Command("join " + L5); f.Owners[L5] = Stranger; f.Members[L5].Add(f.SelfId); f.SetLobbyData(L5, "type", "code");
            f.AnswerEnter(L5, 1); s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "state") == "joined" && Get(st, "type") == "code" && Get(st, "code") == "4821", "joined: " + Get(st, "state") + " " + Get(st, "type") + " " + Get(st, "code"));
            s.Command("find"); f.ListResult.Clear(); f.AnswerList(0); s.Tick();
            Expect(bad, s.SessionsText().Contains("friend"), "a plain search lists friends again");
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
        // Lobby member data (2026-12-21, the co-op lobby): each game's character, view, ready and difficulty.
        Run("member_data_set_on_enter", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("me look chris_coat");
            Hosting(f, s, "public", L1);
            Expect(bad, f.GetLobbyMemberData(L1, f.SelfId, "look") == "chris_coat", "look on enter '" + f.GetLobbyMemberData(L1, f.SelfId, "look") + "'");
            s.Command("me ready 1");
            Expect(bad, f.GetLobbyMemberData(L1, f.SelfId, "ready") == "1", "ready while hosting");
            return bad;
        });
        Run("member_data_two_members", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "public", L1);
            f.Members[L1].Add(Stranger);
            f.MemberData[(L1, Stranger)] = new Dictionary<string, string> { ["look"] = "rose", ["view"] = "fps", ["ready"] = "1" };
            s_now += 1.1; s.Tick();
            var st = Kv(s.StateText());
            Expect(bad, Get(st, "member2") == $"{Stranger}\tStranger\t0\trose\tfps\t1\t-", "member2 '" + Get(st, "member2") + "'");
            Expect(bad, Get(st, "member1").StartsWith($"{f.SelfId}\tMe\t1\t"), "member1 '" + Get(st, "member1") + "'");
            Expect(bad, Get(st, "self") == f.SelfId.ToString(), "self '" + Get(st, "self") + "'");
            Expect(bad, Get(st, "member3") == "(none)", "no member3");
            return bad;
        });
        Run("member_data_change_counted", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "public", L1);
            f.Members[L1].Add(Stranger);
            f.MemberData[(L1, Stranger)] = new Dictionary<string, string> { ["ready"] = "0" };
            s_now += 1.1; s.Tick();
            int c0 = s.Changes;
            f.MemberData[(L1, Stranger)]["ready"] = "1";
            s_now += 1.1; s.Tick();
            Expect(bad, s.Changes == c0 + 1, $"changes after ready {s.Changes - c0}");
            int c1 = s.Changes;
            s_now += 1.1; s.Tick();
            Expect(bad, s.Changes == c1, $"changes with nothing new {s.Changes - c1}");
            return bad;
        });
        Run("member_data_cleaned", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "public", L1);
            f.Members[L1].Add(Stranger);
            f.Names[Stranger] = "<b>Bad\tName</b>" + new string('x', 200);
            f.MemberData[(L1, Stranger)] = new Dictionary<string, string> { ["look"] = "a\tb" };
            s_now += 1.1; s.Tick();
            var row = Get(Kv(s.StateText()), "member2").Split('\t');
            Expect(bad, row.Length == 7, "fields " + row.Length);
            if (row.Length == 7)
            {
                Expect(bad, !row[1].Contains('<') && !row[1].Contains('>') && row[1].Length <= 32, "name '" + row[1] + "'");
                Expect(bad, row[3] == "ab", "look '" + row[3] + "'");
            }
            return bad;
        });
        Run("me_unknown_key", () =>
        {
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "public", L1);
            var r = s.Command("me colour red");
            Expect(bad, r == "session: me look|view|ready|diff|ver <value>", "reply '" + r + "'");
            Expect(bad, f.GetLobbyMemberData(L1, f.SelfId, "colour") == "", "colour set");
            return bad;
        });
        // Big snapshots in quick packets (2026-12-02). Village's Steam (legacy P2P) sends a packet over 1200 bytes
        // reliably: in a big fight (many lycans' "e" lines) one lost packet held back every snapshot after it until
        // it was sent again, and the lycans hitched. To a friend whose plugin can put them together, snapshots go as
        // parts of at most 1200 bytes each ("R8S2"); the friend's plugin (SnapJoin) keeps only the newest.
        Run("sim_big_packets_reliable", () =>
        {
            // the bots' test link (udpSim) treats packets as Steam does, so the hitch shows there too
            var bad = new List<string>();
            byte[] Pkt(string magic, int n) { var b = new byte[n]; System.Text.Encoding.ASCII.GetBytes(magic).CopyTo(b, 0); return b; }
            Expect(bad, CoopNet.SimReliable(Pkt("R8E1", 40)), "an event isn't reliable");
            Expect(bad, CoopNet.SimReliable(Pkt("R8P1", 40)), "a party line isn't reliable");
            Expect(bad, !CoopNet.SimReliable(Pkt("R8S1", 1200)), "a 1200-byte snapshot is reliable");
            Expect(bad, CoopNet.SimReliable(Pkt("R8S1", 1201)), "a 1201-byte snapshot isn't reliable (Steam's legacy P2P sends it so)");
            Expect(bad, !CoopNet.SimReliable(Pkt("R8C2", 64)), "a sample is reliable");
            return bad;
        });
        // Parts go only to a friend whose plugin says (every 2 s, "R8K1") that it can put them together; then every
        // snapshot goes in parts (one, for a small one), numbered by run (new each time the plugin starts) and id, so
        // the friend keeps only the newest. A friend with an older plugin gets "R8S1" + the text, as before.
        Run("snap_old_friend_one_packet", () =>
        {
            var bad = new List<string>();
            var body = Bytes(3000);
            var p = CoopNet.SnapPackets(body, false, 1, 1);
            Expect(bad, p.Count == 1 && Ascii(p[0], 0, 4) == "R8S1" && Same(p[0], 4, body), "not one \"R8S1\" + the text, as an older plugin reads it");
            return bad;
        });
        Run("snap_small_one_part", () =>
        {
            var bad = new List<string>();
            var body = Bytes(1000);
            var p = CoopNet.SnapPackets(body, true, 1, 1);
            Expect(bad, p.Count == 1 && Ascii(p[0], 0, 4) == "R8S2" && p[0].Length <= 1200, p.Count + " packets (want one \"R8S2\")");
            var j = new SnapJoin();
            Expect(bad, p.Count == 1 && j.Add(p[0]) == System.Text.Encoding.UTF8.GetString(body), "a one-part snapshot wasn't given at once");
            return bad;
        });
        Run("snap_big_in_parts", () =>
        {
            var bad = new List<string>();
            var body = Bytes(3000);
            var p = CoopNet.SnapPackets(body, true, 1, 77);
            Expect(bad, p.Count == 3, p.Count + " packets for 3000 bytes (want 3)");
            Expect(bad, p.All(x => x.Length <= 1200), "a packet over 1200 bytes: " + string.Join(",", p.Select(x => x.Length)));
            Expect(bad, p.All(x => Ascii(x, 0, 4) == "R8S2"), "a part without \"R8S2\"");
            var j = new SnapJoin();
            string got = null; int gotAt = -1;
            var order = new[] { 2, 0, 1 };                               // (any order: quick packets can swap)
            for (int k = 0; k < order.Length && order[k] < p.Count; k++) { var r = j.Add(p[order[k]]); if (r != null) { got = r; gotAt = k; } }
            Expect(bad, gotAt == 2, "whole at part " + gotAt + " (want: when the last one came in)");
            Expect(bad, got == System.Text.Encoding.UTF8.GetString(body), "put back wrong");
            Expect(bad, p.Count < 2 || j.Add(p[1]) == null, "a late copy of a part gave the snapshot again");
            return bad;
        });
        Run("snap_part_lost", () =>
        {
            var bad = new List<string>();
            var j = new SnapJoin();
            var a = CoopNet.SnapPackets(Bytes(2500), true, 1, 5);
            var b = CoopNet.SnapPackets(Bytes(2600), true, 1, 6);
            Expect(bad, j.Add(a[0]) == null && j.Add(a[2]) == null, "a snapshot missing a part came through");
            string got = null;
            foreach (var x in b) got = j.Add(x) ?? got;
            Expect(bad, got != null && got.Length == 2600, "the next one wasn't put together");
            Expect(bad, j.Lost == 1, "lost " + j.Lost + " (want 1: the one missing a part)");
            return bad;
        });
        Run("snap_late_part_ignored", () =>
        {
            var bad = new List<string>();
            var j = new SnapJoin();
            var a = CoopNet.SnapPackets(Bytes(2500), true, 1, 5);
            var b = CoopNet.SnapPackets(Bytes(2500), true, 1, 6);
            j.Add(b[0]);
            Expect(bad, a.All(x => j.Add(x) == null), "an older snapshot came through after a newer one began");
            string got = null;
            for (int k = 1; k < b.Count; k++) got = j.Add(b[k]) ?? got;
            Expect(bad, got != null, "the newer one was dropped for the older one's parts");
            return bad;
        });
        Run("snap_small_after_big", () =>
        {
            // a small snapshot overtakes the last part of the big one before it: the big one, older, isn't given after it
            var bad = new List<string>();
            var j = new SnapJoin();
            var big = CoopNet.SnapPackets(Bytes(2500), true, 1, 7);
            var small = CoopNet.SnapPackets(Bytes(500), true, 1, 8);
            j.Add(big[0]); j.Add(big[1]);
            Expect(bad, j.Add(small[0]) != null, "the newer small one wasn't given");
            Expect(bad, j.Add(big[2]) == null, "the older big one was given after the newer one");
            return bad;
        });
        Run("snap_sender_restarted", () =>
        {
            // the friend's plugin started again (a game restart, a plugin reload): a new run, its ids from 0 again
            var bad = new List<string>();
            var j = new SnapJoin();
            foreach (var x in CoopNet.SnapPackets(Bytes(2500), true, 1, 900000)) j.Add(x);
            string got = null;
            foreach (var x in CoopNet.SnapPackets(Bytes(2500), true, 2, 0)) got = j.Add(x) ?? got;
            Expect(bad, got != null, "the first snapshot after the friend's plugin started again was ignored");
            return bad;
        });
        Run("snap_restart_no_splice", () =>
        {
            // a snapshot missing a part when the friend's plugin started again, then the new run's snapshot with the
            // same id and part count: the new one comes through whole, with nothing of the old one in it
            var bad = new List<string>();
            var j = new SnapJoin();
            var old = CoopNet.SnapPackets(Bytes(2500), true, 1, 40);
            var body = new byte[2500];
            for (int i = 0; i < body.Length; i++) body[i] = (byte)('A' + i % 26);
            var neu = CoopNet.SnapPackets(body, true, 2, 40);
            j.Add(old[0]); j.Add(old[1]);
            string got = null;
            foreach (var x in neu) got = j.Add(x) ?? got;
            Expect(bad, got == System.Text.Encoding.UTF8.GetString(body), "the new run's snapshot came through " + (got == null ? "not at all" : "mixed with the old one's parts"));
            return bad;
        });
        Run("snap_late_part_from_before_restart", () =>
        {
            // a late part of the old run after the new run began: dropped, and the new run's snapshot still comes through
            var bad = new List<string>();
            var j = new SnapJoin();
            var old = CoopNet.SnapPackets(Bytes(2500), true, 1, 40);
            var neu = CoopNet.SnapPackets(Bytes(2500), true, 2, 0);
            j.Add(old[0]);
            j.Add(neu[0]);
            Expect(bad, j.Add(old[1]) == null && j.Add(old[2]) == null, "the old run's late parts came through");
            string got = null;
            for (int k = 1; k < neu.Count; k++) got = j.Add(neu[k]) ?? got;
            Expect(bad, got != null, "the new run's snapshot was dropped for the old run's late parts");
            return bad;
        });
        Run("snap_late_part_two_restarts_back", () =>
        {
            // the friend's plugin started again twice, then a very late part of its first run comes in: dropped, and
            // the newest run's snapshots still come through (an earlier run never takes over again)
            var bad = new List<string>();
            var j = new SnapJoin();
            var first = CoopNet.SnapPackets(Bytes(2500), true, 1, 3);
            foreach (var x in CoopNet.SnapPackets(Bytes(2500), true, 1, 2)) j.Add(x);
            foreach (var x in CoopNet.SnapPackets(Bytes(2500), true, 2, 0)) j.Add(x);
            foreach (var x in CoopNet.SnapPackets(Bytes(2500), true, 3, 0)) j.Add(x);
            j.Add(first[0]);
            string got = null;
            foreach (var x in CoopNet.SnapPackets(Bytes(2500), true, 3, 1)) got = j.Add(x) ?? got;
            Expect(bad, got != null, "the newest run's next snapshot was dropped after a part from two runs back");
            return bad;
        });
        Run("snap_biggest", () =>
        {
            var bad = new List<string>();
            var p = CoopNet.SnapPackets(Bytes(6000), true, 1, 9);         // (CoopNet sends none bigger)
            Expect(bad, p.Count == 6 && p.All(x => x.Length <= 1200), p.Count + " parts: " + string.Join(",", p.Select(x => x.Length)));
            var j = new SnapJoin(); string got = null;
            foreach (var x in p) got = j.Add(x) ?? got;
            Expect(bad, got != null && got.Length == 6000, "6000 bytes not put back");
            return bad;
        });
        Run("snap_parts_per_friend", () =>
        {
            // parts to each friend whose plugin keeps saying (every 2 s) that it can put them together, the snapshot whole
            // to the others: a friend who never says it (an older plugin, or one from an earlier game who isn't here)
            // mustn't turn parts off for the rest (review 2026-12-02)
            var bad = new List<string>();
            long now = 100000;
            ulong[] none = { 0, 0, 0, 0 };                                   // udp link: friend 1, no Steam ids
            Expect(bad, !CoopNet.PartsTo(false, none, new long[] { 0, 0, 0, 0 }, 1, now), "parts to a friend that never said it can");
            Expect(bad, CoopNet.PartsTo(false, none, new long[] { 0, now - 3000, 0, 0 }, 1, now), "no parts to a friend that said so 3 s ago");
            Expect(bad, !CoopNet.PartsTo(false, none, new long[] { 0, now - 11000, 0, 0 }, 1, now), "parts to a friend that last said so 11 s ago");
            Expect(bad, !CoopNet.PartsTo(false, none, new long[] { 0, now, now, now }, 2, now), "parts to slot 2 of a udp link");
            ulong[] two = { 0, 76561198000000001, 76561198000000002, 0 };   // Steam: friends 1 and 2
            var quiet2 = new long[] { 0, now - 1000, 0, 0 };                 // friend 2 never said it can
            Expect(bad, CoopNet.PartsTo(true, two, quiet2, 1, now), "no parts to friend 1 because friend 2 never said it can");
            Expect(bad, !CoopNet.PartsTo(true, two, quiet2, 2, now), "parts to friend 2, who never said it can");
            Expect(bad, CoopNet.PartsTo(true, two, new long[] { 0, now - 1000, now - 2000, 0 }, 2, now), "no parts to friend 2, who can");
            Expect(bad, !CoopNet.PartsTo(true, none, new long[] { 0, now, now, now }, 1, now), "parts to an empty slot");
            return bad;
        });
        Run("snap_far_id_recovers", () =>
        {
            // a part with an id far ahead (garbled, or a stranger's) mustn't hold every later snapshot back for good
            var bad = new List<string>();
            var j = new SnapJoin();
            j.Add(CoopNet.SnapPackets(Bytes(2000), true, 7, 0xFFFFFFF0)[0]);   // half of a far-off snapshot
            int got = 0;
            for (uint id = 1; id <= 40; id++) if (j.Add(CoopNet.SnapPackets(Bytes(100), true, 7, id)[0]) != null) got++;
            Expect(bad, got >= 1, "none of 40 snapshots came through after a far-off id");
            return bad;
        });
        Run("snap_unseen_old_run_recovers", () =>
        {
            // a friend who just joined gets the new run's parts, then a late part of an older run it never saw: that
            // older run mustn't hold the new one back for good
            var bad = new List<string>();
            var j = new SnapJoin();
            Expect(bad, j.Add(CoopNet.SnapPackets(Bytes(100), true, 9, 5)[0]) != null, "run 9's first snapshot not taken");
            j.Add(CoopNet.SnapPackets(Bytes(2000), true, 8, 70)[0]);           // half of a snapshot of run 8, late
            int got = 0;
            for (uint id = 6; id <= 45; id++) if (j.Add(CoopNet.SnapPackets(Bytes(100), true, 9, id)[0]) != null) got++;
            Expect(bad, got >= 1, "none of 40 snapshots of run 9 came through after a late part of run 8");
            return bad;
        });
        Run("snap_heavy_loss_still_joins", () =>
        {
            // 40 three-part snapshots each missing a part, then a whole one: it comes through
            var bad = new List<string>();
            var j = new SnapJoin();
            for (uint id = 1; id <= 40; id++)
            {
                var p = CoopNet.SnapPackets(Bytes(3000), true, 4, id);
                j.Add(p[0]); j.Add(p[2]);
            }
            string got = null;
            foreach (var x in CoopNet.SnapPackets(Bytes(3000), true, 4, 41)) got = j.Add(x) ?? got;
            Expect(bad, got != null && got.Length == 3000, "the whole snapshot after 40 broken ones not put back");
            return bad;
        });
        Run("snap_part_bounds", () =>
        {
            // a part bigger than a quick packet, or a snapshot of more parts than CoopNet's 6000 bytes need, is dropped
            var bad = new List<string>();
            var j = new SnapJoin();
            var big = new byte[1201];
            Buffer.BlockCopy(CoopNet.SnapPackets(Bytes(10), true, 3, 1)[0], 0, big, 0, CoopNet.SnapPartHeader);
            big[12] = 0; big[13] = 1;
            Expect(bad, j.Add(big) == null, "a 1201-byte part taken");
            string got = null;
            for (int i = 0; i < 7; i++)
            {
                var x = (byte[])CoopNet.SnapPackets(Bytes(10), true, 3, 2)[0].Clone();
                x[12] = (byte)i; x[13] = 7;
                got = j.Add(x) ?? got;
            }
            Expect(bad, got == null, "a snapshot of 7 parts taken");
            got = null;
            foreach (var x in CoopNet.SnapPackets(Bytes(6000), true, 3, 3)) got = j.Add(x) ?? got;
            Expect(bad, got != null && got.Length == 6000, "the biggest snapshot (6000 bytes, 6 parts) dropped");
            return bad;
        });
        // Events in quick packets (playtest 2026-12-05). For the friend's whole first session nothing its game sent
        // reliably reached the owner's (its look, its knife, its joins) while its quick packets kept coming. Events now go
        // as quick packets ("R8E2") that the friend's plugin answers ("R8A2"); one not answered is sent again, and the
        // friend's plugin hands them on in order, once each (EvSend / EvTake).
        Run("ev_bad_link_all_in_order_once", () =>
        {
            // 30% of packets lost each way, delays that swap them, now and then one twice; 500 events of 5 to 600 bytes
            // and every 50th of 1500 to 3000 (in pieces), added over 10 s
            var bad = new List<string>();
            var rng = new Random(7);
            var send = new EvSend(1, 0);
            var take = new EvTake();
            var sent = new List<string>();
            var got = new List<string>();
            var data = new List<(long at, byte[] pkt)>();
            var acks = new List<(long at, byte[] pkt)>();
            const uint run = 0x1234567;
            long now = 0;
            int added = 0, big = 0;
            for (int tick = 0; tick < 5000 && (added < 500 || got.Count < sent.Count || send.Waiting > 0); tick++)
            {
                now += 20;
                for (int k = 0; k < 3 && added < 500 && tick % 2 == 0; k++)
                {
                    int n = added % 50 == 7 ? 1500 + rng.Next(1500) : 5 + rng.Next(595);
                    if (n > 1200) big++;
                    var text = "ev" + added + " " + new string((char)('a' + added % 26), n);
                    sent.Add(text);
                    send.Add(U(text), now);
                    added++;
                }
                foreach (var p in send.Due(run, now))
                {
                    if (p.Length > 1200) bad.Add("a packet of " + p.Length + " bytes");
                    if (rng.NextDouble() < 0.3) continue;
                    data.Add((now + 40 + rng.Next(80), p));
                    if (rng.NextDouble() < 0.05) data.Add((now + 200, p));
                }
                foreach (var d in data.Where(x => x.at <= now).ToList())
                {
                    data.Remove(d);
                    var list = take.Take(d.pkt, out var r, out var g);
                    if (list == null) { bad.Add("a good packet not taken"); continue; }
                    got.AddRange(list);
                    if (rng.NextDouble() < 0.3) continue;
                    acks.Add((now + 40 + rng.Next(80), CoopNet.EvAckPacket(r, g)));
                }
                foreach (var a in acks.Where(x => x.at <= now).ToList())
                {
                    acks.Remove(a);
                    if (CoopNet.EvAckRead(a.pkt, out var r, out var g) && r == run) send.Ack(g, now);
                }
            }
            Expect(bad, big >= 5, "only " + big + " events over a packet");
            Expect(bad, got.Count == sent.Count, "got " + got.Count + " of " + sent.Count);
            int first = -1;
            for (int i = 0; i < Math.Min(got.Count, sent.Count); i++) if (got[i] != sent[i]) { first = i; break; }
            Expect(bad, first < 0, "event " + first + " came in wrong or out of order");
            Expect(bad, send.Waiting == 0, send.Waiting + " still waiting for an answer");
            Expect(bad, send.Expired == 0, send.Expired + " given up");
            Expect(bad, take.Dup > 0, "no event came twice (the test's link should send some twice)");
            return bad;
        });
        Run("ev_big_event_in_pieces", () =>
        {
            // 1500 two-byte letters (3000 bytes): pieces cut through letters, put back whole, even when they come backwards
            var bad = new List<string>();
            var send = new EvSend(1, 0);
            var take = new EvTake();
            var text = new string('é', 1500) + "end";
            send.Add(U(text), 0);
            send.Add(U("next"), 0);
            var ps = send.Due(5, 0);
            Expect(bad, ps.Count >= 3 && ps.All(p => p.Length <= 1200), ps.Count + " packets: " + string.Join(",", ps.Select(p => p.Length)));
            var got = new List<string>();
            for (int i = ps.Count - 1; i >= 0; i--) got.AddRange(TakeAll(take, ps[i]) ?? new List<string>());
            Expect(bad, got.Count == 2 && got[0] == text && got[1] == "next", "got " + got.Count + ": " + string.Join(",", got.Select(g => g.Length)));
            return bad;
        });
        Run("ev_sender_restarted", () =>
        {
            // the friend's plugin started again (a game restart, a plugin reload): a new run, its events from 1 again;
            // a late packet of its old run after that is dropped
            var bad = new List<string>();
            var take = new EvTake();
            var a = new EvSend(1, 0);
            for (int i = 0; i < 10; i++) a.Add(U("a" + i), 0);
            var pa = a.Due(1, 0);
            int n = 0;
            foreach (var p in pa) n += TakeAll(take, p).Count;
            Expect(bad, n == 10, "run 1: " + n + " of 10");
            var b = new EvSend(1, 0);
            b.Add(U("b0"), 0);
            var got = take.Take(b.Due(2, 0)[0], out var r, out var g);
            Expect(bad, got != null && got.Count == 1 && got[0] == "b0" && r == 2 && g == 1,
                "the new run's first event: " + (got == null ? "null" : string.Join(",", got)) + " (run " + r + ", got " + g + ")");
            var late = TakeAll(take, pa[0]);
            Expect(bad, late == null || late.Count == 0, "a late packet of the old run handed on");
            b.Add(U("b1"), 1000);
            var got2 = new List<string>();
            foreach (var p in b.Due(2, 1000)) got2.AddRange(TakeAll(take, p) ?? new List<string>());
            Expect(bad, got2.Count == 1 && got2[0] == "b1", "after the late packet: " + string.Join(",", got2));
            return bad;
        });
        Run("ev_receiver_restarted", () =>
        {
            // our friend's plugin started again: it takes our events from the oldest it hasn't answered, not from 1
            var bad = new List<string>();
            var s = new EvSend(1, 0);
            var t1 = new EvTake();
            for (int i = 0; i < 5; i++) s.Add(U("e" + i), 0);
            foreach (var p in s.Due(9, 0)) { t1.Take(p, out var r1, out var g); s.Ack(g, 10); }
            Expect(bad, s.Waiting == 0, "5 answered, " + s.Waiting + " waiting");
            var t2 = new EvTake();
            s.Add(U("e5"), 100);
            var got = t2.Take(s.Due(9, 100)[0], out var r2, out var g2);
            Expect(bad, got != null && got.Count == 1 && got[0] == "e5" && g2 == 6,
                "the new plugin got " + (got == null ? "nothing" : string.Join(",", got)) + " (got " + g2 + ")");
            return bad;
        });
        Run("ev_give_up_after_silence", () =>
        {
            // no answer for 30 s: the friend is gone; what waited is dropped, and the next events go through
            var bad = new List<string>();
            var s = new EvSend(1, 0);
            var t = new EvTake();
            s.Add(U("x0"), 0);
            t.Take(s.Due(3, 0)[0], out var r0, out var g0);
            s.Ack(g0, 0);
            for (int i = 1; i <= 4; i++) s.Add(U("x" + i), 1000);
            long now = 1000;
            for (; now < 40000; now += 100) s.Due(3, now);
            Expect(bad, s.Expired == 4 && s.Waiting == 0, "given up " + s.Expired + ", waiting " + s.Waiting);
            s.Add(U("y"), now);
            var got = TakeAll(t, s.Due(3, now)[0]);
            Expect(bad, got != null && got.Count == 1 && got[0] == "y", "after giving up, got " + (got == null ? "nothing" : string.Join(",", got)));
            Expect(bad, t.Skipped == 4, "skipped " + t.Skipped + " (want 4)");
            return bad;
        });
        Run("ev_bad_packets", () =>
        {
            // a cut-off packet hands nothing on and throws nothing; the answer packet reads back
            var bad = new List<string>();
            var s = new EvSend(1, 0);
            s.Add(U("hello"), 0);
            var p = s.Due(4, 0)[0];
            for (int cut = 0; cut < p.Length; cut++)
            {
                var q = new byte[cut];
                Buffer.BlockCopy(p, 0, q, 0, cut);
                List<string> r;
                try { r = TakeAll(new EvTake(), q); }
                catch (Exception e) { bad.Add("cut at " + cut + " threw " + e.GetType().Name); break; }
                if (r != null && r.Count > 0) { bad.Add("cut at " + cut + " handed on '" + r[0] + "'"); break; }
            }
            Expect(bad, CoopNet.EvAckRead(CoopNet.EvAckPacket(0xDEADBEEF, 77), out var rr, out var gg) && rr == 0xDEADBEEF && gg == 77, "the answer packet doesn't read back");
            Expect(bad, !CoopNet.EvAckRead(new byte[11], out uint ar, out uint ag), "an 11-byte answer read");
            return bad;
        });
        Run("ev_resend_backoff", () =>
        {
            // an event the friend doesn't answer goes again after 0.25 s, 0.5 s, 1 s, then every 2 s: not every pass
            var bad = new List<string>();
            var s = new EvSend(1, 0);
            s.Add(U("z"), 0);
            var at = new List<long>();
            for (long now = 0; now <= 8000; now += 10) if (s.Due(1, now).Count > 0) at.Add(now);
            var want = new long[] { 0, 250, 750, 1750, 3750, 5750, 7750 };
            Expect(bad, at.SequenceEqual(want), "sent at " + string.Join(",", at) + " (want " + string.Join(",", want) + ")");
            return bad;
        });
        Run("ev_window", () =>
        {
            // 1000 events at once (a join's catch-up): 256 go out, the rest as the friend answers
            var bad = new List<string>();
            var s = new EvSend(1, 0);
            for (int i = 0; i < 1000; i++) s.Add(U("w" + i), 0);
            var t = new EvTake();
            int n = 0;
            foreach (var p in s.Due(1, 0)) n += TakeAll(t, p).Count;
            Expect(bad, n == 256, n + " events in the first send (want 256)");
            return bad;
        });
        Run("ev_old_friend_whole", () =>
        {
            // a friend whose plugin never says it takes quick-packet events gets each one whole ("R8E1"), as before
            var bad = new List<string>();
            var s = new EvSend(1, 0);
            var big = new string('q', 2500);
            s.Add(U("a"), 0);
            s.Add(U(big), 0);
            var w = s.TakeWhole();
            Expect(bad, w.Count == 2 && w[0] == "a" && w[1] == big && s.Waiting == 0, "whole: " + string.Join(",", w.Select(x => x.Length)));
            return bad;
        });
        Run("ev_quick_in_sim", () =>
        {
            // on the bots' test link the new packets are quick ones (lost at its loss rate), not Steam's reliable kind
            var bad = new List<string>();
            byte[] Pkt(string magic, int n) { var b = new byte[n]; System.Text.Encoding.ASCII.GetBytes(magic).CopyTo(b, 0); return b; }
            Expect(bad, !CoopNet.SimReliable(Pkt("R8E2", 1200)), "\"R8E2\" is reliable");
            Expect(bad, !CoopNet.SimReliable(Pkt("R8A2", 12)), "\"R8A2\" is reliable");
            Expect(bad, !CoopNet.SimReliable(Pkt("R8K2", 4)), "\"R8K2\" is reliable");
            return bad;
        });
        Run("ev_quick_to_expires", () =>
        {
            // quick-packet events go to a friend while its plugin keeps saying (every 2 s, "R8K2") that it takes them: one
            // that stops (another plugin took its place) gets them the old way 10 s after it last said so, as with parts
            // (bots, 2026-12-05: a friend's plugin swapped for v0.5.8's kept getting quick packets it dropped)
            var bad = new List<string>();
            long now = 100000;
            ulong[] said = { 0, 1, 0, 0 };
            Expect(bad, CoopNet.EvQuickTo(said, new long[] { 0, now - 3000, 0, 0 }, 1, 1, now), "not to a friend that said so 3 s ago");
            Expect(bad, !CoopNet.EvQuickTo(said, new long[] { 0, now - 11000, 0, 0 }, 1, 1, now), "to a friend that last said so 11 s ago");
            Expect(bad, !CoopNet.EvQuickTo(said, new long[] { 0, now, 0, 0 }, 2, 1, now), "to a friend who took the slot after another said so");
            Expect(bad, !CoopNet.EvQuickTo(new ulong[4], new long[4], 1, 1, now), "to a slot nobody said it for");
            return bad;
        });
        // The host's world for a guest (2026-12-15, docs/superpowers/specs/2026-12-15-host-world-design.md): one big text,
        // deflated, in quick packets ("R8W2"), answered with what is here ("R8X2"), sent again till all of it is.
        Run("world_lane_lossy", () =>
        {
            var bad = new List<string>();
            var rnd = new Random(7);
            var text = string.Join("\n", Enumerable.Range(0, 60000).Select(i => (i * 7919 % 100003).ToString("x")));
            var body = WorldLane.Pack(text);
            var send = new WorldSend(5, body);
            var take = new WorldTake();
            byte[] got = null; int whole = 0;
            var late = new List<byte[]>();
            long now = 0;
            for (; now < 20000 && !send.Done; now += 20)
            {
                var pk = send.Due(now);
                Expect(bad, pk.Count <= WorldSend.Burst, $"{pk.Count} packets at once");
                foreach (var d in pk)
                {
                    if (d.Length > 1200) bad.Add($"a packet of {d.Length} bytes");
                    if (rnd.Next(100) < 30) continue;                  // lost
                    if (rnd.Next(100) < 20) { late.Add(d); continue; }  // late
                    late.Add(d);                                       // and again later
                    var a = take.Add(d, now, out var b); if (b != null) { got = b; whole++; }
                    if (a != null && rnd.Next(100) >= 30) send.Ack(a, now);
                }
                if (late.Count > 6) { var d = late[rnd.Next(late.Count)]; late.Remove(d); var a = take.Add(d, now, out var b); if (b != null) { got = b; whole++; } if (a != null) send.Ack(a, now); }
            }
            Expect(bad, send.Done, "not all of it answered");
            Expect(bad, whole == 1, $"handed on {whole} times");
            Expect(bad, got != null && WorldLane.Unpack(got) == text, "not the same text");
            Expect(bad, send.Due(now + 5000).Count == 0, "still sends once done");
            return bad;
        });
        Run("world_lane_gives_up", () =>
        {
            var bad = new List<string>();
            var send = new WorldSend(5, new byte[5000]);
            send.Due(0);
            Expect(bad, !send.GaveUp(10000), "gave up after 10 s");
            Expect(bad, send.GaveUp(WorldSend.GiveUpMs + 1), "never gives up");
            return bad;
        });
        Run("world_lane_bad_packets", () =>
        {
            var bad = new List<string>();
            var body = WorldLane.Pack("hello world " + new string('x', 4000) + string.Concat(Enumerable.Range(0, 3000).Select(i => (i * 7919).ToString())));
            var all = new List<byte[]>(); var s = new WorldSend(9, body);
            for (long t = 0; t < 400; t += 20) foreach (var d in s.Due(t)) if (all.Count * 1184 < body.Length) all.Add(d);
            var take = new WorldTake(); byte[] b;
            Expect(bad, take.Add(new byte[3], 0, out b) == null, "answers a short one");
            var cut = all[0].Take(10).ToArray();
            Expect(bad, take.Add(cut, 0, out b) == null, "answers a cut-off header");
            var idx = (byte[])all[0].Clone(); idx[12] = 200; idx[13] = 1;         // index past the count
            Expect(bad, take.Add(idx, 0, out b) == null, "takes an index past the count");
            var many = (byte[])all[0].Clone(); many[14] = 255; many[15] = 255;     // 65535 parts
            Expect(bad, take.Add(many, 0, out b) == null, "takes a world of 65535 parts");
            // a part changed on the way: the whole doesn't add up, and nothing is handed on
            var t2 = new WorldTake(); byte[] got = null;
            for (int i = 0; i < all.Count; i++) { var d = (byte[])all[i].Clone(); if (i == 0) d[40] ^= 1; t2.Add(d, 0, out b); if (b != null) got = b; }
            Expect(bad, got == null, "a damaged world was handed on");
            // and the same world sent again whole is taken
            foreach (var d in all) { t2.Add(d, 100, out b); if (b != null) got = b; }
            Expect(bad, got != null && got.SequenceEqual(body), "not taken once it came whole");
            return bad;
        });
        Run("world_lane_damaged_is_sent_again", () =>
        {
            var bad = new List<string>();
            var body = new byte[6000]; for (int i = 0; i < body.Length; i++) body[i] = (byte)(i * 7);
            var send = new WorldSend(3, body); var take = new WorldTake(); byte[] got = null; bool hurt = false;
            for (long now = 0; now < 5000 && !send.Done; now += 20)
                foreach (var d in send.Due(now))
                {
                    if (!hurt) { d[100] ^= 1; hurt = true; }
                    var a = take.Add(d, now, out var b); if (b != null) got = b; if (a != null) send.Ack(a, now);
                }
            Expect(bad, send.Done && got != null && got.SequenceEqual(body), "a damaged world never came whole");
            return bad;
        });
        Run("world_lane_new_replaces_old", () =>
        {
            var bad = new List<string>();
            byte[] A = new byte[3000], B = new byte[3000]; for (int i = 0; i < 3000; i++) { A[i] = (byte)i; B[i] = (byte)(i * 3); }
            var sa = new WorldSend(1, A).Due(0); var sb = new WorldSend(2, B).Due(0);
            var take = new WorldTake(); byte[] b, got = null;
            take.Add(sa[0], 0, out b); take.Add(sb[0], 0, out b);
            foreach (var d in sa) { take.Add(d, 0, out b); if (b != null) bad.Add("the old one was handed on"); }
            foreach (var d in sb) { take.Add(d, 0, out b); if (b != null) got = b; }
            Expect(bad, got != null && got.SequenceEqual(B), "the new one wasn't handed on");
            return bad;
        });
        Run("world_unpack_capped", () =>
        {
            var bad = new List<string>();
            Expect(bad, WorldLane.Unpack(WorldLane.Pack(new string('a', WorldLane.MaxText + 10))) == null, "unpacked more than the cap");
            Expect(bad, WorldLane.Unpack(new byte[] { 1, 2, 3, 4 }) == null, "unpacked rubbish");
            Expect(bad, WorldLane.Unpack(WorldLane.Pack("é\nü")) == "é\nü", "text changed");
            return bad;
        });
        Run("world_asked_for", () =>
        {
            var bad = new List<string>();
            Expect(bad, WorldLane.AskedId("worldask 4294000001 1") == 4294000001u, "the stamp of our own ask");
            foreach (var t in new[] { "worldno 5 scene", "worldask", "worldask x 1", "worldask 99999999999 1", "door 5 1", "" })
                Expect(bad, WorldLane.AskedId(t) == 0, "not an ask: " + t);
            return bad;
        });
        Run("world_to_each_guest", () =>
        {
            // 2026-12-22, parties of up to 4: a world for each guest, in a file of its own; the state file's first two lines
            // stay what they were ("out" to friend 1, "in"), so nothing that reads it changes
            var bad = new List<string>();
            Expect(bad, CoopNet.WorldOutFile(1) == "coopnet_world_out.txt" && CoopNet.WorldOutFile(3) == "coopnet_world_out3.txt", CoopNet.WorldOutFile(3));
            Expect(bad, CoopNet.WorldStateText(new[] { "", "out 5 sent 2/2", "", "" }, "in 6 going 0/3") == "out 5 sent 2/2\nin 6 going 0/3\n", "two players");
            Expect(bad, CoopNet.WorldStateText(new[] { "", "", "out 7 going 1/2", "" }, "") == "\n\nout 7 going 1/2 to 2\n", "to friend 2");
            Expect(bad, CoopNet.WorldStateText(new[] { "", "", "", "" }, "") == "\n\n", "nothing");
            return bad;
        });
        Run("world_out_file", () =>
        {
            // Lua's file: "world <stamp>", the text, "end <stamp>"; half-written ones wait
            var bad = new List<string>();
            Expect(bad, WorldLane.ReadOut("world 12\nabc\ndef\nend 12\n", out var st, out var tx) && st == 12 && tx == "abc\ndef", "whole file not read");
            Expect(bad, !WorldLane.ReadOut("world 12\nabc\nde", out var s1, out var t1), "half a file read");
            Expect(bad, !WorldLane.ReadOut("world 12\nabc\nend 11\n", out var s2, out var t2), "another world's end taken");
            Expect(bad, !WorldLane.ReadOut("", out var s3, out var t3), "an empty file read");
            return bad;
        });
        Run("ev_out_old_run_file", () =>
        {
            // (audit 2026-12-18) Lua numbers its events from the clock. Up to v0.5.16 the number started again from 0 every
            // 11.57 days ((os.time() % 1000000) * 1000), and the plugin took the highest id in the file an EARLIER run of
            // the game left as "sent before": after such a moment every event of the new run was skipped, all run long.
            var bad = new List<string>();
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "cstest_evout_" + Guid.NewGuid().ToString("N"));
            System.IO.Directory.CreateDirectory(dir);
            try
            {
                var path = System.IO.Path.Combine(dir, "coopnet_ev_out.txt");
                var now = DateTime.UtcNow;
                // a file from an earlier run, with high ids: gone at the start, and this run's lower ids all go out
                System.IO.File.WriteAllText(path, "999999998001\told one\n999999998002\told two\n");
                System.IO.File.SetLastWriteTimeUtc(path, now.AddHours(-3));
                long last = CoopNet.EvOutStart(path, now.AddMinutes(-1));
                Expect(bad, last == 0, "an earlier run's file: the count doesn't start at 0 (" + last + ")");
                Expect(bad, !System.IO.File.Exists(path), "an earlier run's file is still there");
                var sent = CoopNet.EvOutNew(new[] { "5001\thello", "5002\tdoor 1" }, ref last);
                Expect(bad, sent.Count == 2 && sent[0] == "hello" && sent[1] == "door 1", "this run's events not sent: " + string.Join("|", sent));
                Expect(bad, CoopNet.EvOutNew(new[] { "5001\thello", "5002\tdoor 1", "5003\tx" }, ref last).Count == 1, "an event sent twice, or the new one not at all");
                // no file at the start: Lua's first lines are new (they were only noted before, if written before the first look)
                long none = CoopNet.EvOutStart(path, now.AddMinutes(-1));
                Expect(bad, none == 0, "no file: the count doesn't start at 0");
                // written in this run of the game (the plugin was reloaded): its lines were sent before, only later ones go out
                System.IO.File.WriteAllText(path, "7001\ta\n7002\tb\n");
                long re = CoopNet.EvOutStart(path, now.AddHours(-1));
                Expect(bad, re < 0 && System.IO.File.Exists(path), "this run's file was dropped at a reload");
                Expect(bad, CoopNet.EvOutNew(new[] { "7001\ta", "7002\tb" }, ref re).Count == 0 && re == 7002, "a reload sent the old lines again");
                Expect(bad, CoopNet.EvOutNew(new[] { "7002\tb", "7003\tc" }, ref re).Count == 1, "after a reload the next line isn't sent");
                // half lines and junk never count
                long l2 = 0;
                Expect(bad, CoopNet.EvOutNew(new[] { "x\ty", "\tz", "12", "13\tok\r" }, ref l2).SequenceEqual(new[] { "ok" }), "junk lines");
            }
            finally { try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        // audit 2026-12-18: what another player's packets may cost this game, and what a bad link loses
        Run("ev_take_oversized_event_dropped", () =>
        {
            // an event in pieces that never ends (every piece "more") grew without limit; over 64 KB it is dropped whole,
            // and the events after it come through
            var bad = new List<string>();
            var send = new EvSend(1, 0); var take = new EvTake();
            send.Add(U(new string('x', 200000)), 0);
            send.Add(U("after"), 0);
            var got = new List<string>();
            long now = 0;
            for (int i = 0; i < 400 && send.Waiting > 0; i++)
            {
                now += 300;
                foreach (var pkt in send.Due(7, now))
                {
                    var l = take.Take(pkt, out var run, out var g);
                    if (l == null) continue;
                    got.AddRange(l);
                    send.Ack(g, now);
                }
            }
            Expect(bad, send.Waiting == 0, "the sender still waits (" + send.Waiting + ")");
            Expect(bad, got.Count == 1 && got[0] == "after", "handed on: " + got.Count + " events, first " + (got.Count > 0 ? got[0].Length + " chars" : "-"));
            Expect(bad, take.TooLong == 1, "not counted as too long: " + take.TooLong);
            // one of 60000 bytes (a long list) still comes whole
            var s2 = new EvSend(1, 0); var t2 = new EvTake(); var g2 = new List<string>();
            var long1 = new string('y', 60000);
            s2.Add(U(long1), 0);
            for (int i = 0; i < 200 && s2.Waiting > 0; i++)
            {
                now += 300;
                foreach (var pkt in s2.Due(9, now)) { var l = t2.Take(pkt, out var run, out var g); if (l != null) { g2.AddRange(l); s2.Ack(g, now); } }
            }
            Expect(bad, g2.Count == 1 && g2[0] == long1, "a 60000-byte event didn't come whole");
            return bad;
        });
        Run("ev_whole_after_answered_pieces", () =>
        {
            // the first pieces of a long event were answered, then the friend stops saying R8K2: that event goes whole on
            // the reliable channel (TakeWhole made an event of its tail alone: the answered pieces were gone)
            var bad = new List<string>();
            var send = new EvSend(1, 0);
            send.Add(U(new string('a', 3000)), 0);      // 3 pieces
            send.Add(U("next one"), 0);
            send.Due(5, 10);
            send.Ack(2, 20);                            // pieces 1 and 2 are in
            Expect(bad, send.Base == 3, "the oldest event the friend still has to take: " + send.Base);
            var due = send.Due(5, 5000);                // only what isn't in yet goes again
            Expect(bad, due.Count == 1 && due[0][12] == 2 && CoopNet.GetU32(due[0], 8) == 3, "sent again: " + due.Count + " packets, " + (due.Count > 0 ? due[0][12] + " records from " + CoopNet.GetU32(due[0], 8) : "-"));
            var whole = send.TakeWhole();
            Expect(bad, whole.Count == 2 && whole[0] == new string('a', 3000) && whole[1] == "next one", "sent as whole events: " + string.Join("|", whole.Select(w => w.Length + ":" + w.Substring(0, Math.Min(8, w.Length)))));
            Expect(bad, send.Waiting == 0, "still waiting after going whole");
            // an event longer than the window of 256 pieces still gets through (answered pieces don't fill the window)
            var s3 = new EvSend(1, 0); var t3 = new EvTake(); var g3 = new List<string>();
            var big = new string('b', 60000) ;
            for (int i = 0; i < 6; i++) s3.Add(U(big + i), 0);      // 6 x 51 pieces
            long now = 0;
            for (int i = 0; i < 600 && s3.Waiting > 0; i++)
            {
                now += 300;
                var pk = s3.Due(11, now);
                for (int j = 0; j < pk.Count; j += 2) { var l = t3.Take(pk[j], out var run, out var g); if (l != null) { g3.AddRange(l); s3.Ack(g, now); } }   // every 2nd packet lost
            }
            Expect(bad, g3.Count == 6 && g3[5] == big + 5 && s3.Waiting == 0, "6 long events with half the packets lost: " + g3.Count + " came, " + s3.Waiting + " waiting");
            return bad;
        });
        Run("ev_old_way_only_when_never_quick", () =>
        {
            var bad = new List<string>();
            Expect(bad, !CoopNet.EvOldWayNow(false, 0, 2999) && CoopNet.EvOldWayNow(false, 0, 3000), "a friend that never said R8K2: the reliable channel after 3 s");
            // one that did and went quiet (a gap in the link): its events wait; the old way only once it gave up answering
            Expect(bad, !CoopNet.EvOldWayNow(true, 10001, 600000), "10 s without R8K2 from a friend that takes quick ones: everything went out again on the reliable channel");
            Expect(bad, !CoopNet.EvOldWayNow(true, 30000, 600000) && CoopNet.EvOldWayNow(true, 30001, 600000), "30 s without it: the old way (another plugin took its place)");
            // the same friend back after a long while: its plugin gets its 3 s to say so again
            Expect(bad, !CoopNet.EvOldWayNow(true, 900000, 1000) && CoopNet.EvOldWayNow(true, 900000, 3000), "a friend back after 15 min: no 3 s to say R8K2");
            return bad;
        });
        Run("ev_in_keeps_what_matters", () =>
        {
            // over 400 waiting for Lua (a long load while the friend fights): the oldest went, whatever it was, with no count.
            // Now: first the ones Lua took, then a state line a later one replaces (hp, ehp <id>), then sounds and shots;
            // only then the oldest, counted as lost
            var bad = new List<string>();
            var l = new List<(long n, long t, string text)>();
            long n = 0;
            l.Add((++n, 0, "door 5 1")); l.Add((++n, 0, "ekill a/b")); l.Add((++n, 0, "@2 hp 0.50"));
            for (int i = 0; i < 250; i++) { l.Add((++n, 0, "wsnd 1 2 3")); l.Add((++n, 0, "ehp x/y " + (900 - i) + ".5")); }
            int lost = CoopNet.EvInTrim(l, 400, 0);
            Expect(bad, l.Count == 400, "kept " + l.Count);
            Expect(bad, l[0].text == "door 5 1" && l[1].text == "ekill a/b" && l[2].text == "@2 hp 0.50", "the door, the kill or the only health line went: " + l[0].text + " / " + l[1].text + " / " + l[2].text);
            Expect(bad, l.Count(e => e.text.StartsWith("ehp")) == 147 && l.Count(e => e.text.StartsWith("wsnd")) == 250, "not the replaced enemy health lines first: ehp " + l.Count(e => e.text.StartsWith("ehp")) + " wsnd " + l.Count(e => e.text.StartsWith("wsnd")));
            Expect(bad, l[l.Count - 1].text == "ehp x/y 651.5", "the newest enemy health went: " + l[l.Count - 1].text);
            Expect(bad, lost == 0, "counted as lost: " + lost);
            Expect(bad, l.Select(e => e.n).SequenceEqual(l.Select(e => e.n).OrderBy(x => x)), "out of order");
            // another enemy's, another friend's line isn't "replaced" by this one
            var o = new List<(long n, long t, string text)> { (1, 0, "door 1 1"), (2, 0, "ehp a/b 5.0"), (3, 0, "ehp a/c 5.0"), (4, 0, "@2 ehp a/b 4.0"), (5, 0, "hp 0.3"), (6, 0, "@2 hp 0.2"), (7, 0, "ehp a/b 3.0") };
            lost = CoopNet.EvInTrim(o, 6, 0);
            Expect(bad, o.Count == 6 && o[0].n == 1 && o[1].n == 3 && lost == 0, "which line a later one replaces: " + string.Join(",", o.Select(e => e.n)) + " lost " + lost);
            // then sounds and shots
            var m = new List<(long n, long t, string text)> { (1, 0, "door 9 1") };
            for (int i = 2; i <= 451; i++) m.Add((i, 0, i % 2 == 0 ? "wsnd 4 5 6" : "wshot 1"));
            lost = CoopNet.EvInTrim(m, 400, 0);
            Expect(bad, m.Count == 400 && m[0].text == "door 9 1" && m[1].n == 53 && lost == 0, "sounds and shots not before the rest: first " + m[0].text + ", then " + m[1].n + ", lost " + lost);
            // ones Lua already took go before anything else
            var a = new List<(long n, long t, string text)>();
            for (int i = 1; i <= 410; i++) a.Add((i, 0, "door " + i + " 1"));
            lost = CoopNet.EvInTrim(a, 400, 50);
            Expect(bad, a.Count == 400 && a[0].n == 11 && lost == 0, "taken ones not dropped first: first " + a[0].n + " lost " + lost);
            // nothing else to drop: the oldest, counted
            var d = new List<(long n, long t, string text)>();
            for (int i = 1; i <= 405; i++) d.Add((i, 0, "door " + i + " 1"));
            lost = CoopNet.EvInTrim(d, 400, 0);
            Expect(bad, d.Count == 400 && d[0].n == 6 && lost == 5, "the oldest not dropped and counted: first " + d[0].n + " lost " + lost);
            return bad;
        });
        Run("world_only_the_asked_one", () =>
        {
            var bad = new List<string>();
            Expect(bad, !CoopNet.WorldWanted(0, 0), "a world nobody asked for (id 0) is taken");
            Expect(bad, CoopNet.WorldWanted(77, 77) && !CoopNet.WorldWanted(77, 78), "the asked one");
            // a world that came whole isn't started over by parts with another sum (each one unpacked and written to disk)
            var A = Bytes(900); var B = Bytes(901);
            var take = new WorldTake(); byte[] got = null; int wholes = 0;
            foreach (var pk in new WorldSend(4, A).Due(0)) { take.Add(pk, 0, out var b1); if (b1 != null) { got = b1; wholes++; } }
            Expect(bad, take.Whole && got != null && got.SequenceEqual(A), "the first world didn't come whole");
            foreach (var pk in new WorldSend(4, B).Due(0)) { var ans = take.Add(pk, 0, out var b2); if (b2 != null) wholes++; Expect(bad, ans == null, "a part of another body with the same id was answered"); }
            Expect(bad, wholes == 1 && take.Whole, "a second world with the same id was taken (" + wholes + ")");
            // the next asked world (another id) is taken as before
            foreach (var pk in new WorldSend(5, B).Due(0)) { take.Add(pk, 0, out var b3); if (b3 != null) { got = b3; wholes++; } }
            Expect(bad, wholes == 2 && got.SequenceEqual(B), "the next world (a new id) wasn't taken");
            return bad;
        });
        Run("names_carry_no_markup", () =>
        {
            var bad = new List<string>();
            Expect(bad, CoopNet_Short("<COLOR FF0000>Bob</COLOR>", 32) == "COLOR FF0000Bob/COLOR", "tags kept: " + CoopNet_Short("<COLOR FF0000>Bob</COLOR>", 32));
            Expect(bad, CoopNet_Short("<>", 32) == "-", "only tags: " + CoopNet_Short("<>", 32));
            Expect(bad, CoopNet_Short("Ana <3", 32) == "Ana 3", "a heart: " + CoopNet_Short("Ana <3", 32));
            return bad;
        });
        Run("samples_with_wild_numbers_refused", () =>
        {
            var bad = new List<string>();
            Expect(bad, CoopNet.SaneSample(12.5, 100f, -34f, 91f, 0f, 0.7f, 0f, 0.7f, 33.5f, 1.2f, -0.4f), "an ordinary sample refused");
            Expect(bad, !CoopNet.SaneSample(1, float.NaN, 0, 0, 0, 0, 0, 1, 0, 0, 0), "NaN position");
            Expect(bad, !CoopNet.SaneSample(1, 0, float.PositiveInfinity, 0, 0, 0, 0, 1, 0, 0, 0), "infinite position");
            Expect(bad, !CoopNet.SaneSample(1, 1e30f, 0, 0, 0, 0, 0, 1, 0, 0, 0), "a position 1e30 m away");
            Expect(bad, !CoopNet.SaneSample(1, 0, 0, 0, float.NaN, 0, 0, 1, 0, 0, 0), "NaN turn");
            Expect(bad, !CoopNet.SaneSample(1, 0, 0, 0, 0, 0, 0, 1, float.NaN, 0, 0), "NaN frame");
            Expect(bad, !CoopNet.SaneSample(1, 0, 0, 0, 0, 0, 0, 1, 0, float.NegativeInfinity, 0), "infinite look");
            Expect(bad, !CoopNet.SaneSample(double.NaN, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0), "NaN time");
            return bad;
        });
        Run("config_damaged_file", () =>
        {
            // a config cut off by a crash mid-write stopped co-op for good ("start failed" at every launch)
            var bad = new List<string>();
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "cstest_cfg_" + Guid.NewGuid().ToString("N"));
            System.IO.Directory.CreateDirectory(dir);
            try
            {
                var path = System.IO.Path.Combine(dir, "coopnet_config.json");
                System.IO.File.WriteAllText(path, "{ \"mode\": \"steam\", \"peerSte");
                string text = null;
                try { text = CoopNet.LoadConfigText(path); } catch (Exception e) { bad.Add("threw " + e.GetType().Name); }
                Expect(bad, text != null && text.Contains("\"steam\"") && System.Text.Json.JsonDocument.Parse(text) != null, "a cut file didn't give a usable config (steam mode): " + text);
                Expect(bad, System.IO.Directory.GetFiles(dir, "coopnet_config.json.bad*").Length == 1, "the damaged file wasn't kept aside");
                System.IO.File.WriteAllText(path, "{ \"mode\": \"steam\", \"sendHz\": 30 }");
                Expect(bad, CoopNet.LoadConfigText(path).Contains("30"), "a good file changed");
                System.IO.File.WriteAllText(path, "");
                Expect(bad, CoopNet.LoadConfigText(path).Contains("\"steam\""), "an empty file");
            }
            finally { try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        Run("rx_write_while_lua_reads_it", () =>
        {
            // playtest 2026-12-19: ~28000 "io error ... Access to the path is denied" in 1.5 h in the owner's game, every
            // one ending that pass's quick loop (our moves and Steam's packets waited for the next pass). Lua reads
            // coopnet_rx.txt 30 times a second; while it has the file open, replacing it is refused. That's no error:
            // the write waits (what was new is kept) for the next quick step, and the rest of the step goes on.
            var bad = new List<string>();
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "cstest_rxbusy_" + Guid.NewGuid().ToString("N"));
            System.IO.Directory.CreateDirectory(dir);
            try
            {
                var path = System.IO.Path.Combine(dir, "rx.txt");
                System.IO.File.WriteAllText(path, "old\n");
                CoopNet.OnPacket(U("R8E1door 88 1"), "t", 1);
                long busy0 = CoopNet.RxBusy;
                using (var held = new System.IO.FileStream(path, System.IO.FileMode.Open, System.IO.FileAccess.Read, System.IO.FileShare.ReadWrite))
                {
                    try { CoopNet.WriteRxIfDirty(path); }
                    catch (Exception e) { bad.Add("a write while Lua reads threw " + e.GetType().Name); }
                }
                Expect(bad, CoopNet.RxBusy == busy0 + 1, "the refused write wasn't counted as a wait (" + (CoopNet.RxBusy - busy0) + ")");
                CoopNet.WriteRxIfDirty(path);
                Expect(bad, System.IO.File.ReadAllText(path).Contains("door 88 1"), "what was new was lost after the refused write");
            }
            finally { try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        Run("rx_says_who_is_in_which_slot", () =>
        {
            // 2026-12-22, parties of up to 4: Lua keeps a friend's things by slot, so it has to know when a slot's friend is
            // another one, or gone. "@P <slot> <id>" for each, "@P 0 -" always (an older CoopNet has neither)
            var bad = new List<string>();
            var udp = new System.Net.IPEndPoint[4];
            Expect(bad, CoopNet.PartyLines(true, new ulong[] { 0, 11, 0, 33 }, udp) == "@P 0 -\n@P 1 11\n@P 3 33\n", "steam: " + CoopNet.PartyLines(true, new ulong[] { 0, 11, 0, 33 }, udp));
            udp[1] = new System.Net.IPEndPoint(System.Net.IPAddress.Loopback, 27973);
            Expect(bad, CoopNet.PartyLines(false, new ulong[] { 0, 11, 0, 33 }, udp) == "@P 0 -\n@P 1 127.0.0.1:27973\n", "udp: " + CoopNet.PartyLines(false, new ulong[4], udp));
            Expect(bad, CoopNet.PartyLines(true, new ulong[4], udp) == "@P 0 -\n", "nobody");
            // friends 2 and 3 of the config without a session (old entries, online or not): a pair stays a pair
            Expect(bad, CoopNet.PartyLines(true, new ulong[] { 0, 11, 22, 33 }, udp, null, false) == "@P 0 -\n@P 1 11\n", "no session: friend 1 alone");
            Expect(bad, CoopNet.PartyLines(true, new ulong[] { 0, 11, 0, 0 }, udp, "7") == "@P 0 7\n@P 1 11\n", "our own id");
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "cstest_rxp_" + Guid.NewGuid().ToString("N"));
            System.IO.Directory.CreateDirectory(dir);
            try
            {
                var path = System.IO.Path.Combine(dir, "rx.txt");
                CoopNet.OnPacket(U("R8E1door 66 1"), "t", 1);
                CoopNet.WriteRxIfDirty(path);
                var l = System.IO.File.ReadAllText(path).Split('\n');
                Expect(bad, l.Length > 2 && l[0].StartsWith("@R ") && l[1] == "@P 0 -", "the file starts: " + l[0] + " / " + (l.Length > 1 ? l[1] : ""));
            }
            finally { try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        Run("link_files_written_in_place", () =>
        {
            // 2026-12-22: opening a file costs the game 0.6 ms, 60 times a second. The two files between Lua and CoopNet are kept
            // open by both and written in place: "L <n> <bytes>", the text, "E <n>"; the reader takes a new n, whole ones only.
            var bad = new List<string>();
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "cstest_link_" + Guid.NewGuid().ToString("N"));
            System.IO.Directory.CreateDirectory(dir);
            try
            {
                var path = System.IO.Path.Combine(dir, "tx.dat");
                System.IO.File.WriteAllText(path, "L 5 3\nold\nE 5\n");
                using var link = new CoopNet.LinkFile(path);
                Expect(bad, link.Take() == null && new System.IO.FileInfo(path).Length == 0, "what a session before left was taken");
                using var lua = new System.IO.FileStream(path, System.IO.FileMode.Open, System.IO.FileAccess.ReadWrite, System.IO.FileShare.ReadWrite, 1);
                void Raw(string s) { lua.Position = 0; var b = System.Text.Encoding.UTF8.GetBytes(s); lua.Write(b, 0, b.Length); lua.Flush(); }
                Raw("L 1 7\nS 1 é\n\nE 1\n");
                Expect(bad, link.Take() == "S 1 é\n", "the first one wasn't taken whole");
                Expect(bad, link.Take() == null, "taken twice");
                Raw("L 2 3\nabc\nE 2\n");                             // shorter: the rest of the longer one is still behind it
                Expect(bad, link.Take() == "abc", "a shorter one after a longer one");
                Raw("L 3 3\nab");                                       // caught halfway: its end is the old one's
                Expect(bad, link.Take() == null, "a torn one was taken");
                Raw("L 3 3\nabd\nE 3\n");
                Expect(bad, link.Take() == "abd", "the whole one after a torn one");
                Raw("L 1 2\nhi\nE 1\n");                               // Lua's count started again
                Expect(bad, link.Take() == "hi", "a count that started again");
                Raw("L 9 999999999\nx"); Expect(bad, link.Take() == null, "a nonsense length");
                Raw("L 9 -4\nx"); Expect(bad, link.Take() == null, "a negative length");
                Raw("garbage"); Expect(bad, link.Take() == null, "garbage");
                var big = new string('b', 50000);
                Raw("L 10 50000\n" + big + "\nE 10\n"); Expect(bad, link.Take() == big, "a long one");
                // our side
                var rx = System.IO.Path.Combine(dir, "rx.dat");
                using var ours = new CoopNet.LinkFile(rx);
                string Read() { using var r = new System.IO.StreamReader(new System.IO.FileStream(rx, System.IO.FileMode.Open, System.IO.FileAccess.Read, System.IO.FileShare.ReadWrite | System.IO.FileShare.Delete)); return r.ReadToEnd(); }
                ours.Write("héllo\n");
                Expect(bad, Read() == "L 1 7\nhéllo\n\nE 1\n", "written as " + Read().Replace("\n", "|"));
                ours.Write("x");
                Expect(bad, Read().StartsWith("L 2 1\nx\nE 2\n"), "written in place as " + Read().Replace("\n", "|"));
                ours.Write(new string('c', 200000)); ours.Write("y");
                Expect(bad, new System.IO.FileInfo(rx).Length < 1000, "a burst's length kept for good");
                // received things go there; the old file only while Lua reads that
                var old = System.IO.Path.Combine(dir, "rx.txt");
                CoopNet.OnPacket(U("R8E1door 99 1"), "t", 1);
                CoopNet.WriteRxIfDirty(old, ours, true);
                Expect(bad, Read().Contains("door 99 1") && System.IO.File.ReadAllText(old).Contains("door 99 1"), "both");
                System.IO.File.Delete(old);
                CoopNet.OnPacket(U("R8E1door 98 1"), "t", 1);
                CoopNet.WriteRxIfDirty(old, ours, false);
                Expect(bad, Read().Contains("door 98 1") && !System.IO.File.Exists(old), "the link alone");
            }
            finally { try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        Run("ev_out_in_place", () =>
        {
            // 2026-12-23: every event Lua sent opened and rewrote coopnet_ev_out.txt: 5 ms of a frame each. The same lines go through a
            // kept-open file now (coopnet_ev_out.dat). It is emptied when this plugin starts, so where the count goes on comes from the
            // mark left in the .txt: a CoopNet started again in this run, of any version, notes it and sends only what is newer.
            var bad = new List<string>();
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "cstest_evdat_" + Guid.NewGuid().ToString("N"));
            System.IO.Directory.CreateDirectory(dir);
            try
            {
                var path = System.IO.Path.Combine(dir, "coopnet_ev_out.dat");
                var txt = System.IO.Path.Combine(dir, "coopnet_ev_out.txt");
                CoopNet.EvMark(txt, 7002);
                long last = CoopNet.EvOutStart(txt, DateTime.UtcNow.AddHours(-1));
                Expect(bad, last == -1, "the mark isn't seen as this run's: " + last);
                var none = CoopNet.EvOutNew(System.IO.File.ReadAllText(txt).TrimEnd('\n').Split('\n'), ref last);
                Expect(bad, none.Count == 0 && last == 7002, "the mark: sent " + none.Count + ", goes on from " + last);
                Expect(bad, CoopNet.EvOutNew(new[] { "7001\ta", "7002\tb", "7003\tc" }, ref last).SequenceEqual(new[] { "c" }), "Lua's kept lines sent again");
                Expect(bad, CoopNet.EvOutStart(txt, DateTime.UtcNow.AddHours(1)) == 0 && !System.IO.File.Exists(txt), "an earlier run's mark is kept");
                // Lua is told that it is read (after the "@P" lines): an older CoopNet says nothing, and Lua keeps to the .txt
                var rx = System.IO.Path.Combine(dir, "rx.dat");
                using var ours = new CoopNet.LinkFile(rx);
                string Read() { using var r = new System.IO.StreamReader(new System.IO.FileStream(rx, System.IO.FileMode.Open, System.IO.FileAccess.Read, System.IO.FileShare.ReadWrite)); return r.ReadToEnd(); }
                CoopNet.OnPacket(U("R8E1door 97 1"), "t", 1);
                CoopNet.WriteRxIfDirty(System.IO.Path.Combine(dir, "rx.txt"), ours, false);
                Expect(bad, !Read().Contains("\n@O 1\n"), "told without the file");
                CoopNet.OpenEvLink(path);
                CoopNet.OnPacket(U("R8E1door 96 1"), "t", 1);
                CoopNet.WriteRxIfDirty(System.IO.Path.Combine(dir, "rx.txt"), ours, false);
                var head = Read();
                Expect(bad, head.Contains("\n@O 1\n") && head.IndexOf("\n@O 1\n") < head.IndexOf("@V") && head.IndexOf("\n@O 1\n") > head.IndexOf("@P 0"), "not told: " + head.Substring(0, Math.Min(80, head.Length)).Replace("\n", "|"));
                CoopNet.CloseLink();
            }
            finally { CoopNet.CloseLink(); try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        Run("link_file_written_while_read", () =>
        {
            // 2026-12-22 (review): a text written over the one being read must never come out as half of each. One side writes
            // texts of one letter each, of every length, as fast as it can; all the other side takes must be of one letter.
            var bad = new List<string>();
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "cstest_race_" + Guid.NewGuid().ToString("N"));
            System.IO.Directory.CreateDirectory(dir);
            try
            {
                var path = System.IO.Path.Combine(dir, "tx.dat");
                using var link = new CoopNet.LinkFile(path);
                using var lua = new System.IO.FileStream(path, System.IO.FileMode.Open, System.IO.FileAccess.ReadWrite, System.IO.FileShare.ReadWrite, 1);
                bool stop = false;
                var writer = new System.Threading.Thread(() =>
                {
                    var rnd = new Random(7);
                    for (long n = 1; !System.Threading.Volatile.Read(ref stop); n++)
                    {
                        int len = rnd.Next(1, 30000);
                        var b = System.Text.Encoding.ASCII.GetBytes("L " + n + " " + len + "\n" + new string((char)('a' + n % 26), len) + "\nE " + n + "\n");
                        lua.Position = 0;
                        for (int at = 0; at < b.Length; at += 4096) { lua.Write(b, at, Math.Min(4096, b.Length - at)); lua.Flush(); }   // (as Lua's buffer goes out)
                    }
                });
                writer.Start();
                int taken = 0, mixed = 0;
                var t = System.Diagnostics.Stopwatch.StartNew();
                while (t.ElapsedMilliseconds < 3000)
                {
                    var s = link.Take();
                    if (s == null) continue;
                    taken++;
                    if (s.Length > 0 && s.Trim(s[0]).Length > 0) mixed++;
                }
                System.Threading.Volatile.Write(ref stop, true); writer.Join();
                Expect(bad, taken > 20, "only " + taken + " texts came through");
                Expect(bad, mixed == 0, mixed + " of " + taken + " texts were half one, half another");
            }
            finally { try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        Run("rx_write_retried_and_oversized_dropped", () =>
        {
            var bad = new List<string>();
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "cstest_rx_" + Guid.NewGuid().ToString("N"));
            System.IO.Directory.CreateDirectory(dir);
            try
            {
                // a write that failed (the folder isn't there) lost what was new: the event was only written with the next one
                CoopNet.OnPacket(U("R8E1door 77 1"), "t", 1);
                try { CoopNet.WriteRxIfDirty(System.IO.Path.Combine(dir, "nodir", "rx.txt")); bad.Add("no error for a folder that isn't there"); } catch (Exception) { }
                var good = System.IO.Path.Combine(dir, "rx.txt");
                CoopNet.WriteRxIfDirty(good);
                Expect(bad, System.IO.File.Exists(good) && System.IO.File.ReadAllText(good).Contains("door 77 1"), "after a failed write the event wasn't written at the next pass");
                // an event or a snapshot of 70000 bytes from the friend isn't kept (64 KB at most; ours are far smaller)
                CoopNet.OnPacket(U("R8E1" + new string('z', 70000)), "t", 1);
                CoopNet.OnPacket(U("R8E1ok event 123"), "t", 1);
                CoopNet.OnPacket(U("R8S1" + new string('q', 70000)), "t", 1);
                CoopNet.WriteRxIfDirty(good);
                var text = System.IO.File.ReadAllText(good);
                Expect(bad, !text.Contains(new string('z', 1000)), "a 70000-byte event kept");
                Expect(bad, text.Contains("ok event 123"), "the event after it lost");
                Expect(bad, !text.Contains(new string('q', 1000)), "a 70000-byte snapshot kept");
                CoopNet.OnPacket(U("R8S1" + new string('s', 20000)), "t", 1);
                CoopNet.WriteRxIfDirty(good);
                Expect(bad, System.IO.File.ReadAllText(good).Contains(new string('s', 20000)), "a 20000-byte snapshot (an older version's) dropped");
            }
            finally { try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        Run("ready_not_carried_into_the_next_session", () =>
        {
            // (review 2026-12-21) Ready, leave, join another: "ready 1" was put on again on entry, until Lua's "ready 0" came
            // seconds later; a host who started in that time was told everyone was ready, and the guest didn't follow
            var (f, s) = Make(); var bad = new List<string>();
            s.Command("me look rose");
            Hosting(f, s, "public", L1);
            s.Command("me ready 1");
            s.Command("leave");
            Hosting(f, s, "public", L2);
            Expect(bad, f.GetLobbyMemberData(L2, f.SelfId, "ready") != "1", "ready in the next session '" + f.GetLobbyMemberData(L2, f.SelfId, "ready") + "'");
            Expect(bad, f.GetLobbyMemberData(L2, f.SelfId, "look") == "rose", "look in the next session '" + f.GetLobbyMemberData(L2, f.SelfId, "look") + "'");
            return bad;
        });
        Run("game_in_state", () =>
        {
            // (2026-12-22, the Mercenaries lobby) what the session plays - "story", "rose", "merc <stage>" - is its host's
            // word, in the lobby's data; a host that never said one: "-"
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "public", L1);
            Expect(bad, Get(Kv(s.StateText()), "game") == "-", "unsaid '" + Get(Kv(s.StateText()), "game") + "'");
            int c0 = s.Changes;
            s.Command("data game merc 1");
            Expect(bad, f.GetLobbyData(L1, "game") == "merc 1", "lobby data '" + f.GetLobbyData(L1, "game") + "'");
            s_now += 1.1; s.Tick();
            Expect(bad, Get(Kv(s.StateText()), "game") == "merc 1", "game '" + Get(Kv(s.StateText()), "game") + "'");
            Expect(bad, s.Changes == c0 + 1, "changes " + (s.Changes - c0));
            s.Command("leave");
            Expect(bad, Get(Kv(s.StateText()), "game") == "-", "after leaving '" + Get(Kv(s.StateText()), "game") + "'");
            // (the next session starts as the story until its host says otherwise)
            Hosting(f, s, "public", L2);
            Expect(bad, f.GetLobbyData(L2, "game") is "" or "-", "next session '" + f.GetLobbyData(L2, "game") + "'");
            return bad;
        });
        Run("host_chapter_in_state", () =>
        {
            // (review 2026-12-21) a guest in the lobby must know that the host plays already: the lobby's "chapter" ("-" at
            // the menu) in the state text, and a change of it counted
            var (f, s) = Make(); var bad = new List<string>();
            Hosting(f, s, "public", L1);
            Expect(bad, Get(Kv(s.StateText()), "chapter") == "-", "chapter at the menu '" + Get(Kv(s.StateText()), "chapter") + "'");
            int c0 = s.Changes;
            f.SetLobbyData(L1, "chapter", "Chapter 2-1");
            s_now += 1.1; s.Tick();
            Expect(bad, Get(Kv(s.StateText()), "chapter") == "Chapter 2-1", "chapter '" + Get(Kv(s.StateText()), "chapter") + "'");
            Expect(bad, s.Changes == c0 + 1, "changes " + (s.Changes - c0));
            s.Command("leave");
            Expect(bad, Get(Kv(s.StateText()), "chapter") == "-", "chapter after leaving '" + Get(Kv(s.StateText()), "chapter") + "'");
            return bad;
        });
        Run("busy_file_is_no_error_and_no_loss", () =>
        {
            // (review 2026-12-21) the session's state was marked written before the write, and a file Lua had open just then
            // ("Access to the path is denied") lost it until the next change
            var bad = new List<string>();
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "cstest_busy_" + Guid.NewGuid().ToString("N"));
            System.IO.Directory.CreateDirectory(dir);
            try
            {
                var path = System.IO.Path.Combine(dir, "session.txt");
                System.IO.File.WriteAllText(path, "old");
                using (var held = new System.IO.FileStream(path, System.IO.FileMode.Open, System.IO.FileAccess.Read, System.IO.FileShare.ReadWrite))
                    Expect(bad, !CoopNet.TryWriteFile(path, "new"), "said written while the file was held");
                Expect(bad, System.IO.File.ReadAllText(path) == "old", "the held file changed");
                Expect(bad, CoopNet.TryWriteFile(path, "new") && System.IO.File.ReadAllText(path) == "new", "not written once free");
                try { CoopNet.TryWriteFile(System.IO.Path.Combine(dir, "nodir", "x.txt"), "x"); bad.Add("no error for a folder that isn't there"); } catch (Exception) { }
            }
            finally { try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        Run("backup_whole_or_not_at_all", () =>
        {
            // (review 2026-12-21) a copy of the saves that failed halfway stayed, and counted toward the ones kept
            var bad = new List<string>();
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "cstest_bak_" + Guid.NewGuid().ToString("N"));
            var from = System.IO.Path.Combine(dir, "remote"); var root = System.IO.Path.Combine(dir, "save_backups");
            System.IO.Directory.CreateDirectory(System.IO.Path.Combine(from, "win64_save"));
            try
            {
                System.IO.File.WriteAllText(System.IO.Path.Combine(from, "a.bin"), "a");
                System.IO.File.WriteAllText(System.IO.Path.Combine(from, "win64_save", "b.bin"), "b");
                Expect(bad, CoopNet.CopySaves(from, root, "20260101_000001_x", 2) == 2, "files copied");
                CoopNet.CopySaves(from, root, "20260101_000002_x", 2);
                using (var held = new System.IO.FileStream(System.IO.Path.Combine(from, "win64_save", "b.bin"), System.IO.FileMode.Open, System.IO.FileAccess.ReadWrite, System.IO.FileShare.None))
                    try { CoopNet.CopySaves(from, root, "20260101_000003_x", 2); bad.Add("no error for a save that can't be read"); } catch (Exception) { }
                var names = System.IO.Directory.GetDirectories(root).Select(System.IO.Path.GetFileName).OrderBy(x => x).ToArray();
                Expect(bad, string.Join(",", names) == "20260101_000001_x,20260101_000002_x", "after a failed copy: " + string.Join(",", names));
                CoopNet.CopySaves(from, root, "20260101_000004_x", 2);
                names = System.IO.Directory.GetDirectories(root).Select(System.IO.Path.GetFileName).OrderBy(x => x).ToArray();
                Expect(bad, string.Join(",", names) == "20260101_000002_x,20260101_000004_x", "the newest two kept: " + string.Join(",", names));
                Expect(bad, System.IO.File.ReadAllText(System.IO.Path.Combine(root, "20260101_000004_x", "win64_save", "b.bin")) == "b", "the copy's content");
            }
            finally { try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        // Parties of up to 4 (2026-12-22) ------------------------------------------------------------------------------
        // the test build for 4: games of v0.80 (two players, linked to the owner alone) must neither find nor list these sessions
        Run("party_cap_is_four_and_a_version_of_its_own", () =>
        {
            var bad = new List<string>();
            Expect(bad, CoopSession.MaxMembers == 4, "sessions are for " + CoopSession.MaxMembers + ", not 4");
            var v = typeof(CoopNet).GetField("Version", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Public | System.Reflection.BindingFlags.Static);
            Expect(bad, v != null && (string)v.GetRawConstantValue() != "0.80", "the plugin still calls itself 0.80: two-player games would find a party of 4");
            return bad;
        });
        Run("slots_hold_still", () =>
        {
            // a friend keeps their slot as long as they're in the session; a leaver leaves a hole, the next one takes it
            var bad = new List<string>();
            ulong[] now = { 0, 0, 0, 0 };
            void Step(string what, ulong[] members, ulong first, ulong[] want, int[] changedWant)
            {
                var next = SlotMap.Assign(now, members, first, out var changed);
                Expect(bad, next.SequenceEqual(want), what + ": slots " + string.Join(",", next));
                Expect(bad, changed.SequenceEqual(changedWant), what + ": changed " + string.Join(",", changed));
                now = next;
            }
            Step("one comes", new[] { Pal }, 0, new ulong[] { 0, Pal, 0, 0 }, new[] { 1 });
            Step("a second", new[] { Pal, Old }, 0, new ulong[] { 0, Pal, Old, 0 }, new[] { 2 });
            Step("a third, listed first by Steam", new[] { Shy, Old, Pal }, 0, new ulong[] { 0, Pal, Old, Shy }, new[] { 3 });
            Step("nothing new", new[] { Old, Pal, Shy }, 0, new ulong[] { 0, Pal, Old, Shy }, new int[0]);
            Step("the first leaves", new[] { Old, Shy }, 0, new ulong[] { 0, 0, Old, Shy }, new[] { 1 });
            Step("another takes the hole", new[] { Old, Shy, Idle }, 0, new ulong[] { 0, Idle, Old, Shy }, new[] { 1 });
            Step("a fifth player finds no room", new[] { Old, Shy, Idle, Stranger }, 0, new ulong[] { 0, Idle, Old, Shy }, new int[0]);
            Step("swapped at the same count", new[] { Old, Shy, Pal }, 0, new ulong[] { 0, Pal, Old, Shy }, new[] { 1 });
            Step("all gone", new ulong[0], 0, new ulong[] { 0, 0, 0, 0 }, new[] { 1, 2, 3 });
            return bad;
        });
        Run("slots_host_is_first_for_guests", () =>
        {
            // on a guest slot 1 is the host, always; it stays empty rather than hold another guest
            var bad = new List<string>();
            var a = SlotMap.Assign(new ulong[] { 0, 0, 0, 0 }, new[] { Old, Pal, Shy }, Pal, out var c1);
            Expect(bad, a.SequenceEqual(new ulong[] { 0, Pal, Old, Shy }), "host first: " + string.Join(",", a));
            var b = SlotMap.Assign(new ulong[] { 0, 0, 0, 0 }, new[] { Old }, Pal, out var c2);
            Expect(bad, b.SequenceEqual(new ulong[] { 0, 0, Old, 0 }), "the host not listed yet: slot 1 stays free: " + string.Join(",", b));
            var d = SlotMap.Assign(b, new[] { Old, Pal }, Pal, out var c3);
            Expect(bad, d.SequenceEqual(new ulong[] { 0, Pal, Old, 0 }) && c3.SequenceEqual(new[] { 1 }), "then the host: " + string.Join(",", d) + " changed " + string.Join(",", c3));
            var e = SlotMap.Assign(new ulong[] { 0, Old, 0, 0 }, new[] { Old, Pal }, Pal, out var c4);
            Expect(bad, e.SequenceEqual(new ulong[] { 0, Pal, Old, 0 }), "a guest found in the host's place moves: " + string.Join(",", e));
            var f = SlotMap.Assign(new ulong[] { 0, 0, 0, 0 }, new[] { Pal, Pal, 0UL }, Pal, out var c5);
            Expect(bad, f.SequenceEqual(new ulong[] { 0, Pal, 0, 0 }), "twice in the list, and a nobody: " + string.Join(",", f));
            return bad;
        });
        Run("session_links_everyone", () =>
        {
            var bad = new List<string>();
            int cap = CoopSession.MaxMembers;
            try
            {
                CoopSession.MaxMembers = 4;
                var (f, s) = Make();
                Hosting(f, s, "public", L1);
                Expect(bad, f.Created.Value.max == 4, "the lobby is made for " + f.Created.Value.max);
                Expect(bad, s.LinkPeers.Count == 0, "alone: " + string.Join(",", s.LinkPeers));
                f.Members[L1].Add(Pal); f.Members[L1].Add(Old);
                s_now += 1.1; s.Tick();
                Expect(bad, s.LinkPeers.SequenceEqual(new[] { Pal, Old }), "host: " + string.Join(",", s.LinkPeers));
                Expect(bad, s.LinkFirst == 0, "a host keeps no slot for anyone: " + s.LinkFirst);
                int n = s.Changes;
                f.Members[L1].Remove(Pal); f.Members[L1].Add(Shy);              // one leaves, another comes: the same count
                s_now += 1.1; s.Tick();
                Expect(bad, s.LinkPeers.SequenceEqual(new[] { Old, Shy }), "swapped: " + string.Join(",", s.LinkPeers));
                Expect(bad, s.Changes > n, "and said so");
                var (g, t) = Make();
                t.Command("join " + L2);
                g.Owners[L2] = Pal; g.Members[L2] = new List<ulong> { Old, Pal, g.SelfId };
                g.SetLobbyData(L2, "coop8", "1"); g.SetLobbyData(L2, "ver", "0.80");
                g.AnswerEnter(L2, 1); t.Tick();
                Expect(bad, t.LinkPeers.Contains(Pal) && t.LinkPeers.Contains(Old) && t.LinkPeers.Count == 2, "guest: " + string.Join(",", t.LinkPeers));
                Expect(bad, t.LinkFirst == Pal, "a guest's first friend is the host: " + t.LinkFirst);
                Expect(bad, Get(Kv(t.StateText()), "peer") == Pal.ToString(), "peer= " + Get(Kv(t.StateText()), "peer"));
                Expect(bad, Get(Kv(t.StateText()), "max") == "4", "max= " + Get(Kv(t.StateText()), "max"));
            }
            finally { CoopSession.MaxMembers = cap; }
            var (h, u) = Make();                                                // as it is now: two
            u.Command("join " + L2);
            h.Owners[L2] = Pal; h.Members[L2] = new List<ulong> { Pal, h.SelfId };
            h.SetLobbyData(L2, "coop8", "1"); h.SetLobbyData(L2, "ver", "0.80");
            h.AnswerEnter(L2, 1); u.Tick();
            Expect(bad, u.LinkPeers.SequenceEqual(new[] { Pal }), "a guest of two: " + string.Join(",", u.LinkPeers));
            return bad;
        });
        Run("ev_addressed", () =>
        {
            // "@>2 text" goes to friend 2 alone, without the mark; anything else to everyone, as before
            var bad = new List<string>();
            void Is(string text, int to, string body)
            {
                int got = CoopNet.EvTarget(text, out var b);
                Expect(bad, got == to && b == body, $"'{text}' -> {got} '{b}'");
            }
            Is("hp 0.5", 0, "hp 0.5");
            Is("@>1 idrop 5", 1, "idrop 5");
            Is("@>3 worldno x y", 3, "worldno x y");
            Is("@>4 idrop 5", -1, "idrop 5");           // no such friend: to nobody
            Is("@>0 idrop 5", -1, "idrop 5");
            Is("@>2", 0, "@>2");
            Is("@2 hp 1", 0, "@2 hp 1");
            return bad;
        });
        Run("udp_link_of_four", () =>
        {
            // the test copies' link with up to 3 friends: who a packet is from by its port
            var bad = new List<string>();
            var peers = new System.Net.IPEndPoint[] { null, new System.Net.IPEndPoint(System.Net.IPAddress.Loopback, 27802),
                new System.Net.IPEndPoint(System.Net.IPAddress.Loopback, 27803), null };
            int From(int port) => CoopNet.UdpSlotOf(peers, new System.Net.IPEndPoint(System.Net.IPAddress.Loopback, port));
            Expect(bad, From(27802) == 1 && From(27803) == 2, "friends 1 and 2: " + From(27802) + ", " + From(27803));
            Expect(bad, From(9999) == 0, "a stranger's port: " + From(9999));
            peers[2] = null;
            Expect(bad, From(9999) == 1, "with one friend every packet is theirs, as before: " + From(9999));
            return bad;
        });
        Run("local_lobby_two", () =>
        {
            // split screen: two games on one PC, player 1 the host, player 2 in it, with nobody asking for a session
            var w = new LocalPair(); var bad = new List<string>(); string one = LocalPair.One.ToString(), two = LocalPair.Two.ToString();
            w.Go(2);
            var (a, b) = (Kv(w.S1.StateText()), Kv(w.S2.StateText()));
            Expect(bad, Get(a, "state") == "hosting" && Get(b, "state") == "joined", "states " + Get(a, "state") + ", " + Get(b, "state"));
            Expect(bad, Get(a, "self") == one && Get(a, "owner") == one && Get(b, "self") == two && Get(b, "owner") == one && Get(a, "peer") == two, "ids " + Get(a, "self") + " " + Get(a, "owner") + " " + Get(b, "self") + " " + Get(b, "owner"));
            Expect(bad, Get(a, "max") == "2" && Get(b, "max") == "2" && CoopSession.MaxMembers == 4, "two seats, online still four: " + Get(a, "max"));
            Expect(bad, Get(a, "type") == "local" && Get(b, "type") == "local", "types " + Get(a, "type") + ", " + Get(b, "type"));
            foreach (var k in new[] { a, b })
            {
                Expect(bad, Get(k, "members") == "2", "members " + Get(k, "members"));
                Expect(bad, Get(k, "member1").StartsWith(one + "\tPlayer 1\t1\t") && Get(k, "member2").StartsWith(two + "\tPlayer 2\t0\t"), "rows " + Get(k, "member1") + " / " + Get(k, "member2"));
            }
            Expect(bad, Get(b, "ownerName") == "Player 1", "owner name " + Get(b, "ownerName"));
            w.S2.Command("me look chris"); w.S2.Command("me ready 1"); w.S1.Command("me pads 17 16"); w.S1.Command("me scr menu 1"); w.S1.Command("data game merc 3"); w.S1.Command("data chapter Chapter2_1");
            w.Go(1);
            (a, b) = (Kv(w.S1.StateText()), Kv(w.S2.StateText()));
            var row = Get(a, "member2").Split('\t');
            Expect(bad, row.Length == 9 && row[3] == "chris" && row[5] == "1" && row[7] == "-" && row[8] == "-", "player 2 as player 1 sees them: " + string.Join("|", row));
            row = Get(b, "member1").Split('\t');
            Expect(bad, row.Length == 9 && row[7] == "17 16" && row[8] == "menu 1", "player 1's words: " + string.Join("|", row));
            Expect(bad, Get(b, "game") == "merc 3" && Get(b, "chapter") == "Chapter2_1", "the host's word: " + Get(b, "game") + ", " + Get(b, "chapter"));
            // nobody leaves, hosts or joins something else; the word comes within a second, and quiet games send no more than their heartbeat
            foreach (var c in new[] { "leave", "host public", "join " + L1, "find", "invite " + Pal }) { w.S1.Command(c); w.S2.Command(c); }
            Expect(bad, w.S1.State == "hosting" && w.S2.State == "joined", "commands that aren't for split screen: " + w.S1.State + ", " + w.S2.State);
            int n = w.Sent; w.Go(5);
            Expect(bad, w.Sent - n <= 24, "packets in 5 quiet seconds: " + (w.Sent - n));
            return bad;
        });
        Run("local_lobby_gone_and_back", () =>
        {
            var w = new LocalPair(); var bad = new List<string>();
            w.Go(2);
            w.S2.Command("me look rose");
            w.Heard = false; w.Go(3);
            Expect(bad, Get(Kv(w.S1.StateText()), "members") == "2", "a short silence: " + Get(Kv(w.S1.StateText()), "members"));
            w.Go(4);
            Expect(bad, w.S1.State == "hosting" && Get(Kv(w.S1.StateText()), "members") == "1", "player 2 gone: " + w.S1.State + " " + Get(Kv(w.S1.StateText()), "members"));
            Expect(bad, w.S2.State == "joining" && Get(Kv(w.S2.StateText()), "error") == "-", "player 1 gone: " + w.S2.State + " " + Get(Kv(w.S2.StateText()), "error"));
            w.Go(60);
            Expect(bad, w.S2.State == "joining", "a minute alone: " + w.S2.State + " " + Get(Kv(w.S2.StateText()), "error"));
            w.Heard = true; w.Go(2);
            Expect(bad, w.S1.State == "hosting" && w.S2.State == "joined" && Get(Kv(w.S1.StateText()), "members") == "2", "back: " + w.S1.State + ", " + w.S2.State);
            Expect(bad, Get(Kv(w.S1.StateText()), "member2").Contains("\trose\t"), "their character is known again: " + Get(Kv(w.S1.StateText()), "member2"));
            // player 2's game started before player 1's
            var v = new LocalPair { Up1 = false }; v.Go(20);
            Expect(bad, v.S2.State == "joining", "player 2 first: " + v.S2.State);
            v.Up1 = true; v.Go(2);
            Expect(bad, v.S1.State == "hosting" && v.S2.State == "joined", "then player 1: " + v.S1.State + ", " + v.S2.State);
            return bad;
        });
        Run("local_packets_and_junk", () =>
        {
            var bad = new List<string>();
            var l = new LocalLobby(1, LocalPair.One, "0.90", _ => { }, () => s_now);
            foreach (var junk in new[] { "R8L1", "R8L1\n\n=\nfrom=", "R8L1from=1\nin=1\nver=0.90", "R8L1from=9\nin=1", "R8L1from=x" }) l.On(U(junk));
            Expect(bad, l.GetNumLobbyMembers(LocalLobby.Id) <= 1, "junk isn't a player");
            Expect(bad, LocalLobby.IsPacket(U("R8L1from=2")) && !LocalLobby.IsPacket(U("R8E1x")) && !LocalLobby.IsPacket(U("R8")), "which packets are ours");
            Expect(bad, CoopSession.IsLobbyId(LocalLobby.Id), "the lobby's number is one");
            return bad;
        });
        Run("local_party_lines", () =>
        {
            var bad = new List<string>();
            string one = CoopNet.LocalPartyLines(1, LocalPair.One), two = CoopNet.LocalPartyLines(2, LocalPair.One);
            Expect(bad, one == $"@P 0 {LocalPair.One}\n@P 1 {LocalPair.Two}\n", one.Replace("\n", "|"));
            Expect(bad, two == $"@P 0 {LocalPair.Two}\n@P 1 {LocalPair.One}\n", two.Replace("\n", "|"));
            return bad;
        });
        Run("local_ids", () =>
        {
            var bad = new List<string>();
            Expect(bad, CoopNet.LocalId(LocalPair.One, 1) == LocalPair.One && CoopNet.LocalId(LocalPair.One, 2) == LocalPair.Two, "player 2's: " + CoopNet.LocalId(LocalPair.One, 2));
            Expect(bad, CoopNet.ParseId(LocalPair.One.ToString()) == LocalPair.One && CoopNet.ParseId(LocalPair.Two.ToString()) == LocalPair.Two, "both are numbers the mod takes");
            // (Steam not answering: still two numbers, the same in both games)
            Expect(bad, CoopNet.ParseId(CoopNet.LocalId(0, 1).ToString()) != 0 && CoopNet.LocalId(0, 2) == CoopNet.LocalId(0, 1) + (1UL << 32), "without Steam: " + CoopNet.LocalId(0, 1));
            return bad;
        });
        Run("scrub_second_player", () =>
        {
            var bad = new List<string>();
            var got = CoopNet.Scrub($"a {LocalPair.One} b {LocalPair.Two},x 765612022949672971 12345", new List<string>(), "");
            Expect(bad, got == "a <steamid> b <steamid>,x 765612022949672971 12345", got);
            return bad;
        });
        Run("split_helper_start", () =>
        {
            var bad = new List<string>();
            var dir = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "vc test's \u00e9 " + Environment.ProcessId);
            var at = System.IO.Path.Combine(dir, "reframework", "village-coop"); var said = System.IO.Path.Combine(dir, "said.txt");
            System.IO.Directory.CreateDirectory(at);
            try
            {
                Expect(bad, !SplitHelper.There(dir) && SplitHelper.Start(dir, 42) == "split: no helper", "not installed");
                System.IO.File.WriteAllText(System.IO.Path.Combine(at, "split-screen.ps1"),
                    "param([string]$Do, [string]$GameDir, [int]$GamePid)\n[IO.File]::WriteAllText((Join-Path $GameDir 'said.txt'), \"$Do|$GameDir|$GamePid\")\nStart-Sleep 3\n");
                Expect(bad, SplitHelper.There(dir), "installed");
                var r = SplitHelper.Start(dir, 42); Expect(bad, r == "split: helper started", r);
                r = SplitHelper.Start(dir, 42); Expect(bad, r == "split: helper runs already", "twice: " + r);
                for (int i = 0; i < 150 && !System.IO.File.Exists(said); i++) System.Threading.Thread.Sleep(100);
                System.Threading.Thread.Sleep(100);
                var t = System.IO.File.Exists(said) ? System.IO.File.ReadAllText(said) : "(nothing)";
                Expect(bad, t == "serve|" + dir + "|42", t);
                System.Threading.Thread.Sleep(4000);
                r = SplitHelper.Start(dir, 43); Expect(bad, r == "split: helper started", "after it ended: " + r);
                System.Threading.Thread.Sleep(4500);
            }
            finally { try { System.IO.Directory.Delete(dir, true); } catch (Exception) { } }
            return bad;
        });
        Run("own_window_place", () =>
        {
            var bad = new List<string>();
            Expect(bad, OwnWindow.Parse("10,-20,1296,759,349110272", out var p, out var st) && p[0] == 10 && p[1] == -20 && p[2] == 1296 && p[3] == 759 && st == 349110272, "a place");
            Expect(bad, OwnWindow.Parse("0,0,2560,720,2483027968", out p, out st) && st == 2483027968, "a style with the top bit");
            foreach (var t in new[] { "", "-", "1,2,3", "0,0,10,10,1", "0,0,99999,700,1", "a,b,c,d,e", "0,0,800,600,-1", "0,0,800,600,99999999999" }) Expect(bad, !OwnWindow.Parse(t, out p, out st), "taken: " + t);
            return bad;
        });
        Run("split_on_off", () =>
        {
            var bad = new List<string>();
            var (f, s) = Make(); f.SelfId = LocalPair.One;
            Hosting(f, s, "friends", L1);
            SplitSwitch W(CoopSession on) => new SplitSwitch(on, () => { var l = new LocalLobby(1, LocalPair.One, "0.90", b => { }, () => s_now); return new CoopSession(l, "0.90", () => s_now); });
            var w = W(s);
            Expect(bad, w.Session == s && !w.On, "off at first");
            var said = w.TurnOn(); w.Session.Tick(); w.Session.Tick();
            var st = Kv(w.Session.StateText());
            Expect(bad, w.On && w.Session != s && Get(st, "state") == "hosting" && Get(st, "type") == "local", "on: " + said + " " + Get(st, "state") + " " + Get(st, "type"));
            Expect(bad, f.Left.Contains(L1) && f.Presence.GetValueOrDefault("coop_re8_lobby") == "" && s.State == "none", "Steam's lobby is left");
            Expect(bad, w.TurnOn() == "split: already on", "twice");
            said = w.TurnOff();
            Expect(bad, !w.On && w.Session == s && s.State == "creating" && f.Created.Value.type == 1, "off: hosts for friends again: " + said + " " + s.State);
            Expect(bad, w.TurnOff() == "split: already off", "off twice");
            f.AnswerCreated(1, L2); s.Tick();
            // somebody else in the lobby
            f.Members[L2].Add(Pal); s_now += 2; s.Tick();
            said = w.TurnOn();
            Expect(bad, !w.On && s.State == "hosting" && said.StartsWith("split: not while"), "a friend is in it: " + said);
            // a guest
            var (g, t) = Make(); t.Command("join " + L3);
            g.Members[L3] = new List<ulong> { Pal, g.SelfId }; g.Owners[L3] = Pal; g.Data[L3] = new Dictionary<string, string> { ["coop8"] = "1", ["ver"] = "0.80" };
            var v = W(t);
            Expect(bad, v.TurnOn().StartsWith("split: not while") && t.State == "joining", "joining: " + t.State);
            g.AnswerEnter(L3, 1); t.Tick();
            Expect(bad, v.TurnOn().StartsWith("split: not while") && t.State == "joined", "a guest: " + t.State);
            // no session before: none after; and nothing changes when the link can't be opened
            var (h, u) = Make(); var x = W(u); x.TurnOn(); x.TurnOff();
            Expect(bad, u.State == "none" && !h.Created.HasValue, "no session before, none after: " + u.State);
            var (i, y) = Make(); Hosting(i, y, "invite", L4);
            var z = new SplitSwitch(y, () => throw new System.Net.Sockets.SocketException(10048));
            said = z.TurnOn();
            Expect(bad, !z.On && said == "split: port in use" && y.State == "hosting" && !i.Left.Contains(L4), "port in use: " + said + " " + y.State);
            return bad;
        });
        Run("local_save_folder", () =>
        {
            // CoopNet counts and backs up the saves of the folder this game uses
            var bad = new List<string>();
            Expect(bad, CoopNet.SaveDirFor("steam", 0) == "win64_save" && CoopNet.SaveDirFor("udp", 1) == "win64_save", "online: " + CoopNet.SaveDirFor("steam", 0));
            Expect(bad, CoopNet.SaveDirFor("local", 1) == "win64_save_split1" && CoopNet.SaveDirFor("local", 2) == "win64_save_split2", "split screen: " + CoopNet.SaveDirFor("local", 2));
            Expect(bad, CoopNet.SaveDirFor("local", 0) == "win64_save_split0", "never the normal folder: " + CoopNet.SaveDirFor("local", 0));
            return bad;
        });
        Console.WriteLine(s_failed == 0 ? "ALL PASS" : s_failed + " FAILED");
        return s_failed == 0 ? 0 : 1;
    }
    static byte[] U(string s) => System.Text.Encoding.UTF8.GetBytes(s);
    static string CoopNet_Short(string s, int max) => CoopSession.Short(s, max);
    static List<string> TakeAll(EvTake t, byte[] p) => t.Take(p, out var run, out var got);   // ("_" is a namespace here)
    // n bytes of text, its pattern shifting along (a part put back in the wrong place shows)
    static byte[] Bytes(int n) { var b = new byte[n]; for (int i = 0; i < n; i++) b[i] = (byte)('a' + (i + i / 997) % 26); return b; }
    static string Ascii(byte[] b, int o, int n) => System.Text.Encoding.ASCII.GetString(b, o, n);
    static bool Same(byte[] b, int o, byte[] want) => b.Length - o == want.Length && b.Skip(o).SequenceEqual(want);
}
