"""make_copy2.py (dev only): build the second private test copy, C:\\RE8-coop-test2, from the first one.

Like the first copy (and Molded Together's RE7 instances): every file the first copy shares with the Steam install
(a hard link, link count > 1) becomes one more hard link to the same file, so the 40 GB of game data isn't copied;
the first copy's own small files (0.2 GB) are copied. Left out: logs, crash dumps and the bridge / link files of
past runs. Nothing is written outside C:\\RE8-coop-test2; the Steam install and the saves are not touched.

    python -I make_copy2.py          (refuses if C:\\RE8-coop-test2 already exists)
"""
import os, shutil, sys

SRC, DST = r"C:\RE8-coop-test", sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] in (r"C:\RE8-coop-test3", r"C:\RE8-coop-test4") else r"C:\RE8-coop-test2"
SKIP_NAMES = {"re2_framework_log.txt", "re2_framework_log.prev.txt", "reframework_crash.dmp",
              "coop8_req.lua", "coop8_resp.txt", "coop8_run.lua", "coop8_run_out.txt", "coopnet_rx.txt",
              "coopnet_tx.txt", "coopnet_status.txt", "coopnet_ev_out.txt", "coop8_ladder_watch.txt",
              "coop8_flow_log.txt", "coop8_load.txt", "coop8_menu.txt"}


def main():
    if os.path.exists(DST):
        print(f"{DST} already exists: not touched"); return 1
    linked = copied = skipped = 0
    lbytes = cbytes = 0
    for dp, dns, fns in os.walk(SRC):
        rel = os.path.relpath(dp, SRC)
        out_dir = os.path.join(DST, rel) if rel != "." else DST
        os.makedirs(out_dir, exist_ok=True)
        for fn in fns:
            s = os.path.join(dp, fn)
            d = os.path.join(out_dir, fn)
            if fn in SKIP_NAMES or fn.endswith(".dmp"):
                skipped += 1; continue
            st = os.stat(s)
            if st.st_nlink > 1:
                os.link(s, d); linked += 1; lbytes += st.st_size
            else:
                shutil.copy2(s, d); copied += 1; cbytes += st.st_size
    print(f"{DST}: {linked} hard links ({lbytes/1e9:.1f} GB, no extra space), {copied} files copied "
          f"({cbytes/1e6:.0f} MB), {skipped} left out")
    return 0


if __name__ == "__main__":
    sys.exit(main())
