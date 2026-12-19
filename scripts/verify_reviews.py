#!/usr/bin/env python3
"""Verify, from OpenCode's own session records, that every change in a run was
approved by a real Sonnet reviewer session. Used by ship.sh; does not trust the
orchestrator-written ledger.

Checks:
  1. Find `reviewer` sessions in this project (created after the run started).
     Every assistant message counted must come from the configured reviewer model
     (kit.config.json, default claude-agent/sonnet).
  2. In each, find `read` calls of <run>/review-T<N>-R<r>.diff. From the text the
     reviewer actually received, take From-tree, To-tree, Owned paths, Package-SHA256.
  3. Recompute `git diff -U10 From To -- owned` and compare its SHA-256 with what the
     reviewer read (proves the reviewer saw the real diff).
  4. The reviewer's next "Verdict:" in that session belongs to that package.
  5. Per task: rounds chain from the S0 tree to the last reviewed tree with no gaps,
     the last verdict is APPROVED (crit=0, imp=0), and FINAL equals the last
     reviewed tree on the task's owned paths.
  6. Every file changed between S0 and FINAL is inside some reviewed task's owned paths.
Tasks listed with --accept T<N> may end with open findings (the user accepted them
in the ship approval prompt), but must still be reviewed and chained.

Usage: verify_reviews.py <repo-root> <run-dir> [--accept T1,T3]
Exit 0 = OK, 1 = blocked (reasons printed), 2 = could not verify (e.g. no OpenCode server).
"""
import hashlib
import json
import os
import re
import subprocess
import sys

PKG_RE = re.compile(r"review-T(\d+)-R(\d+)\.diff$")
VERDICT_RE = re.compile(r"Verdict:\**\s*(APPROVED|CHANGES)[^\n]*", re.I)
COUNT_RE = re.compile(r"(crit|imp)\s*=\s*(\d+)", re.I)
sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
import kitconfig  # noqa: E402  (kit.config.json / kit.config.local.json)
REVIEW_MODEL = kitconfig.split(kitconfig.models()["reviewer"])[:2]
REVIEW_NAME = "%s/%s" % REVIEW_MODEL


def die(code, msg):
    print(msg)
    sys.exit(code)


def git(root, *args, text=True):
    r = subprocess.run(["git", "-C", root, *args], capture_output=True)
    if r.returncode != 0:
        raise RuntimeError("git %s failed: %s" % (" ".join(args), r.stderr.decode(errors="replace")))
    return r.stdout.decode(errors="replace") if text else r.stdout


def api(path, params):
    cmd = ["opencode", "api", "GET", path]
    for k, v in params.items():
        cmd += ["--param", "%s=%s" % (k, v)]
    r = subprocess.run(cmd, capture_output=True, timeout=120)
    if r.returncode != 0:
        raise RuntimeError("opencode api %s failed: %s" % (path, r.stderr.decode(errors="replace")[:300]))
    return json.loads(r.stdout.decode())


def paged(path, params):
    out, ids, cursor, seen = [], set(), None, set()
    for _ in range(200):
        p = dict(params)
        if cursor:
            p["cursor"] = cursor
        d = api(path, p)
        new = 0
        for item in d.get("data", []):
            key = item.get("id") or json.dumps(item, sort_keys=True)
            if key not in ids:
                ids.add(key); out.append(item); new += 1
        cursor = d.get("cursor")
        if isinstance(cursor, dict):
            cursor = cursor.get("next") or cursor.get("after") or cursor.get("before")
        if not cursor or not new or str(cursor) in seen:
            break
        seen.add(str(cursor))
    return out


def tool_text(part):
    st = part.get("state") or {}
    chunks = st.get("content") or []
    txt = "".join(c.get("text", "") for c in chunks if isinstance(c, dict))
    if not txt and isinstance(st.get("output"), str):
        txt = st["output"]
    return txt


