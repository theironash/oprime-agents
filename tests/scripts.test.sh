#!/usr/bin/env bash
# Model-free tests for snapshot.sh, review-package.sh, ledger.sh and ship.sh.
# Runs in a throwaway repo with a local bare remote. Usage: tests/scripts.test.sh
set -uo pipefail

K=$(cd "$(dirname "$0")/../scripts" && pwd)
T=$(mktemp -d "${TMPDIR:-/tmp}/agentkit-test.XXXXXX"); trap 'rm -rf "$T"' EXIT
pass=0; fail=0
ok()  { echo "PASS  $1"; pass=$((pass+1)); }
bad() { echo "FAIL  $1"; fail=$((fail+1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

cd "$T" && git init -q --bare remote.git && git init -q repo && cd repo
git config user.email t@t; git config user.name t
mkdir -p a b; echo 1 > a/x.js; echo 1 > b/y.js; echo keep > shared.js
git add -A; git commit -qm init; git remote add origin ../remote.git; git push -q -u origin HEAD 2>/dev/null
R=.agents/runs/r1; "$K/ledger.sh" init $R "test" >/dev/null

# Fake `opencode api` that serves reviewer sessions recorded in $FAKE_DIR (no models needed).
FAKE_DIR="$T/fake"; mkdir -p "$FAKE_DIR/bin"; echo '[]' > "$FAKE_DIR/reviews.json"
cat > "$FAKE_DIR/bin/opencode" <<'PY'
#!/usr/bin/env python3
import json, os, sys, time
d = os.environ["FAKE_DIR"]; path = sys.argv[3]
reviews = json.load(open(os.path.join(d, "reviews.json")))
if path == "/api/session":
    print(json.dumps({"data": [{"id": "ses_%d" % i, "agent": "reviewer", "time": {"created": int(time.time()*1000)}} for i, _ in enumerate(reviews)]}))
else:
    i = int(path.split("/")[3].split("_")[1]); r = reviews[i]
    txt = "".join("%d: %s\n" % (n + 1, l) for n, l in enumerate(open(r["package"]).read().splitlines()))
    msg = {"id": "m1", "type": "assistant", "time": {"created": 1}, "model": {"providerID": r["provider"], "id": r["model"]},
           "content": [{"type": "tool", "name": "read", "state": {"input": {"path": r["package"]}, "content": [{"type": "text", "text": txt}]}},
                       {"type": "text", "text": "### Verdict: %s" % r["verdict"]}]}
    print(json.dumps({"data": [msg]}))
PY
chmod +x "$FAKE_DIR/bin/opencode"; export FAKE_DIR PATH="$FAKE_DIR/bin:$PATH"
add_review() { # add_review <package> <verdict text> [provider model]
  python3 - "$FAKE_DIR/reviews.json" "$PWD/$1" "$2" "${3:-claude-agent}" "${4:-sonnet}" <<'PY2'
import json, sys
p, pkg, v, prov, model = sys.argv[1:6]
r = json.load(open(p)); r.append({"package": pkg, "verdict": v, "provider": prov, "model": model}); json.dump(r, open(p, "w"))
PY2
}

S0=$("$K/snapshot.sh" $R S0)
check "S0 equals HEAD tree (.agents excluded)" '[ "$S0" = "$(git rev-parse HEAD^{tree})" ]'

echo 2 >> a/x.js; echo new > a/new.js; echo 2 >> b/y.js
"$K/snapshot.sh" $R S1 >/dev/null
check "no commit / no stage / no stash after snapshots" '[ "$(git rev-list --count HEAD)" = 1 ] && [ -z "$(git diff --cached --name-only)" ] && [ -z "$(git stash list)" ]'

"$K/review-package.sh" $R S0 S1 $R/review-T1-R1.diff 'a/**' >/dev/null; "$K/review-package.sh" $R S0 S1 $R/review-T2-R1.diff 'b/**' >/dev/null
check "package has owned files incl. new file" 'grep -q "a/new.js" $R/review-T1-R1.diff && grep -q "a/x.js" $R/review-T1-R1.diff'
check "package excludes other task diff but lists it as outside" '! grep -q "^+++ b/b/y.js" $R/review-T1-R1.diff && sed -n "/## Changed outside/,/## Diff/p" $R/review-T1-R1.diff | grep -q "b/y.js"'

echo 3 >> a/x.js; "$K/snapshot.sh" $R S2 >/dev/null
"$K/review-package.sh" $R S1 S2 $R/review-T1-R2.diff 'a/**' >/dev/null
check "fix diff contains only the fix" '[ "$(grep -cE "^[+-][0-9a-z]" $R/review-T1-R2.diff)" = 1 ]'
"$K/review-package.sh" $R S1 S2 $R/empty.diff 'b/**' >/dev/null 2>&1; rc=$?
check "empty owned range exits 3" '[ $rc = 3 ]'

"$K/ledger.sh" task $R 1 APPROVED; "$K/ledger.sh" task $R 2 REVIEW_PENDING
"$K/ledger.sh" review $R 1 APPROVED 0 0 claude-agent/sonnet
check "verify blocks REVIEW_PENDING + missing tests" '! "$K/ledger.sh" verify $R >/dev/null'
"$K/ledger.sh" task $R 2 APPROVED; "$K/ledger.sh" review $R 2 CHANGES 0 1 claude-agent/sonnet
"$K/ledger.sh" tests $R PASS "t"
check "verify blocks open Important finding" '! "$K/ledger.sh" verify $R >/dev/null'
"$K/ledger.sh" review $R 2 APPROVED 0 0 claude-agent/sonnet
check "verify blocks tests older than last review" '! "$K/ledger.sh" verify $R >/dev/null'
"$K/ledger.sh" tests $R PASS "t"
check "verify passes when clean" '"$K/ledger.sh" verify $R >/dev/null'

"$K/snapshot.sh" $R FINAL >/dev/null; printf 'feat: test\n' > $R/msg.txt
V() { python3 -I "$K/verify_reviews.py" "$PWD" "$R" "$@" >/dev/null 2>&1; }
check "session check blocks with no reviewer sessions (forged ledger alone is not enough)" '! V'
add_review $R/review-T1-R1.diff "CHANGES (crit=0, imp=1)"; add_review $R/review-T2-R1.diff "APPROVED (crit=0, imp=0)"
check "session check blocks: T1 has no review of its fix round" '! V'
add_review $R/review-T1-R2.diff "APPROVED (crit=0, imp=0)" opencode-go kimi-k3.1-pro
check "session check blocks a non-Sonnet reviewer" '! V'
add_review $R/review-T1-R2.diff "APPROVED (crit=0, imp=0)"
check "session check passes: chained Sonnet approvals cover every change" 'V'
cp $R/review-T2-R1.diff /tmp/agentkit-t2.bak; sed -i.bak 's/^+2$/+harmless/' $R/review-T2-R1.diff
check "session check blocks a package whose shown diff was altered (header intact)" '! V'
cp /tmp/agentkit-t2.bak $R/review-T2-R1.diff; rm -f $R/review-T2-R1.diff.bak /tmp/agentkit-t2.bak
echo extra > a/late.js; "$K/snapshot.sh" $R FINAL >/dev/null
check "session check blocks code changed after review" '! V'
rm a/late.js; "$K/snapshot.sh" $R FINAL >/dev/null
echo other > c.js; "$K/snapshot.sh" $R FINAL >/dev/null
check "session check blocks a file outside every reviewed task" '! V'
rm c.js; "$K/snapshot.sh" $R FINAL >/dev/null
echo zz >> shared.js
check "ship refuses when tree changed after FINAL" '! "$K/ship.sh" $R $R/msg.txt >/dev/null 2>&1'
git checkout -q shared.js
check "ship commits + pushes when clean" '"$K/ship.sh" $R $R/msg.txt >/dev/null 2>&1 && [ "$(git rev-list --count HEAD)" = 2 ] && [ "$(git -C ../remote.git rev-parse HEAD)" = "$(git rev-parse HEAD)" ]'
check "ship committed only run files" '[ "$(git show --name-only --format= HEAD | sort | tr "\n" " ")" = "a/new.js a/x.js b/y.js " ]'

R2=.agents/runs/r2; "$K/ledger.sh" init $R2 t2 >/dev/null
echo userdirty >> shared.js; "$K/snapshot.sh" $R2 S0 >/dev/null; echo task >> shared.js
"$K/ledger.sh" task $R2 1 APPROVED; "$K/ledger.sh" review $R2 1 APPROVED 0 0 claude-agent/sonnet; "$K/ledger.sh" tests $R2 PASS t
"$K/snapshot.sh" $R2 FINAL >/dev/null; printf 'x\n' > $R2/m
"$K/snapshot.sh" $R2 T1-R1 >/dev/null; "$K/review-package.sh" $R2 S0 T1-R1 $R2/review-T1-R1.diff 'shared.js' >/dev/null; add_review $R2/review-T1-R1.diff "APPROVED (crit=0, imp=0)"
check "ship refuses files with pre-existing user edits" '! "$K/ship.sh" $R2 $R2/m --no-push >/dev/null 2>&1'

echo; echo "$pass passed, $fail failed"; [ $fail -eq 0 ]
