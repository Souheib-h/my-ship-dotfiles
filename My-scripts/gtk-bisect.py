#!/usr/bin/env python3
"""gtk-bisect.py : find the CSS rule that makes pika-backup hang at startup.

usage: python3 gtk-bisect.py <theme.css>
Each test writes a subset of the theme to ~/.config/gtk-4.0/gtk.css, launches
pika-backup, and calls it OK if pika prints "Loading file" within the timeout
(the hang happens before that line). Your gtk.css is restored at the end.
"""
import os, re, shutil, signal, subprocess, sys, time, select

TIMEOUT = 12
CFG = os.path.expanduser("~/.config/gtk-4.0")
GTK = os.path.join(CFG, "gtk.css")
BAK = GTK + ".bisect-bak"
MON = "app-org.gnome.World.PikaBackup.Monitor@autostart.service"

def sh(cmd):
    subprocess.run(cmd, shell=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def split_css(text):
    """header = top-level statements without braces (@define-color, @import);
    blocks = top-level { } rules, comments attached to the following rule."""
    header, blocks, buf, depth = [], [], "", 0
    i = 0
    while i < len(text):
        if text.startswith("/*", i):
            j = text.find("*/", i + 2)
            j = len(text) if j < 0 else j + 2
            buf += text[i:j]; i = j; continue
        c = text[i]; buf += c; i += 1
        if c == "{": depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                blocks.append(buf); buf = ""
        elif c == ";" and depth == 0:
            header.append(buf); buf = ""
    return "".join(header), blocks

def hangs(css):
    with open(GTK, "w") as f: f.write(css)
    sh("pkill -f pika-backup"); time.sleep(1)
    p = subprocess.Popen(["pika-backup"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         start_new_session=True)
    ok, end = False, time.time() + TIMEOUT
    while time.time() < end:
        r, _, _ = select.select([p.stdout], [], [], 0.5)
        if r:
            line = p.stdout.readline()
            if not line and p.poll() is not None: break
            if b"Loading file" in line: ok = True; break
    try: os.killpg(p.pid, signal.SIGKILL)
    except ProcessLookupError: pass
    sh("pkill -f pika-backup"); time.sleep(0.5)
    return not ok

def main():
    if len(sys.argv) != 2: sys.exit(__doc__)
    text = open(sys.argv[1]).read()
    header, blocks = split_css(text)
    print(f"{len(blocks)} rules, header {len(header)} bytes")
    if os.path.lexists(os.path.join(CFG, "gtk-dark.css")):
        sys.exit("remove ~/.config/gtk-4.0/gtk-dark.css first (it must not exist during the test)")
    shutil.copy2(GTK, BAK); sh(f"systemctl --user stop '{MON}'")
    try:
        print("test full theme ...", end=" ", flush=True)
        if not hangs(header + "".join(blocks)):
            print("no hang: the full theme works as gtk.css alone"); return
        print("HANG")
        print("test header only (@define-color) ...", end=" ", flush=True)
        if hangs(header):
            print("HANG: culprit is in the color definitions"); return
        print("ok")
        lo, hi = 0, len(blocks)
        while hi - lo > 1:
            mid = (lo + hi) // 2
            print(f"rules {lo}-{mid} ...", end=" ", flush=True)
            if hangs(header + "".join(blocks[lo:mid])): print("HANG"); hi = mid; continue
            print("ok;", f"rules {mid}-{hi} ...", end=" ", flush=True)
            if hangs(header + "".join(blocks[mid:hi])): print("HANG"); lo = mid; continue
            print("ok: hang needs rules from both halves (interaction), stopping here")
            print(f"suspect range: rules {lo}-{hi}"); return
        print("\n=== CULPRIT RULE #%d ===" % lo); print(blocks[lo].strip())
        with open(os.path.expanduser("~/gtk-culprit.css"), "w") as f: f.write(blocks[lo])
        print("\n(saved to ~/gtk-culprit.css)")
    finally:
        shutil.move(BAK, GTK); sh(f"systemctl --user start '{MON}'")
        print("gtk.css restored, monitor restarted")

if __name__ == "__main__":
    main()
