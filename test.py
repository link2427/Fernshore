"""Runs the game's own tests side by side.   python test.py            everything
                                             python test.py medical    only tests/medical.gd (and: medical:wounds for one part)
A test is a function in game/tests/*.gd without arguments whose name is listed in that file's  # parts:  line, such as
  # parts: wounds, illness, host+join, save1>save2      (+ runs both at once and lets them meet, > one after the other)
"""
import os, pathlib, re, socket, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor, as_completed
root = pathlib.Path(__file__).resolve().parent
common = subprocess.run(["git", "-C", str(root), "rev-parse", "--path-format=absolute", "--git-common-dir"], capture_output=True, text=True).stdout.strip()
godot = next(p for p in [root / "godot", pathlib.Path(common).parent / "godot"] if p.exists()) / "Godot_v4.8-stable_win64_console.exe"
base = 20000 + os.getpid() % 25000
LIMIT = 150
def available_port(port):
    # Steam may already own the test's UDP port. Let the OS pick a free
    # replacement once for the whole job, including its join and save stages.
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        if hasattr(socket, "SO_EXCLUSIVEADDRUSE"):
            sock.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        try: sock.bind(("", port))
        except OSError: sock.bind(("", 0))
        return sock.getsockname()[1]

def start(file, part, port):
    out = tempfile.TemporaryFile("w+", encoding="utf-8", errors="replace")
    return subprocess.Popen([str(godot), "--headless", "--path", str(root / "game"), "--", f"--bot={file}:{part}", f"--port={port}"], stdout=out, stderr=subprocess.STDOUT), out
def run(job):
    file, spec, port = job
    port = available_port(port)
    t, text, bad = time.time(), "", False
    for stage in spec.split(">"):
        ps = []
        for p in stage.split("+"):
            ps.append(start(file, p.strip(), port)); time.sleep(0.4)
        for p, out in ps:
            try: p.wait(LIMIT)
            except subprocess.TimeoutExpired: p.kill(); p.wait(); text += "FAIL took too long\n"
            out.seek(0); text += out.read(); out.close()
            if p.returncode: text += f"\nFAIL Godot exited with code {p.returncode}\n"
    lines = [l for l in text.splitlines() if "BUG: Unreferenced" not in l and "string_name.cpp" not in l]
    wrong = [i for i, l in enumerate(lines) if "FAIL" in l or "SCRIPT ERROR" in l or l.startswith("ERROR")]
    show = sorted({j for i in wrong[:12] for j in range(i, min(i + 3, len(lines)))})
    return f"{file}:{spec}", not wrong, sum("] ok " in l for l in lines), time.time() - t, "\n".join("    " + lines[j] for j in show)
want = sys.argv[1:]
jobs = []
for f in sorted((root / "game/tests").glob("*.gd")):
    m = re.search(r"^# parts:(.*)$", f.read_text(encoding="utf-8"), re.M)
    for spec in (m.group(1).split(",") if m else []):
        spec = spec.strip()
        if not want or f.stem in want or f"{f.stem}:{spec}" in want: jobs.append((f.stem, spec, base + len(jobs)))
if True:
    subprocess.run([str(godot), "--headless", "--path", str(root / "game"), "--import"], capture_output=True)
ALONE = ["bot:travel", "beasts:many"]      # frame time and 200-animal step time need an idle machine
def told(done):
    name, ok, n, s, text = done
    print(f"{'ok  ' if ok else 'FAIL'} {name}  {n} checks  {s:.0f}s" + ("\n" + text if text else ""), flush=True)
    return not ok
jobs.sort(key=lambda j: -(j[1].count(">") * 2 + j[1].count("+")))      # the long ones first
fails = 0
with ThreadPoolExecutor(7) as pool:
    for done in as_completed([pool.submit(run, j) for j in jobs if f"{j[0]}:{j[1]}" not in ALONE]): fails += told(done.result())
for j in jobs:
    if f"{j[0]}:{j[1]}" in ALONE: fails += told(run(j))
print("everything works" if not fails else f"{fails} of {len(jobs)} did not work")
sys.exit(bool(fails))
