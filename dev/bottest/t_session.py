"""t_session.py (dev test): CoopNet's Steam lobby sessions in a RUNNING bot copy, on the real Steam (one account, so
nobody can join; the owner approved test lobbies on his account). Drives coopnet_command.txt and reads
coopnet_session.txt / coopnet_sessions.txt / coopnet_status.txt in the copy's data folder.

    python -I t_session.py A

Steps: host Invite only -> hosting (type, lobby id); chapter data; leave -> none; host Public; find -> done, Steam
returned at least our own lobby (raw >= 1), and it isn't listed (ours); a non-lobby id: kept while hosting, else failed "not a
session"; leave. Every session is left at the end. Prints one PASS / FAIL line per step and "TSE n/m".
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import start_pair as sp  # noqa: E402


def data_dir(c):
    return os.path.join(sp.COPIES[c]["dir"], "reframework", "data")


def read(c, name):
    try:
        with open(os.path.join(data_dir(c), name), encoding="utf-8") as f:
            return f.read()
    except OSError:
        return ""


def kv(text):
    return dict(l.split("=", 1) for l in text.splitlines() if "=" in l)


def command(c, text, wait=10):
    """Write one command once CoopNet has taken the previous one (it deletes the file)."""
    p = os.path.join(data_dir(c), "coopnet_command.txt")
    end = time.time() + wait
    while os.path.exists(p) and time.time() < end:
        time.sleep(0.1)
    with open(p, "w", encoding="utf-8") as f:
        f.write(text)
    while os.path.exists(p) and time.time() < end:
        time.sleep(0.1)
    return not os.path.exists(p)


def wait_state(c, want, secs=16):
    end = time.time() + secs
    st = {}
    while time.time() < end:
        st = kv(read(c, "coopnet_session.txt"))
        if st.get("state") in want:
            return st
        time.sleep(0.25)
    return st


def main(c):
    rows = []

    def check(name, ok, detail):
        rows.append(ok)
        print(("PASS " if ok else "FAIL ") + name + ": " + detail, flush=True)

    command(c, "session leave")
    wait_state(c, ("none",), 5)
    # 1. Invite only
    command(c, "session host invite")
    st = wait_state(c, ("hosting", "failed"))
    lobby = st.get("lobby", "-")
    check("host invite", st.get("state") == "hosting" and st.get("type") == "invite" and lobby.isdigit(),
          f"state={st.get('state')} type={st.get('type')} lobby={lobby} error={st.get('error')}")
    command(c, "session data chapter Chapter 2-1")
    time.sleep(0.5)
    last = kv(read(c, "coopnet_status.txt")).get("lastCommand", "")
    check("chapter data", last == "session: chapter Chapter 2-1", "lastCommand=" + last)
    command(c, "session leave")
    st = wait_state(c, ("none",), 5)
    check("leave", st.get("state") == "none" and st.get("lobby") == "-", f"state={st.get('state')} lobby={st.get('lobby')}")
    # 2. Public, and find it
    command(c, "session host public")
    st = wait_state(c, ("hosting", "failed"))
    pub = st.get("lobby", "-")
    check("host public", st.get("state") == "hosting" and st.get("type") == "public", f"state={st.get('state')} lobby={pub} error={st.get('error')}")
    raw, listed, first = 0, [], ""
    for attempt in range(4):                      # a new lobby can take a few seconds to show in Steam's list
        time.sleep(2 if attempt else 1)
        command(c, "session find")
        end = time.time() + 16
        while time.time() < end:
            text = read(c, "coopnet_sessions.txt")
            first = text.splitlines()[0] if text else ""
            if first.startswith("find=done") or first.startswith("find=failed"):
                break
            time.sleep(0.25)
        raw = int(first.split("raw=")[1]) if "raw=" in first else 0
        listed = [l.split("\t")[0] for l in read(c, "coopnet_sessions.txt").splitlines()[1:]]
        if raw >= 1:
            break
    check("find", first.startswith("find=done") and raw >= 1 and pub not in listed,
          f"{first}; listed {len(listed)}; ours listed={pub in listed}")
    # 3. a bad join: while hosting the session stays; otherwise it fails with why
    command(c, "session join 1")
    time.sleep(1.0)
    st = kv(read(c, "coopnet_session.txt"))
    check("a bad join keeps the hosted session", st.get("state") == "hosting", f"state={st.get('state')}")
    command(c, "session leave")
    wait_state(c, ("none",), 5)
    command(c, "session join 1")
    st = wait_state(c, ("failed",), 5)
    check("join not a lobby", st.get("state") == "failed" and st.get("error") == "not a session", f"state={st.get('state')} error={st.get('error')}")
    command(c, "session leave")
    st = wait_state(c, ("none",), 5)
    check("left at the end", st.get("state") == "none", "state=" + str(st.get("state")))
    print(f"TSE {sum(rows)}/{len(rows)}")
    return 0 if all(rows) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "A"))
