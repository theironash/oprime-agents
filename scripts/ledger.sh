#!/usr/bin/env bash
# Machine-readable run ledger (append-only events.tsv) + checks.
# The human-readable narrative lives in <run-dir>/ledger.md (written by the orchestrator).
#
# Usage:
#   ledger.sh init    <run-dir> "<title>"
#   ledger.sh task    <run-dir> <N> <STATUS> ["note"]
#        STATUS: PLANNED CODING TESTING REVIEWING FIXING REVIEW_PENDING APPROVED BLOCKED USER_ACCEPTED
#   ledger.sh review  <run-dir> <N> <APPROVED|CHANGES> <open_critical> <open_important> <model> [round]
#   ledger.sh tests   <run-dir> <PASS|FAIL> "<command>"
#   ledger.sh note    <run-dir> "<text>"
#   ledger.sh status  <run-dir>          # one line per task
#   ledger.sh verify  <run-dir>          # exit 0 only if the run may ship
set -euo pipefail

cmd=${1:-}; run_dir=${2:-}
[ -n "$cmd" ] && [ -n "$run_dir" ] || { sed -n '2,15p' "$0" >&2; exit 2; }
ev="$run_dir/events.tsv"
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
clean() { printf '%s' "$1" | tr '\t\n' '  '; }

case "$cmd" in
  init)
    mkdir -p "$run_dir"
    [ -f "$ev" ] && { echo "ledger exists: $ev" >&2; exit 1; }
    printf '%s\tINIT\t%s\n' "$(now)" "$(clean "${3:-untitled}")" > "$ev"
    [ -f "$run_dir/ledger.md" ] || printf '# Run ledger — %s\n\n' "${3:-untitled}" > "$run_dir/ledger.md"
    echo "$run_dir" ;;
  task)
    n=${3:?N}; st=${4:?STATUS}
    case "$st" in PLANNED|CODING|TESTING|REVIEWING|FIXING|REVIEW_PENDING|APPROVED|BLOCKED|USER_ACCEPTED) ;; *) echo "bad status $st" >&2; exit 2;; esac
    printf '%s\tTASK\t%s\t%s\t%s\n' "$(now)" "$n" "$st" "$(clean "${5:-}")" >> "$ev" ;;
  review)
    n=${3:?N}; v=${4:?VERDICT}; c=${5:?crit}; i=${6:?imp}; m=${7:?model}
    case "$v" in APPROVED|CHANGES) ;; *) echo "bad verdict $v" >&2; exit 2;; esac
    printf '%s\tREVIEW\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(now)" "$n" "$v" "$c" "$i" "$(clean "$m")" "${8:-0}" >> "$ev" ;;
  tests)
    r=${3:?PASS|FAIL}
    case "$r" in PASS|FAIL) ;; *) echo "bad result $r" >&2; exit 2;; esac
    printf '%s\tTESTS\t%s\t%s\n' "$(now)" "$r" "$(clean "${4:-}")" >> "$ev" ;;
  note)
    printf '%s\tNOTE\t%s\n' "$(now)" "$(clean "${3:-}")" >> "$ev" ;;
  status|verify)
    [ -f "$ev" ] || { echo "no ledger at $ev" >&2; exit 1; }
    awk -F'\t' -v mode="$cmd" '
      $2=="TASK"   { st[$3]=$4; if(!($3 in seen)){seen[$3]=1; order[++n]=$3}; last_change=NR }
      $2=="REVIEW" { rv[$3]=$4; rc[$3]=$5; ri[$3]=$6; rm[$3]=$7; last_review=NR; last_change=NR }
      $2=="TESTS"  { tr=$3; tr_line=NR }
      END {
        bad=0
        for(k=1;k<=n;k++){ t=order[k]
          line=sprintf("task %s: status=%s review=%s crit=%s imp=%s model=%s", t, st[t], (t in rv?rv[t]:"none"), rc[t], ri[t], rm[t])
          if(mode=="status"){ print line; continue }
          if(st[t]=="USER_ACCEPTED") continue
          if(st[t]!="APPROVED"){ print "BLOCK: task " t " status is " st[t]; bad=1; continue }
          if(!(t in rv)){ print "BLOCK: task " t " has no reviewer verdict"; bad=1; continue }
          if(rv[t]!="APPROVED" || rc[t]+0>0 || ri[t]+0>0){ print "BLOCK: task " t " review not clean (" rv[t] ", crit=" rc[t] ", imp=" ri[t] ")"; bad=1 }
        }
        if(mode=="status"){ print "tests: " (tr==""?"none":tr); exit 0 }
        if(n==0){ print "BLOCK: no tasks recorded"; bad=1 }
        if(tr!="PASS"){ print "BLOCK: final tests not recorded as PASS"; bad=1 }
        else if(tr_line<last_change){ print "BLOCK: tests ran before the last task/review change; re-run final tests"; bad=1 }
        if(!bad) print "OK: all tasks reviewed and approved, final tests passed"
        exit bad
      }' "$ev" ;;
  *) echo "unknown command: $cmd" >&2; exit 2 ;;
esac
