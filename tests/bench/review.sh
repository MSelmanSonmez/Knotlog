#!/bin/sh
# Checks `knotlog review` on synthetic fixtures.
#
#   sh tests/bench/review.sh WORKDIR
#
#   WORKDIR  new or empty directory (absolute path); fixtures stay for inspection
#   KNOTLOG  env: the knotlog script to check (default: this checkout's)
#
# Exits 1 on any mismatch, 2 on usage or setup errors. Never deletes anything,
# never touches git. Not called by run.sh.

[ "$#" -eq 1 ] || { echo "usage: $0 WORKDIR" >&2; exit 2; }
set -eu
umask 077
unset CDPATH
HERE=$(cd "$(dirname "$0")" && pwd) || exit 2
ROOT=$(cd "$HERE/../.." && pwd) || exit 2
KL=${KNOTLOG:-$ROOT/knotlog}
[ -f "$KL" ] || { echo "review: no knotlog at $KL" >&2; exit 2; }

case $1 in /*) ;; *) echo "use an absolute work directory" >&2; exit 2 ;; esac
mkdir -p "$1" || exit 2
W=$(cd "$1" && pwd) || exit 2
entries=$(ls -A "$W") || exit 2
[ -z "$entries" ] || { echo "review: $W is not empty" >&2; exit 2; }

mkdir -p "$W/home" "$W/xdg/config" "$W/xdg/data" "$W/xdg/cache" "$W/tmp" "$W/out" "$W/run"
V=$W/vault
mkdir -p "$V/.knotlog" "$V/events" "$V/notes" "$V/private"
printf 'lang=en\nlayout=en\nindex_exclude_prefix=private/\n' > "$V/.knotlog/config"

HOME=$W/home
XDG_CONFIG_HOME=$W/xdg/config
XDG_DATA_HOME=$W/xdg/data
XDG_CACHE_HOME=$W/xdg/cache
XDG_RUNTIME_DIR=$W/run
TMPDIR=$W/tmp
KNOTLOG_VAULT=$V
QUIPU_VAULT=$V
unset KNOTLOG_HOME QUIPU_HOME KNOTLOG_HOOK QUIPU_HOOK
export HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_RUNTIME_DIR TMPDIR KNOTLOG_VAULT QUIPU_VAULT

# ev FILE ID KEY [extra frontmatter lines...]; a default is left out when an
# extra line names the same key.
ev() {
  _f=$V/events/$1.md; _id=$2; _key=$3; shift 3
  {
    printf -- '---\nknotlog_event: 1\nid: %s\nkey: %s\n' "$_id" "$_key"
    for _d in 'kind: decision' 'project: atlas' 'origin: declaration' \
      'recorded_at: 2026-01-01' 'effective_from: 2026-01-01' 'source_ref: notes/src.md#^ok'; do
      _n=${_d%%:*}; _seen=0
      for _x in "$@"; do case $_x in "$_n":*) _seen=1 ;; esac; done
      [ "$_seen" = 1 ] || printf '%s\n' "$_d"
    done
    for _x in "$@"; do printf '%s\n' "$_x"; done
    printf -- '---\nsynthetic-body-marker\n'
  } > "$_f"
}

# --- fixtures ---
printf 'evidence ^ok\n' > "$V/notes/src.md"
printf -- '---\nexpires_at: 2026-06-15\n---\nevidence ^ok\n' > "$V/notes/old.md"
printf -- '---\nexpires_at: 2027-01-01\n---\nevidence ^ok\n' > "$V/notes/later.md"
printf -- '---\nexpires_at: soon\n---\nevidence ^ok\n' > "$V/notes/bad.md"
printf -- '---\nvalidity: rejected\n---\nevidence ^ok\n' > "$V/notes/rej.md"
printf 'hidden evidence ^ok\n' > "$V/private/secret.md"

# Nothing to report: healthy, historical, future, rejected, separate scopes.
ev ok h1 k-ok
ev old o1 k-sup 'source_ref: notes/old.md#^ok' 'expires_at: 2026-03-01'
ev new n1 k-sup 'supersedes: o1' 'recorded_at: 2026-02-01' 'effective_from: 2026-02-01'
ev lap la k-machine 'machine: laptop'
ev desk de k-machine 'machine: desktop'
ev beta o2 k-rival 'project: beta'
ev future f1 k-fut 'effective_from: 2027-01-01' 'source_ref: notes/src.md#^nope' 'supersedes: nothing'
ev rejected r1 k-rej 'validity: rejected' 'source_ref: notes/src.md#^nope'
ev fresh s2 k-fresh 'source_ref: notes/later.md#^ok'
# One issue or more each.
ev exp e1 k-exp 'expires_at: 2026-03-01'
ev rival1 m1 k-rival
ev rival2 m2 k-rival
ev wide w1 k-overlap
ev narrow w2 k-overlap 'machine: laptop'
ev baddate d1 k-baddate 'effective_from: 2026-02-30'
ev dual d3 k-dual 'effective_from: bad' 'origin: guess'
ev invalid i1 k-inv 'origin: guess'
ev clash d2 k-clash 'effective_from: 2026-05-01' 'expires_at: 2026-04-01'
ev dup1 dd k-dupa
ev dup2 dd k-dupb
ev cyc1 y1 k-cyc 'supersedes: y2'
ev cyc2 y2 k-cyc 'supersedes: y1'
ev ghost g1 k-ghost 'supersedes: nothing' 'source_ref: notes/src.md#^nope'
ev excl x1 k-excl 'source_ref: private/secret.md#^ok'
ev rejsrc x2 k-rejsrc 'source_ref: notes/rej.md#^ok'
ev nomark x3 k-nomark 'source_ref: notes/src.md#^nope'
ev cross1 p1 k-cross
ev cross2 q1 k-cross 'project: beta' 'supersedes: p1'
ev unk1 u1 k-unk
ev unk2 u2 k-unk 'supersedes: u1' 'origin: guess'
ev chain1 z1 k-chain 'supersedes: nothing'
ev chain2 z2 k-chain 'supersedes: z1'
ev chain3 z3 k-chain 'supersedes: z2'
ev stale s1 k-stale 'source_ref: notes/old.md#^ok'
ev srcdate s3 k-srcdate 'source_ref: notes/bad.md#^ok'

snapshot() { # out-file: every entry, then every regular file's checksum
  (cd "$V" && find . | LC_ALL=C sort && find . -type f -exec cksum {} + | LC_ALL=C sort) > "$1"
}

FAILS=0
PASS=0
ok() { PASS=$((PASS + 1)); }
bad() { FAILS=$((FAILS + 1)); printf 'FAIL %s\n' "$1"; }
expect() { # label expected actual
  if [ "$2" = "$3" ]; then ok; else bad "$1: want [$2] got [$3]"; fi
}
same() { # label file-a file-b
  if cmp -s "$2" "$3"; then ok; else bad "$1: $2 differs from $3"; fi
}
run() { # NAME args... ; stdout -> $W/out/NAME.tsv, rc in $RC
  _n=$1; shift
  RC=0
  sh "$KL" review "$@" </dev/null > "$W/out/$_n.tsv" 2> "$W/out/$_n.err" || RC=$?
}
rows() { # NAME issue: how many rows carry it
  awk -F '\t' -v i="$2" 'NR > 1 && $5 == i { n++ } END { print n + 0 }' "$W/out/$1.tsv"
}
TAB=$(printf '\t')
HEAD="id${TAB}project${TAB}machine${TAB}key${TAB}issue${TAB}related${TAB}source_ref${TAB}record"
row() { # id project machine key issue related source record
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\tevents/%s.md\n' "$@"
}
S='notes/src.md#^ok'
{
  row e1 atlas - k-exp expired - "$S" exp
  row m1 atlas - k-rival conflict m2 "$S" rival1
  row m2 atlas - k-rival conflict m1 "$S" rival2
  row w1 atlas - k-overlap conflict w2 "$S" wide
  row w2 atlas laptop k-overlap conflict w1 "$S" narrow
  row d1 atlas - k-baddate invalid_date - "$S" baddate
  row d3 atlas - k-dual invalid_date - "$S" dual
  row d3 atlas - k-dual invalid - "$S" dual
  row i1 atlas - k-inv invalid - "$S" invalid
  row d2 atlas - k-clash date_conflict - "$S" clash
  row dd atlas - k-dupa duplicate - "$S" dup1
  row dd atlas - k-dupb duplicate - "$S" dup2
  row y1 atlas - k-cyc cycle y2 "$S" cyc1
  row y2 atlas - k-cyc cycle y1 "$S" cyc2
  row g1 atlas - k-ghost broken_source - - ghost
  row g1 atlas - k-ghost orphan_supersedes nothing - ghost
  row x1 atlas - k-excl broken_source - - excl
  row x2 atlas - k-rejsrc broken_source - - rejsrc
  row x3 atlas - k-nomark broken_source - - nomark
  row q1 beta - k-cross cross_scope p1 "$S" cross2
  row u1 atlas - k-unk unknown u2 "$S" unk1
  row u2 atlas - k-unk invalid - "$S" unk2
  row z3 atlas - k-chain broken_link z1 "$S" chain3
  row s1 atlas - k-stale stale_source - 'notes/old.md#^ok' stale
  row s3 atlas - k-srcdate source_invalid_date - 'notes/bad.md#^ok' srcdate
} > "$W/out/rows.txt"
{ printf '%s\n' "$HEAD"; LC_ALL=C sort "$W/out/rows.txt"; } > "$W/out/expected.tsv"

# The snapshot is taken before knotlog has ever run on this vault.
snapshot "$W/out/before.txt"

run all --as-of 2026-06-15
expect "all rc" 0 "$RC"
same "exact output" "$W/out/expected.tsv" "$W/out/all.tsv"
expect "no body, hidden path or hidden text" 0 \
  "$(grep -c -e synthetic-body-marker -e private/ -e 'hidden evidence' "$W/out/all.tsv" || true)"

run again --as-of 2026-06-15
expect "query rc" 0 "$RC"
same "deterministic" "$W/out/all.tsv" "$W/out/again.tsv"

run before --as-of 2026-06-14
expect "query rc" 0 "$RC"
expect "source not yet stale" 0 "$(rows before stale_source)"
run early --as-of 2026-01-15
expect "query rc" 0 "$RC"
expect "not yet expired" 0 "$(rows early expired)"

run desktop --as-of 2026-06-15 --machine desktop
expect "query rc" 0 "$RC"
expect "desktop sees no laptop overlap" 0 "$(grep -c k-overlap "$W/out/desktop.tsv" || true)"

run beta --as-of 2026-06-15 --project beta
expect "query rc" 0 "$RC"
{ printf '%s\n' "$HEAD"; row q1 beta - k-cross cross_scope p1 "$S" cross2; } > "$W/out/expected-beta.tsv"
same "project filter" "$W/out/expected-beta.tsv" "$W/out/beta.tsv"

run baddate --as-of 2026-13-01
expect "bad as-of rc" 2 "$RC"
expect "bad as-of stdout" "" "$(cat "$W/out/baddate.tsv")"
run badflag --nope
expect "unknown flag rc" 2 "$RC"

# An inherited variable must not turn `decisions` into a review.
KL_DEC_REVIEW=1 sh "$KL" decisions --as-of 2026-06-15 </dev/null > "$W/out/decisions.tsv"
expect "decisions header" \
  "id${TAB}project${TAB}machine${TAB}key${TAB}kind${TAB}origin${TAB}state${TAB}source_ref${TAB}record" \
  "$(sed -n 1p "$W/out/decisions.tsv")"

snapshot "$W/out/after.txt"
same "vault unchanged" "$W/out/before.txt" "$W/out/after.txt"

# Ordinary notes only: header and nothing else, nothing created.
V=$W/oldvault
mkdir -p "$V/.knotlog" "$V/notes"
printf 'lang=en\nlayout=en\n' > "$V/.knotlog/config"
cp "$W/vault/notes/old.md" "$V/notes/"
KNOTLOG_VAULT=$V
QUIPU_VAULT=$V
snapshot "$W/out/old-before.txt"
run old
expect "old vault rc" 0 "$RC"
expect "old vault output" "$HEAD" "$(cat "$W/out/old.tsv")"
snapshot "$W/out/old-after.txt"
same "old vault unchanged" "$W/out/old-before.txt" "$W/out/old-after.txt"

printf 'review: pass=%s fail=%s work=%s\n' "$PASS" "$FAILS" "$W"
[ "$FAILS" -eq 0 ] || exit 1
exit 0
