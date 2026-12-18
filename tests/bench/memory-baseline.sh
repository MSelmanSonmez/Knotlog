#!/bin/sh
# Memory-retrieval regression baseline for the current `knotlog` CLI.
#
#   sh tests/bench/memory-baseline.sh WORKDIR
#
#   WORKDIR  new or empty directory (absolute path); fixtures stay for inspection
#   KNOTLOG  env: the knotlog script to measure (default: this checkout's)
#
# Builds a small synthetic vault (lang=en, layout=en) under WORKDIR, indexes
# it once, then checks: Turkish and English exact top-5 path sets, a hit that
# lives only in a long note's tail block, rejected notes hidden by default and
# visible with --all, index_exclude_prefix omitted even with --all, and an
# absent word returning nothing. Prints compact counts; exits 1 on any
# mismatch, 2 on usage errors. Never deletes anything, never touches git.
# Not called by run.sh.

[ "$#" -eq 1 ] || { echo "usage: $0 WORKDIR" >&2; exit 2; }
set -eu
umask 077
unset CDPATH
HERE=$(cd "$(dirname "$0")" && pwd) || exit 2
ROOT=$(cd "$HERE/../.." && pwd) || exit 2
KL=${KNOTLOG:-$ROOT/knotlog}
[ -f "$KL" ] || { echo "memory-baseline: no knotlog at $KL" >&2; exit 2; }

case $1 in /*) ;; *) echo "use an absolute work directory" >&2; exit 2 ;; esac
mkdir -p "$1" || exit 2
W=$(cd "$1" && pwd) || exit 2
entries=$(ls -A "$W") || exit 2
[ -z "$entries" ] || { echo "memory-baseline: $W is not empty" >&2; exit 2; }

mkdir -p "$W/home" "$W/xdg/config" "$W/xdg/data" "$W/xdg/cache" "$W/tmp" "$W/out" || exit 2
V=$W/vault
mkdir "$V" "$W/run" || exit 2
mkdir -p "$V/.knotlog" "$V/notes" "$V/private" || exit 2
printf 'lang=en\nlayout=en\nindex_exclude_prefix=private/\n' > "$V/.knotlog/config" || exit 2

HOME=$W/home
XDG_CONFIG_HOME=$W/xdg/config
XDG_DATA_HOME=$W/xdg/data
XDG_CACHE_HOME=$W/xdg/cache
TMPDIR=$W/tmp
XDG_RUNTIME_DIR=$W/run
KNOTLOG_VAULT=$V
QUIPU_VAULT=$V
unset KNOTLOG_HOME QUIPU_HOME KNOTLOG_HOOK QUIPU_HOOK
export KNOTLOG_VAULT XDG_RUNTIME_DIR
export HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME TMPDIR QUIPU_VAULT

note() { # file title body
  printf -- '---\ntitle: %s\n---\n# %s\n\n%s\n' "$2" "$2" "$3" > "$V/$1"
}

# --- fixtures ---
for i in 1 2 3 4 5; do
  note "notes/tr$i.md" "Turkce $i" "şeffaflık kaydı numara $i"
  note "notes/en$i.md" "English $i" "latticeword entry number $i"
done
note notes/noise1.md "Noise one" "completely unrelated gardening text"
note notes/noise2.md "Noise two" "another unrelated cooking text"
{
  printf -- '---\ntitle: longnote\n---\n# longnote\n\n'
  awk 'BEGIN { for (i = 0; i < 400; i++) printf "filler%d words ", i; print "" }'
  printf 'tailmarkerzeta\n'
} > "$V/notes/long.md"
printf -- '---\ntitle: rejected\nvalidity: rejected\n---\n# rejected\n\nrejectword body\n' > "$V/notes/rej.md"
note private/secret.md "Secret" "prefixword body"

FAILS=0
PASS=0
ok() { PASS=$((PASS + 1)); }
bad() { FAILS=$((FAILS + 1)); printf 'FAIL %s\n' "$1"; }

# run NAME args... ; stdout -> $W/out/NAME.txt, rc in $RC
run() {
  _n=$1; shift
  RC=0
  sh "$KL" "$@" </dev/null > "$W/out/$_n.txt" 2> "$W/out/$_n.err" || RC=$?
}
sorted() { sort "$W/out/$1.txt" | tr '\n' ' ' | sed 's/ $//'; }
expect() { # label expected actual
  if [ "$2" = "$3" ]; then ok; else bad "$1: want [$2] got [$3]"; fi
}
expect_rc() { # label rc
  if [ "$RC" -eq 0 ]; then ok; else bad "$1: exit $RC (see $W/out)"; fi
}

run index index
expect_rc "index"

ALL5_TR='notes/tr1.md notes/tr2.md notes/tr3.md notes/tr4.md notes/tr5.md'
ALL5_EN='notes/en1.md notes/en2.md notes/en3.md notes/en4.md notes/en5.md'

run tr search "şeffaflık" --limit 5 --paths
expect_rc "tr search"
expect "TR top-5" "$ALL5_TR" "$(sorted tr)"

run en search latticeword --limit 5 --paths
expect_rc "en search"
expect "EN top-5" "$ALL5_EN" "$(sorted en)"

run tail search tailmarkerzeta --limit 5 --paths
expect_rc "tail search"
expect "long-tail block" "notes/long.md" "$(sorted tail)"

run rej search rejectword --paths
expect_rc "rejected default"
expect "rejected hidden" "" "$(sorted rej)"

run rejall search rejectword --all --paths
expect_rc "rejected --all"
expect "rejected --all visible" "notes/rej.md" "$(sorted rejall)"

run pfx search prefixword --paths
expect_rc "prefix default"
expect "excluded prefix default" "" "$(sorted pfx)"

run pfxall search prefixword --all --paths
expect_rc "prefix --all"
expect "excluded prefix --all" "" "$(sorted pfxall)"

[ -s "$V/.knotlog/index.tsv" ] || exit 2
grep -q tailmarkerzeta "$V/.knotlog/blocks.tsv" || exit 2
private_rows=$(awk -F '\t' '$1 ~ /^private\//{n++} END{print n+0}' "$V/.knotlog/index.tsv")
expect "private index rows" 0 "$private_rows"

run absent search zzqxabsentword --paths
NM_RC=$RC
expect_rc "absent word"
expect "absent word no match" "" "$(sorted absent)"

printf 'memory-baseline: pass=%s fail=%s no_match_rc=%s work=%s\n' "$PASS" "$FAILS" "$NM_RC" "$W"
[ "$FAILS" -eq 0 ] || exit 1
exit 0
