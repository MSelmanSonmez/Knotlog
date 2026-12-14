#!/bin/sh
# Checks `knotlog decisions` on synthetic fixtures.
#
#   sh tests/bench/decisions.sh WORKDIR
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
[ -f "$KL" ] || { echo "decisions: no knotlog at $KL" >&2; exit 2; }

case $1 in /*) ;; *) echo "use an absolute work directory" >&2; exit 2 ;; esac
mkdir -p "$1" || exit 2
W=$(cd "$1" && pwd) || exit 2
entries=$(ls -A "$W") || exit 2
[ -z "$entries" ] || { echo "decisions: $W is not empty" >&2; exit 2; }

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

# ev FILE ID KEY [extra frontmatter lines...]; a later line may not repeat a
# key, so defaults are only written when no extra line names that key.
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
    printf -- '---\nsynthetic event body\n'
  } > "$_f"
}

# --- fixtures ---
printf 'evidence line ^ok\n\nfirst ^twice\n\nsecond ^twice\n\n```\ncode ^fenced\n```\n' > "$V/notes/src.md"
printf -- '---\nvalidity: rejected\n---\nold evidence ^ok\n' > "$V/notes/rejsrc.md"
printf 'hidden evidence ^ok\n' > "$V/private/secret.md"
printf 'outside evidence ^ok\n' > "$W/outside.md"
printf -- '---\ntitle: legacy\n---\nwe decided something long ago\n' > "$V/notes/legacy.md"

ev cur c1 k-cur
ev old o1 k-sup
ev new n1 k-sup 'supersedes: o1' 'recorded_at: 2026-02-01' 'effective_from: 2026-02-01'
ev exp e1 k-exp 'expires_at: 2026-03-01'
ev bro1 b1 k-bro
ev bro2 b2 k-bro 'supersedes: b1' 'source_ref: notes/src.md#^nope'
ev xp1 x1 k-xp
ev xp2 x2 k-xp 'supersedes: x1' 'expires_at: 2026-03-01'
ev dates d1 k-date 'effective_from: 2026-05-01' 'expires_at: 2026-04-01'
ev early1 h1 k-early 'effective_from: 2026-03-01'
ev early2 h2 k-early 'supersedes: h1' 'effective_from: 2026-02-01'
ev baddate d2 k-baddate 'effective_from: 2026-02-30'
ev cyc1 y1 k-cyc 'supersedes: y2'
ev cyc2 y2 k-cyc 'supersedes: y1'
ev dup1 dd k-dupa
ev dup2 dd k-dupb
ev rival1 m1 k-rival
ev rival2 m2 k-rival 'origin: inference'
ev cross1 p1 k-cross
ev cross2 q1 k-cross 'project: beta' 'supersedes: p1'
ev inv1 u1 k-inv
ev inv2 u2 k-inv 'supersedes: u1' 'origin: guess'
ev ghost g1 k-ghost 'supersedes: nothing-here'
ev rej1 r1 k-rej
ev rej2 r2 k-rej 'supersedes: r1' 'validity: rejected'
ev lap la k-machine 'machine: laptop'
ev desk de k-machine 'machine: desktop'
ev wide w1 k-overlap
ev narrow w2 k-overlap 'machine: laptop'
ev later f1 k-later 'effective_from: 2027-01-01'
ev escape s1 k-escape 'source_ref: ../outside.md#^ok'
ev abs s2 k-abs "source_ref: $W/outside.md#^ok"
ev excl s3 k-excl 'source_ref: private/secret.md#^ok'
ev twice s4 k-twice 'source_ref: notes/src.md#^twice'
ev fenced s5 k-fenced 'source_ref: notes/src.md#^fenced'
ev rejsrc s6 k-rejsrc 'source_ref: notes/rejsrc.md#^ok'
cp "$V/events/cur.md" "$V/private/hidden.md"

LINKS=0
cp "$V/events/cur.md" "$W/outside-event.md"
# Probe outside the vault: Git Bash `ln -s` may copy and still succeed.
if ln -s "$W/outside.md" "$W/link-probe" && [ -L "$W/link-probe" ]; then
  ln -s "$W/outside-event.md" "$V/events/linked.md"
  ln -s "$W/outside.md" "$V/notes/link.md"
  LINKS=1
  ev viaLink s7 k-link 'source_ref: notes/link.md#^ok'
fi

snapshot() { # out-file: every entry, then every regular file's checksum
  (cd "$V" && find . | LC_ALL=C sort && find . -type f -exec cksum {} + | LC_ALL=C sort) > "$1"
}
snapshot "$W/out/before.txt"

FAILS=0
PASS=0
ok() { PASS=$((PASS + 1)); }
bad() { FAILS=$((FAILS + 1)); printf 'FAIL %s\n' "$1"; }
expect() { # label expected actual
  if [ "$2" = "$3" ]; then ok; else bad "$1: want [$2] got [$3]"; fi
}
run() { # NAME args... ; stdout -> $W/out/NAME.tsv, rc in $RC
  _n=$1; shift
  RC=0
  sh "$KL" decisions "$@" </dev/null > "$W/out/$_n.tsv" 2> "$W/out/$_n.err" || RC=$?
}
col() { # NAME record column
  awk -F '\t' -v r="events/$2.md" -v c="$3" '$9 == r { print $c }' "$W/out/$1.tsv"
}
states() { # NAME record=state...
  _run=$1; shift
  for _p in "$@"; do expect "$_run ${_p%%=*}" "${_p#*=}" "$(col "$_run" "${_p%%=*}" 7)"; done
}
TAB=$(printf '\t')
HEAD="id${TAB}project${TAB}machine${TAB}key${TAB}kind${TAB}origin${TAB}state${TAB}source_ref${TAB}record"

run all --as-of 2026-06-15
expect "all rc" 0 "$RC"
expect "header" "$HEAD" "$(sed -n 1p "$W/out/all.tsv")"
states all cur=current old=historical new=current exp=expired \
  bro1=historical bro2=broken_source xp1=historical xp2=expired \
  dates=date_conflict early1=unknown early2=date_conflict baddate=invalid \
  cyc1=cycle cyc2=cycle dup1=duplicate dup2=duplicate rival1=conflict rival2=conflict \
  cross1=current cross2=cross_scope inv1=unknown inv2=invalid ghost=broken_link \
  rej1=current rej2=rejected lap=current desk=current wide=conflict narrow=conflict \
  later=future escape=broken_source abs=broken_source excl=broken_source \
  twice=broken_source fenced=broken_source rejsrc=broken_source
expect "exact row" "c1${TAB}atlas${TAB}-${TAB}k-cur${TAB}decision${TAB}declaration${TAB}current${TAB}notes/src.md#^ok${TAB}events/cur.md" \
  "$(grep 'events/cur\.md$' "$W/out/all.tsv")"
expect "unverified source is not echoed" "-" "$(col all escape 8)"
expect "row count" "$((36 + LINKS))" "$(awk 'END { print NR - 1 }' "$W/out/all.tsv")"
expect "no excluded or legacy rows" 0 "$(grep -c -e private/ -e legacy -e linked "$W/out/all.tsv" || true)"
[ "$LINKS" -eq 0 ] || states all viaLink=broken_source

run again --as-of 2026-06-15
if cmp -s "$W/out/all.tsv" "$W/out/again.tsv"; then ok; else bad "output is not deterministic"; fi

run past --as-of 2026-01-15
states past old=current new=future exp=current

run edge --as-of 2026-03-01
states edge exp=expired

run laptop --as-of 2026-06-15 --machine laptop
states laptop lap=current wide=conflict narrow=conflict
expect "laptop hides desktop" "" "$(col laptop desk 7)"
run desktop --as-of 2026-06-15 --machine desktop
states desktop desk=current wide=current
expect "desktop hides laptop" "" "$(col desktop lap 7)"

run beta --as-of 2026-06-15 --project beta
states beta cross2=cross_scope
expect "project filter" 1 "$(awk 'END { print NR - 1 }' "$W/out/beta.tsv")"

run baddate --as-of 2026-13-01
expect "bad as-of rc" 2 "$RC"
expect "bad as-of stdout" "" "$(cat "$W/out/baddate.tsv")"
run badflag --nope
expect "unknown flag rc" 2 "$RC"
run noval --project
expect "missing value rc" 2 "$RC"

snapshot "$W/out/after.txt"
if cmp -s "$W/out/before.txt" "$W/out/after.txt"; then ok; else bad "the vault changed"; fi

# An old vault: ordinary notes only, no index; header only and nothing created.
V=$W/oldvault
mkdir -p "$V/.knotlog" "$V/notes"
printf 'lang=en\nlayout=en\n' > "$V/.knotlog/config"
cp "$W/vault/notes/legacy.md" "$V/notes/"
KNOTLOG_VAULT=$V
QUIPU_VAULT=$V
# macOS custom folder icons have a CR suffix but are not Markdown.
if [ -z "${MSYSTEM:-}" ]; then printf icon > "$V/notes/Icon$(printf '\r')"; fi
snapshot "$W/out/old-before.txt"
run old
expect "old vault rc" 0 "$RC"
expect "old vault output" "$HEAD" "$(cat "$W/out/old.tsv")"
snapshot "$W/out/old-after.txt"
if cmp -s "$W/out/old-before.txt" "$W/out/old-after.txt"; then ok; else bad "the old vault changed"; fi

# A newline in a name fails closed (skipped where the filesystem refuses it).
NL='
'
if : > "$V/notes/two${NL}lines.md" 2>/dev/null; then
  run newline
  expect "newline name rc" 1 "$RC"
  expect "newline name output" "$HEAD" "$(cat "$W/out/newline.tsv")"
fi

# A chain that reaches a structural fault never becomes current. Successors are
# named to list both before (a-) and after (z-) their targets.
V=$W/chainvault
mkdir -p "$V/.knotlog" "$V/events" "$V/notes"
printf 'lang=en\nlayout=en\n' > "$V/.knotlog/config"
cp "$W/vault/notes/src.md" "$V/notes/"
printf -- '---\nvalidity: rejected\nvalidity: active\n---\nold evidence ^ok\n' > "$V/notes/twoval.md"
KNOTLOG_VAULT=$V
QUIPU_VAULT=$V

ev m-g1 g1 k-g 'supersedes: nothing-here'
ev a-g2 g2 k-g 'supersedes: g1'
ev z-g3 g3 k-g 'supersedes: g2'
ev z-h1 h1 k-h 'supersedes: nothing-here'
ev m-h2 h2 k-h 'supersedes: h1' 'source_ref: notes/src.md#^nope'
ev a-h3 h3 k-h 'supersedes: h2'
ev m-inv i1 k-i 'origin: guess'
ev a-inv i2 k-i 'supersedes: i1'
ev m-date d1 k-d 'effective_from: 2026-05-01' 'expires_at: 2026-04-01'
ev z-date d2 k-d 'supersedes: d1' 'effective_from: 2026-06-01'
ev m-cyc1 y1 k-y 'supersedes: y2'
ev m-cyc2 y2 k-y 'supersedes: y1'
ev a-cyc y3 k-y 'supersedes: y1'
ev m-dup1 dd k-u
ev m-dup2 dd k-u
ev z-dup u2 k-u 'supersedes: dd'
ev m-cross1 p1 k-p
ev m-cross2 p2 k-p 'project: beta' 'supersedes: p1'
ev a-cross p3 k-p 'project: beta' 'supersedes: p2'
ev m-fut f1 k-f 'recorded_at: 2027-01-01'
ev a-fut f2 k-f 'supersedes: f1'
ev m-rej r1 k-r 'validity: rejected'
ev z-rej r2 k-r 'supersedes: r1'
ev m-exp e1 k-e 'expires_at: 2026-03-01'
ev a-exp e2 k-e 'supersedes: e1'
ev m-src s1 k-s 'source_ref: notes/src.md#^nope'
ev z-src s2 k-s 'supersedes: s1'
ev twoval t1 k-t 'source_ref: notes/twoval.md#^ok'
ev revive t2 k-v 'validity: rejected' 'validity: active'

run chain --as-of 2026-06-15
expect "chain rc" 0 "$RC"
states chain m-g1=historical a-g2=historical z-g3=broken_link \
  z-h1=historical m-h2=historical a-h3=broken_link \
  m-inv=invalid a-inv=broken_link m-date=date_conflict z-date=broken_link \
  m-cyc1=cycle a-cyc=broken_link m-dup1=duplicate z-dup=broken_link \
  m-cross2=historical a-cross=broken_link m-fut=future a-fut=broken_link \
  m-rej=rejected z-rej=broken_link m-exp=historical a-exp=current \
  m-src=historical z-src=current twoval=broken_source revive=rejected

run badproject --as-of 2026-06-15 --project 'two words'
expect "bad project rc" 2 "$RC"
expect "bad project stdout" "" "$(cat "$W/out/badproject.tsv")"
run badmachine --as-of 2026-06-15 --machine '../laptop'
expect "bad machine rc" 2 "$RC"
expect "bad machine stdout" "" "$(cat "$W/out/badmachine.tsv")"

mkdir -p "$W/fakebin"
printf '#!/bin/sh\nexit 1\n' > "$W/fakebin/find"
chmod 700 "$W/fakebin/find"
OLDPATH=$PATH
PATH=$W/fakebin:$PATH
run findfail --as-of 2026-06-15
PATH=$OLDPATH
expect "find failure rc" 1 "$RC"
expect "find failure stdout" "" "$(cat "$W/out/findfail.tsv")"

CTL=$(printf '\001')
if : > "$V/notes/ctl${CTL}name.md" 2>/dev/null; then
  run control --as-of 2026-06-15
  expect "control name rc" 1 "$RC"
  expect "control name output" "$HEAD" "$(cat "$W/out/control.tsv")"
fi

printf 'decisions: pass=%s fail=%s symlinks=%s work=%s\n' "$PASS" "$FAILS" "$LINKS" "$W"
[ "$FAILS" -eq 0 ] || exit 1
exit 0
