#!/bin/sh
# Checks `knotlog context --query` on synthetic fixtures, through the real CLI.
#
#   sh tests/bench/context-query.sh WORKDIR
#
#   WORKDIR  new or empty directory (absolute path); fixtures stay for inspection
#   KNOTLOG  env: the knotlog script to check (default: this checkout's)
#
# Exits 1 on any mismatch, 2 on usage or setup errors. Never deletes anything
# outside its own fixtures, never touches git. Not called by run.sh.

[ "$#" -eq 1 ] || { echo "usage: $0 WORKDIR" >&2; exit 2; }
set -eu
umask 077
unset CDPATH
HERE=$(cd "$(dirname "$0")" && pwd) || exit 2
ROOT=$(cd "$HERE/../.." && pwd) || exit 2
KL=${KNOTLOG:-$ROOT/knotlog}
[ -f "$KL" ] || { echo "context-query: no knotlog at $KL" >&2; exit 2; }

case $1 in /*) ;; *) echo "use an absolute work directory" >&2; exit 2 ;; esac
mkdir -p "$1" || exit 2
W=$(cd "$1" && pwd) || exit 2
entries=$(ls -A "$W") || exit 2
[ -z "$entries" ] || { echo "context-query: $W is not empty" >&2; exit 2; }

mkdir -p "$W/home" "$W/xdg/config" "$W/xdg/data" "$W/xdg/cache" "$W/tmp" "$W/out" "$W/run"
V=$W/vault
mkdir -p "$V/.knotlog" "$V/events" "$V/notes" "$V/private" "$V/archive"
printf 'lang=en\nlayout=en\nindex_exclude_prefix=private/\n' > "$V/.knotlog/config"

HOME=$W/home
XDG_CONFIG_HOME=$W/xdg/config
XDG_DATA_HOME=$W/xdg/data
XDG_CACHE_HOME=$W/xdg/cache
XDG_RUNTIME_DIR=$W/run
TMPDIR=$W/tmp
KNOTLOG_VAULT=$V
QUIPU_VAULT=$V
unset KNOTLOG_HOME QUIPU_HOME KNOTLOG_HOOK QUIPU_HOOK KNOTLOG_CTX_MAX QUIPU_CTX_MAX KNOTLOG_LANG QUIPU_LANG
export HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_RUNTIME_DIR TMPDIR KNOTLOG_VAULT QUIPU_VAULT

FAILS=0
PASS=0
ok() { PASS=$((PASS + 1)); }
bad() { FAILS=$((FAILS + 1)); printf 'FAIL %s\n' "$1"; }
expect() { # label expected actual
  if [ "$2" = "$3" ]; then ok; else bad "$1: want [$2] got [$3]"; fi
}
atmost() { # label limit actual
  if [ "$3" -le "$2" ]; then ok; else bad "$1: $3 is over $2"; fi
}
same() { # label file-a file-b
  if cmp -s "$2" "$3"; then ok; else bad "$1: $2 differs from $3"; fi
}
bytes() { wc -c < "$1" | tr -d ' '; }

# ev FILE ID KEY WORD [extra frontmatter lines...]; a default is left out when
# an extra line names the same key. The body holds the shared word and WORD.
ev() {
  _f=$V/events/$1.md; _id=$2; _key=$3; _w=$4; shift 4
  {
    printf -- '---\nknotlog_event: 1\nid: %s\nkey: %s\n' "$_id" "$_key"
    for _d in 'kind: decision' 'project: atlas' 'origin: declaration' \
      'recorded_at: 2026-01-01' 'effective_from: 2026-01-01' 'source_ref: notes/src.md#^ok'; do
      _n=${_d%%:*}; _seen=0
      for _x in "$@"; do case $_x in "$_n":*) _seen=1 ;; esac; done
      [ "$_seen" = 1 ] || printf '%s\n' "$_d"
    done
    for _x in "$@"; do printf '%s\n' "$_x"; done
    printf -- '---\nevent text quasar %s\n' "$_w"
  } > "$_f"
}
note() { # FILE WORD [front matter lines...]: a note whose body holds quasar and WORD
  _f=$V/$1; _w=$2; shift 2
  {
    if [ "$#" -gt 0 ]; then printf -- '---\n'; for _x in "$@"; do printf '%s\n' "$_x"; done; printf -- '---\n'; fi
    printf 'note text quasar %s\n' "$_w"
  } > "$_f"
}

# --- fixtures: ordinary notes ---
printf 'evidence ^ok\n' > "$V/notes/src.md"
printf -- '---\nexpires_at: 2026-06-15\n---\nevidence ^ok\n' > "$V/notes/old.md"
note notes/plain.md zebraplain
note notes/futexp.md zebrafut 'expires_at: 2027-01-01'
note notes/expired.md zebraexpired 'expires_at: 2026-03-01'
note notes/badexp.md zebrabadexp 'expires_at: soon'
note notes/rejected.md zebrarej 'validity: rejected'
note notes/scoped.md zebrascoped 'project: beta'
note notes/late.md zebralate
note notes/gone.md zebragone
note notes/moved.md zebramoved
note archive/old.md zebraarchive
note private/secret.md zebrasecret
printf -- '---\nproject: x\nzebraopen quasar\n' > "$V/notes/open.md"
LONGNAME=$(awk 'BEGIN { s = ""; for (i = 0; i < 170; i++) s = s "a"; print s }')
note "notes/$LONGNAME.md" zebralongpath
# --- fixtures: decision events (all atlas unless said) ---
ev cur h1 k-cur zebracur
ev lap la k-m zebralap 'machine: laptop'
ev desk de k-m zebradesk 'machine: desktop'
ev beta b1 k-beta zebrabeta 'project: beta'
ev old o1 k-sup zebraold 'source_ref: notes/old.md#^ok' 'expires_at: 2026-03-01'
ev new n1 k-sup zebranew 'supersedes: o1' 'recorded_at: 2026-02-01' 'effective_from: 2026-02-01'
ev rival1 m1 k-rival zebrarival1
ev rival2 m2 k-rival zebrarival2
ev exp e1 k-exp zebraexp 'expires_at: 2026-03-01'
ev stale s1 k-stale zebrastale 'source_ref: notes/old.md#^ok'
ev rej r1 k-rej zebrarejev 'validity: rejected'
ev inv i1 k-inv zebrainv 'origin: guess'
ev fut f1 k-fut zebrafuture 'effective_from: 2027-01-01'

# --- the index is built, THEN the vault changes under it ---
sh "$KL" index </dev/null >/dev/null
note notes/late.md zebralate 'validity: rejected'
rm "$V/notes/gone.md"
mv "$V/notes/moved.md" "$V/private/moved.md"
printf 'index_exclude=archive\n' >> "$V/.knotlog/config"

snapshot() { # out-file: every entry, then every regular file's checksum
  (cd "$V" && find . | LC_ALL=C sort && find . -type f -exec cksum {} + | LC_ALL=C sort) > "$1"
}
snapshot "$W/out/before.txt"

run() { # NAME args... ; stdout -> out/NAME.txt, stderr -> out/NAME.err, rc in $RC
  _n=$1; shift
  RC=0
  sh "$KL" context "$@" </dev/null > "$W/out/$_n.txt" 2> "$W/out/$_n.err" || RC=$?
}
runcm() { # NAME CTX_MAX args...
  _n=$1; _cm=$2; shift 2
  RC=0
  KNOTLOG_CTX_MAX=$_cm sh "$KL" context "$@" </dev/null > "$W/out/$_n.txt" 2> "$W/out/$_n.err" || RC=$?
}
section() { sed -n '/(context --query):$/,$p' "$W/out/$1.txt"; }
shown() { # NAME PATH: 1 when the text output quotes that path
  section "$1" | grep -c -x -e "- $2" || true
}
items() { section "$1" | grep -c '^- ' || true; }
cutlines() { section "$1" | grep -c '[.][.][.]$' || true; }
AS=2026-06-15

# --- ordinary notes and current events that must be quoted ---
for pair in notes/plain.md:zebraplain notes/futexp.md:zebrafut notes/scoped.md:zebrascoped \
  events/cur.md:zebracur events/lap.md:zebralap events/desk.md:zebradesk events/beta.md:zebrabeta \
  events/new.md:zebranew; do
  p=${pair%%:*}; w=${pair#*:}
  run "yes-$w" --query "$w" --as-of $AS
  expect "$w rc" 0 "$RC"
  expect "$w quoted" 1 "$(shown "yes-$w" "$p")"
done

# --- everything else is refused, stale index or not ---
for w in zebraexpired zebrabadexp zebrarej zebralate zebragone zebramoved zebraarchive zebrasecret zebraopen \
  zebrarival1 zebrarival2 zebraexp zebrastale zebrarejev zebrainv zebrafuture zebraold; do
  run "no-$w" --query "$w" --as-of $AS
  expect "$w rc" 0 "$RC"
  expect "$w not quoted" 0 "$(items "no-$w")"
  expect "$w no heading" 0 "$(grep -c '(context --query):' "$W/out/no-$w.txt" || true)"
done

# --- scope flags ---
run proj-atlas-beta --query zebrabeta --project atlas --as-of $AS
expect "atlas hides beta event" 0 "$(items proj-atlas-beta)"
run proj-atlas-scoped --query zebrascoped --project atlas --as-of $AS
expect "atlas hides beta note" 0 "$(items proj-atlas-scoped)"
run proj-atlas-cur --query zebracur --project atlas --as-of $AS
expect "atlas keeps atlas event" 1 "$(shown proj-atlas-cur events/cur.md)"
run proj-beta-beta --query zebrabeta --project beta --as-of $AS
expect "beta keeps beta event" 1 "$(shown proj-beta-beta events/beta.md)"
run proj-beta-scoped --query zebrascoped --project beta --as-of $AS
expect "beta keeps beta note" 1 "$(shown proj-beta-scoped notes/scoped.md)"
run proj-beta-cur --query zebracur --project beta --as-of $AS
expect "beta hides atlas event" 0 "$(items proj-beta-cur)"
run mach-lap-desk --query zebradesk --machine laptop --as-of $AS
expect "laptop hides desktop event" 0 "$(items mach-lap-desk)"
run mach-lap-lap --query zebralap --machine laptop --as-of $AS
expect "laptop keeps laptop event" 1 "$(shown mach-lap-lap events/lap.md)"
run mach-lap-cur --query zebracur --machine laptop --as-of $AS
expect "laptop keeps project-wide event" 1 "$(shown mach-lap-cur events/cur.md)"
run mach-desk-lap --query zebralap --machine desktop --as-of $AS
expect "desktop hides laptop event" 0 "$(items mach-desk-lap)"

# --- the as-of date moves what is live ---
run early-exp --query zebraexp --as-of 2026-01-15
expect "not yet expired event" 1 "$(shown early-exp events/exp.md)"
run early-stale --query zebrastale --as-of 2026-01-15
expect "source not yet stale" 1 "$(shown early-stale events/stale.md)"
run early-note --query zebraexpired --as-of 2026-01-15
expect "not yet expired note" 1 "$(shown early-note notes/expired.md)"
run early-fut --query zebrafuture --as-of 2026-01-15
expect "future event stays out" 0 "$(items early-fut)"

# --- up to five, distinct, whole, live, stable ---
run many --query quasar --as-of $AS
expect "many rc" 0 "$RC"
expect "five items" 5 "$(items many)"
expect "distinct" "" "$(section many | sed -n 's/^- //p' | LC_ALL=C sort | uniq -d)"
expect "no refused path" 0 "$(section many | grep -c -E '^- (private/|archive/|notes/(expired|badexp|rejected|late|gone|moved|open|old)[.]md|events/(rival1|rival2|exp|stale|rej|inv|fut|old)[.]md)$' || true)"
missing=0
for p in $(section many | sed -n 's/^- //p'); do [ -f "$V/$p" ] || missing=$((missing + 1)); done
expect "every quoted path is a live file" 0 "$missing"
run many2 --query quasar --as-of $AS
section many > "$W/out/many.sec"
section many2 > "$W/out/many2.sec"
same "deterministic" "$W/out/many.sec" "$W/out/many2.sec"

# --- the fixed part is preserved; no match means the same bytes ---
run base
run none --query zebranothing --as-of $AS
expect "none rc" 0 "$RC"
tail -n +2 "$W/out/base.txt" > "$W/out/base.tail"
tail -n +2 "$W/out/none.txt" > "$W/out/none.tail"
same "no match: the fixed part, byte for byte" "$W/out/base.tail" "$W/out/none.tail"
run withq --query quasar --as-of $AS
sed -n '1,/^Related notes/p' "$W/out/withq.txt" | sed '$d' | tail -n +2 > "$W/out/withq.head"
same "fixed part is the prefix" "$W/out/base.tail" "$W/out/withq.head"
run plainjson --json SessionStart
expect "plain json has no section" 0 "$(grep -c '(context --query):' "$W/out/plainjson.txt" || true)"

# --- arguments ---
run e1 --query ''
expect "empty query rc" 2 "$RC"
expect "empty query prints nothing" 0 "$(bytes "$W/out/e1.txt")"
run e2 --query '   '
expect "blank query rc" 2 "$RC"
expect "blank query prints nothing" 0 "$(bytes "$W/out/e2.txt")"
run e3 --query
expect "missing value rc" 2 "$RC"
run e4 --project atlas
expect "scope without query rc" 2 "$RC"
run e5 --query quasar --bridge
expect "bridge rc" 2 "$RC"
run e6 --query quasar --as-of 2026-13-01
expect "bad date rc" 2 "$RC"
expect "bad date prints nothing" 0 "$(bytes "$W/out/e6.txt")"
run e7 --query quasar --project 'bad name'
expect "bad project rc" 2 "$RC"
run e8 --query quasar --machine 'bad/name'
expect "bad machine rc" 2 "$RC"
run e9 --query quasar --json Stop
expect "Stop rc" 2 "$RC"
run e10 --query quasar --as-of
expect "missing date rc" 2 "$RC"

# --- strict byte budget, text and JSON, over a sweep of ctx_max ---
sweep() { # LABEL BASEBYTES args...: every ctx_max from just under the base upward
  _l=$1; _b=$2; shift 2
  _cm=$((_b - 3)); _fail=0; _extra=0; _top=$((_b + 420))
  while [ "$_cm" -le "$_top" ]; do
    runcm "$_l-$_cm" "$_cm" "$@"
    _sz=$(bytes "$W/out/$_l-$_cm.txt")
    case $RC in
      0)
        atmost "$_l ctx_max=$_cm" "$_cm" "$_sz"
        if [ "$_sz" -gt "$_b" ]; then _extra=$((_extra + 1)); fi ;;
      1) _fail=$((_fail + 1)); expect "$_l ctx_max=$_cm fails closed" 0 "$_sz" ;;
      *) bad "$_l ctx_max=$_cm: rc $RC" ;;
    esac
    _cm=$((_cm + 17))
  done
  [ "$_fail" -ge 1 ] && ok || bad "$_l: never failed closed below the fixed part"
  [ "$_extra" -ge 1 ] && ok || bad "$_l: never added a note"
}
BT=$(bytes "$W/out/base.txt")
sweep text "$BT" --query quasar --as-of $AS
run basejson --json SessionStart
BJ=$(bytes "$W/out/basejson.txt")
sweep json "$BJ" --query quasar --as-of $AS --json SessionStart
# Exactly the fixed part's room: zero room, zero extras.
runcm zero-text "$BT" --query quasar --as-of $AS
expect "zero room rc" 0 "$RC"
expect "zero room: no heading" 0 "$(grep -c '(context --query):' "$W/out/zero-text.txt" || true)"
atmost "zero room bytes" "$BT" "$(bytes "$W/out/zero-text.txt")"
runcm zero-json "$BJ" --query quasar --as-of $AS --json SessionStart
expect "zero json rc" 0 "$RC"
expect "zero json bytes" "$BJ" "$(bytes "$W/out/zero-json.txt")"
runcm under "$((BT - 1))" --query quasar --as-of $AS
expect "base over ctx_max: rc" 1 "$RC"
expect "base over ctx_max: stdout" 0 "$(bytes "$W/out/under.txt")"
expect "base over ctx_max: message" 1 "$(grep -c 'ctx_max' "$W/out/under.err" || true)"

# --- a path too long for the room is skipped, the next one taken ---
runcm skiplong "$((BT + 230))" --query quasar --as-of $AS
expect "skip rc" 0 "$RC"
expect "oversized path skipped" 0 "$(grep -c "$LONGNAME" "$W/out/skiplong.txt" || true)"
atmost "skip items" 5 "$(items skiplong)"
expect "something else is quoted" 1 "$([ "$(items skiplong)" -ge 1 ] && echo 1 || echo 0)"
runcm fitlong "$((BT + 700))" --query zebralongpath --as-of $AS
expect "long path quoted whole when it fits" 1 "$(shown fitlong "notes/$LONGNAME.md")"

# --- JSON hook shapes carry the same limit ---
runcm ups 1500 --query quasar --as-of $AS --json UserPromptSubmit
expect "UserPromptSubmit rc" 0 "$RC"
atmost "UserPromptSubmit bytes" 1500 "$(bytes "$W/out/ups.txt")"
expect "json is one line" 1 "$(wc -l < "$W/out/zero-json.txt" | tr -d ' ')"
runcm cur 4000 --query quasar --as-of $AS --json SessionStart --cursor
atmost "cursor bytes" 4000 "$(bytes "$W/out/cur.txt")"

snapshot "$W/out/after.txt"
same "vault unchanged" "$W/out/before.txt" "$W/out/after.txt"
printf "pending\n" > "$V/.knotlog/needs_review"
run pending --query quasar --json SessionStart
expect "query preserves review reminder" pending "$(cat "$V/.knotlog/needs_review")"

# --- Turkish vault: a long first note, UTF-8 paths, JSON budget ---
V=$W/trvault
mkdir -p "$V/.knotlog" "$V/notlar"
printf 'lang=tr\nlayout=tr\n' > "$V/.knotlog/config"
KNOTLOG_VAULT=$V
QUIPU_VAULT=$V
{
  printf -- '# Uzun not\n\n'
  i=0
  while [ "$i" -lt 60 ]; do
    printf 'Bugün çalışma planı İstanbul şirketi için hazırlandı, çalışma notları güncellendi %s.\n' "$i"
    i=$((i + 1))
  done
} > "$V/notlar/uzun.md"
printf 'Kısa çalışma notu birinci.\n' > "$V/notlar/a.md"
printf 'Kısa çalışma notu ikinci, öğrenilen şeyler.\n' > "$V/notlar/b.md"
printf 'Üçüncü çalışma notu: ığüşöç.\n' > "$V/notlar/c.md"
printf 'çalışma günlüğü: bugün her şey yolunda.\n' > "$V/notlar/çalışma-günlüğü.md"
i=1
while [ "$i" -le 12 ]; do
  printf 'Alakasız metin numara %s.\n' "$i" > "$V/notlar/x$i.md"
  i=$((i + 1))
done
sh "$KL" index </dev/null >/dev/null
snapshot "$W/out/tr-before.txt"
run trbase
TBT=$(bytes "$W/out/trbase.txt")
run trbasej --json SessionStart
TBJ=$(bytes "$W/out/trbasej.txt")
runcm trtext "$((TBT + 900))" --query 'çalışma'
expect "tr text rc" 0 "$RC"
expect "tr text: five notes" 5 "$(items trtext)"
atmost "tr text bytes" "$((TBT + 900))" "$(bytes "$W/out/trtext.txt")"
expect "tr text: the long note is quoted" 1 "$(shown trtext notlar/uzun.md)"
# Fair share: only the long note may be cut; the short ones are quoted whole.
expect "tr text: only the long excerpt is cut" 1 "$(cutlines trtext)"
runcm trjson "$((TBJ + 900))" --query 'çalışma' --json SessionStart
expect "tr json rc" 0 "$RC"
atmost "tr json bytes" "$((TBJ + 900))" "$(bytes "$W/out/trjson.txt")"
expect "tr json: five notes" 5 "$(grep -o -F -e '- notlar/' "$W/out/trjson.txt" | wc -l | tr -d ' ')"
expect "tr json is one line" 1 "$(wc -l < "$W/out/trjson.txt" | tr -d ' ')"
# A sweep over many limits: never over, whatever the escaping costs.
cm=$((TBJ - 2))
tr_fail=0
while [ "$cm" -le $((TBJ + 700)) ]; do
  runcm "trs-$cm" "$cm" --query 'çalışma' --json SessionStart
  sz=$(bytes "$W/out/trs-$cm.txt")
  case $RC in
    0) atmost "tr json sweep ctx_max=$cm" "$cm" "$sz" ;;
    1) tr_fail=$((tr_fail + 1)); expect "tr json sweep ctx_max=$cm fails closed" 0 "$sz" ;;
    *) bad "tr json sweep ctx_max=$cm: rc $RC" ;;
  esac
  cm=$((cm + 23))
done
[ "$tr_fail" -ge 1 ] && ok || bad "tr json sweep: never failed closed below the fixed part"
snapshot "$W/out/tr-after.txt"
same "tr vault unchanged" "$W/out/tr-before.txt" "$W/out/tr-after.txt"

printf 'context-query: pass=%s fail=%s work=%s\n' "$PASS" "$FAILS" "$W"
[ "$FAILS" -eq 0 ] || exit 1
exit 0