def numbered(txt):
    """Map line number -> text from a read tool result ("12: content")."""
    out = {}
    for ln in txt.splitlines():
        m = re.match(r"^\s*(\d+):\s?(.*)$", ln)
        if m:
            out[int(m.group(1))] = m.group(2)
    return out


def header_field(lines, name):
    for ln in lines[:20]:
        if ln.startswith(name + ":"):
            return ln.split(":", 1)[1].strip()
    return None


def main():
    if len(sys.argv) < 3:
        die(2, __doc__)
    root = os.path.realpath(sys.argv[1])
    run_dir = os.path.realpath(sys.argv[2])
    accept = set()
    if len(sys.argv) >= 5 and sys.argv[3] == "--accept":
        accept = {t.strip().upper() for t in sys.argv[4].split(",") if t.strip()}

    def snap(label):
        p = os.path.join(run_dir, "snapshots", label)
        return open(p).read().strip() if os.path.exists(p) else None

    s0, final = snap("S0"), snap("FINAL")
    if not s0 or not final:
        die(1, "BLOCK: missing S0 or FINAL snapshot")

    # run start time (ms) from events.tsv INIT line
    start_ms = 0
    try:
        import datetime
        first = open(os.path.join(run_dir, "events.tsv")).readline().split("\t")[0]
        start_ms = int(datetime.datetime.strptime(first, "%Y-%m-%dT%H:%M:%SZ")
                       .replace(tzinfo=datetime.timezone.utc).timestamp() * 1000) - 60_000
    except Exception:
        pass

    rel_run = os.path.relpath(run_dir, root)
    try:
        sessions = paged("/api/session", {"location[directory]": root})
    except Exception as e:  # server not reachable etc.
        die(2, "CANNOT VERIFY: %s" % e)

    reviewer_sessions = [s for s in sessions if s.get("agent") == "reviewer"
                         and (s.get("time", {}).get("created", 0) >= start_ms)]

    reviews = []  # dicts: task, round, from, to, owned, verdict, crit, imp, session
    problems = []
    for s in reviewer_sessions:
        try:
            msgs = paged("/api/session/%s/message" % s["id"], {"location[directory]": root})
        except Exception as e:
            problems.append("could not read reviewer session %s: %s" % (s["id"], e))
            continue
        msgs.sort(key=lambda m: (m.get("time") or {}).get("created", 0))
        pending = []
        seen_lines = {}  # package path -> {line_no: text} across all reads in this session
        for m in msgs:
            if m.get("type") != "assistant":
                continue
            model = m.get("model") or {}
            is_sonnet = (model.get("providerID"), model.get("id")) == REVIEW_MODEL
            for part in m.get("content") or []:
                if part.get("type") == "tool" and part.get("name") == "read":
                    path = ((part.get("state") or {}).get("input") or {}).get("path", "")
                    full = os.path.realpath(os.path.join(root, path)) if not os.path.isabs(path) else os.path.realpath(path)
                    mm = PKG_RE.search(full)
                    if not mm or os.path.dirname(full) != run_dir:
                        continue
                    got = seen_lines.setdefault(full, {})
                    got.update(numbered(tool_text(part)))
                    lines = [got[i] for i in sorted(got)]
                    hdr = {k: header_field(lines, k) for k in ("From-tree", "To-tree", "Owned paths", "Package-SHA256")}
                    if not all(hdr.values()):
                        problems.append("%s read by %s has no verifiable header (re-run review-package.sh)" % (os.path.basename(full), s["id"]))
                        continue
                    pending.append({"task": int(mm.group(1)), "round": int(mm.group(2)),
                                    "from": hdr["From-tree"], "to": hdr["To-tree"],
                                    "owned": hdr["Owned paths"].split(), "sha": hdr["Package-SHA256"],
                                    "session": s["id"], "sonnet": is_sonnet, "lines": got})
                elif part.get("type") == "text" and pending:
                    v = VERDICT_RE.search(part.get("text", ""))
                    if not v:
                        continue
                    counts = {k.lower(): int(n) for k, n in COUNT_RE.findall(v.group(0))}
                    for p in pending:
                        p.update(verdict=v.group(1).upper(), crit=counts.get("crit", 0),
                                 imp=counts.get("imp", 0), sonnet=p["sonnet"] and is_sonnet)
                        reviews.append(p)
                    pending = []

    # validate each review against git
    valid = []
    for r in reviews:
        if not r["sonnet"]:
            print("ignored: T%d-R%d review in %s was not by %s (does not count)" % (r["task"], r["round"], r["session"], REVIEW_NAME))
            continue
        specs = [":(glob)%s" % o for o in r["owned"]]
        try:
            body = git(root, "diff", "-U10", r["from"], r["to"], "--", *specs, text=False)
        except Exception as e:
            problems.append("T%d-R%d: cannot recompute diff (%s)" % (r["task"], r["round"], e))
            continue
        if hashlib.sha256(body).hexdigest() != r["sha"]:
            problems.append("T%d-R%d: diff the reviewer read does not match git (tampered or stale package)" % (r["task"], r["round"]))
            continue
        # the diff text the reviewer actually received must be the complete real diff
        got = r["lines"]
        start = next((i for i in sorted(got) if got[i].strip() == "## Diff"), None)
        expected = [l.rstrip() for l in body.decode(errors="replace").splitlines()]
        seen = []
        if start is not None:
            i = start + 1
            while i in got:
                seen.append(got[i].rstrip()); i += 1
        if start is None or seen != expected:
            problems.append("T%d-R%d: the reviewer did not see the full, real diff (truncated or altered package text)" % (r["task"], r["round"]))
            continue
        valid.append(r)

    tasks = sorted({r["task"] for r in valid})
    if not tasks:
        problems.append("no verified %s reviews found for this run" % REVIEW_NAME)

    covered_specs = []
    for t in tasks:
        rs = sorted([r for r in valid if r["task"] == t], key=lambda r: r["round"])
        # keep the latest review per round
        by_round = {}
        for r in rs:
            by_round[r["round"]] = r
        rounds = [by_round[k] for k in sorted(by_round)]
        if rounds[0]["from"] != s0:
            problems.append("T%d: first reviewed diff does not start at S0" % t)
        for a, b in zip(rounds, rounds[1:]):
            if b["from"] != a["to"]:
                problems.append("T%d: gap between review rounds R%d and R%d" % (t, a["round"], b["round"]))
        last = rounds[-1]
        owned = [":(glob)%s" % o for o in last["owned"]]
        if git(root, "diff", "--name-only", last["to"], final, "--", *owned).strip():
            problems.append("T%d: code changed after its last review (FINAL differs from reviewed tree)" % t)
        clean = last["verdict"] == "APPROVED" and last["crit"] == 0 and last["imp"] == 0
        if not clean and ("T%d" % t) not in accept:
            problems.append("T%d: last Sonnet verdict is %s (crit=%d, imp=%d)" % (t, last["verdict"], last["crit"], last["imp"]))
        if not clean and ("T%d" % t) in accept:
            print("ACCEPTED BY USER: T%d ships with open findings (%s crit=%d imp=%d)" % (t, last["verdict"], last["crit"], last["imp"]))
        covered_specs += owned
        print("verified T%d: %d review round(s), last %s by %s in %s" % (t, len(rounds), last["verdict"], REVIEW_NAME, last["session"]))

    changed = [f for f in git(root, "diff", "--name-only", s0, final).splitlines() if f]
    covered = set(git(root, "diff", "--name-only", s0, final, "--", *covered_specs).splitlines()) if covered_specs else set()
    for f in changed:
        if f not in covered:
            problems.append("unreviewed change: %s (not in any reviewed task's owned paths)" % f)

    if problems:
        for p in problems:
            print("BLOCK: " + p)
        sys.exit(1)
    print("OK: every changed file is covered by an approved %s review of the exact diff" % REVIEW_NAME)


if __name__ == "__main__":
    main()
