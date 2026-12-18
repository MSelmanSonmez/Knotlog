#!/bin/sh
# Isolated synthetic regressions for watermark, privacy and bridge failures.
# Usage: sh tests/bench/luna-open-risks.sh /absolute/new-or-empty-directory
# KNOTLOG may point to another checkout's script (with its adjacent lib files).
set -eu
umask 077
unset CDPATH
[ "$#" -eq 1 ] || { echo "usage: $0 /absolute/new-or-empty-directory" >&2; exit 2; }
case $1 in /*) ;; *) echo 'absolute work directory required' >&2; exit 2 ;; esac
mkdir -p "$1"
W=$(cd "$1" && pwd)
[ -z "$(ls -A "$W")" ] || { echo 'work directory must be empty' >&2; exit 2; }
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
KL=${KNOTLOG:-$ROOT/knotlog}
[ -f "$KL" ] || { echo "missing $KL" >&2; exit 2; }
mkdir -p "$W/home" "$W/tmp" "$W/xdg" "$W/bin" "$W/out"
HOME=$W/home TMPDIR=$W/tmp XDG_CONFIG_HOME=$W/xdg/config XDG_DATA_HOME=$W/xdg/data XDG_CACHE_HOME=$W/xdg/cache XDG_RUNTIME_DIR=$W/xdg/run
GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export HOME TMPDIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_RUNTIME_DIR GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
unset KNOTLOG_HOME QUIPU_HOME KNOTLOG_HOOK QUIPU_HOOK KNOTLOG_CTX_MAX QUIPU_CTX_MAX KNOTLOG_LANG QUIPU_LANG
fails=0
pass() { printf 'PASS %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1"; fails=$((fails+1)); }
check() { label=$1; shift; if "$@"; then pass "$label"; else fail "$label"; fi; }
vault() {
  V=$W/$1
  mkdir -p "$V/.knotlog"
  printf 'lang=en\nlayout=plain\n' > "$V/.knotlog/config"
  KNOTLOG_VAULT=$V QUIPU_VAULT=$V
  export KNOTLOG_VAULT QUIPU_VAULT
}
kl() { sh "$KL" "$@" </dev/null; }
row_a='2026-06-15T10:12 | PostToolUse | Edit | notes/a.md'
row_b='2026-06-15T10:13 | PostToolUse | Edit | notes/b.md'
# Resolve the actual session folder from the installed layout.
daily() {
  folder=$(awk -F "$(printf '\t')" '$1=="sessions"{print $2;exit}' "$(dirname "$KL")/layout/plain.txt")
  printf '%s/%s/%s.md' "$V" "$folder" "$(date +%F)"
}
has_count() { grep -Fq "($2 events)" "$1"; }

# Same line already consumed, then a different line and an identical line.
vault duplicate
printf '%s\n' "$row_a" > "$V/.knotlog/activity.log"
kl remember >"$W/out/first" 2>&1 || fail 'initial remember'
printf '%s\n' "$row_b" "$row_a" >> "$V/.knotlog/activity.log"
kl remember >"$W/out/duplicate" 2>&1 || fail 'duplicate remember'
check 'duplicate after watermark includes both new rows' has_count "$(daily)" 2
cp "$(daily)" "$W/out/daily.before"
kl remember >"$W/out/repeat" 2>&1 || fail 'repeat remember'
check 'repeat remember is idempotent' cmp -s "$(daily)" "$W/out/daily.before"

# Capture triggers a real rotation. A duplicate of a consumed line in the
# new generation is still a new event.
vault rotation
printf '%s\n' "$row_a" > "$V/.knotlog/activity.log"
kl remember >"$W/out/rotation-first" 2>&1 || fail 'rotation initial remember'
KNOTLOG_LOG_MAX=1 kl capture --event PostToolUse --tool Edit --path notes/b.md >"$W/out/rotate" 2>&1 || fail 'capture rotation'
check 'previous generation retained' test -s "$V/.knotlog/activity.log.1"
printf '%s\n' "$row_a" >> "$V/.knotlog/activity.log"
kl remember >"$W/out/rotation-second" 2>&1 || fail 'rotation remember'
check 'identical row after rotation is new' has_count "$(daily)" 2

# Legacy last-line watermark remains readable, and malformed state cannot
# silently discard pending events. A fail-closed implementation may reject it.
vault legacy
printf '%s\n' "$row_a" "$row_b" > "$V/.knotlog/activity.log"
printf '%s\n' "$row_a" > "$V/.knotlog/remembered"
kl remember >"$W/out/legacy" 2>&1 || fail 'legacy remember'
check 'legacy consumes only pending row' has_count "$(daily)" 1
vault invalid
printf '%s\n' "$row_a" "$row_b" > "$V/.knotlog/activity.log"
printf '%s\n' 'not-a-valid-watermark' > "$V/.knotlog/remembered"
if kl remember >"$W/out/invalid" 2>&1; then
  check 'invalid watermark replays pending rows' has_count "$(daily)" 2
else
  check 'invalid watermark failure leaves daily absent' test ! -e "$(daily)"
  check 'invalid watermark failure leaves state unchanged' grep -qx 'not-a-valid-watermark' "$V/.knotlog/remembered"
fi

# Test both spellings as directories, with and without a symbol prefix.
# The public near-match guards against overbroad substring filtering.
nfd=$(printf 'Kis\314\247isel I\314\207s\314\247ler')
nfc='Kişisel İşler'
vault privacy
mkdir -p "$V/$nfc" "$V/$nfd" "$V/sub/🏠 $nfd" "$V/Eski $nfc" "$V/notes"
for dir in "$nfc" "$nfd" "sub/🏠 $nfd"; do
  printf 'sharedquasar private content\n' > "$V/$dir/secret-private.md"
done
printf 'sharedquasar public content\n' > "$V/notes/public.md"
printf 'sharedquasar public content\n' > "$V/Eski $nfc/near.md"
kl index >"$W/out/index" 2>&1 || fail 'privacy index'
for mode in search context; do
  case $mode in
    search) kl search --brief sharedquasar >"$W/out/$mode" 2>&1 || fail 'privacy search' ;;
    context) kl context --query sharedquasar >"$W/out/$mode" 2>&1 || fail 'privacy context' ;;
  esac
  check "$mode includes public" grep -Fq 'notes/public.md' "$W/out/$mode"
  check "$mode includes near match" grep -Fq "Eski $nfc/near.md" "$W/out/$mode"
  if grep -Fq 'secret-private.md' "$W/out/$mode"; then fail "$mode hides both private spellings"; else pass "$mode hides both private spellings"; fi
done
{
  for dir in "$nfc" "$nfd" "sub/🏠 $nfd"; do
    printf '%s | PostToolUse | Edit | %s/secret-private.md\n' "$(date +%Y-%m-%dT%H:%M)" "$dir"
  done
  printf '%s | PostToolUse | Edit | notes/public.md\n' "$(date +%Y-%m-%dT%H:%M)"
} > "$V/.knotlog/activity.log"
kl digest --date "$(date +%F)" --dry-run >"$W/out/digest" 2>&1 || fail 'privacy digest'
check 'digest includes public' grep -Fq 'notes/public.md' "$W/out/digest"
if grep -Fq 'secret-private.md' "$W/out/digest"; then fail 'digest masks private paths'; else pass 'digest masks private paths'; fi
kl context >"$W/out/private-context" 2>&1 || fail 'privacy context activity'
if grep -Fq 'secret-private.md' "$W/out/private-context"; then fail 'context activity hides private paths'; else pass 'context activity hides private paths'; fi

# Inject a failure specifically on the second destination replacement.
vault bridge
printf 'agents user text\n' > "$V/AGENTS.md"
printf 'claude user text\n' > "$V/CLAUDE.md"
cp "$V/AGENTS.md" "$W/out/agents.before"
cp "$V/CLAUDE.md" "$W/out/claude.before"
REALMV=$(command -v mv)
INJECTED=$W/out/mv-injected
export REALMV INJECTED
cat > "$W/bin/mv" <<'SHIM'
#!/bin/sh
for arg do
  case $arg in
    */CLAUDE.md) : > "$INJECTED"; exit 1 ;;
  esac
done
exec "$REALMV" "$@"
SHIM
chmod +x "$W/bin/mv"
if PATH="$W/bin:$PATH" kl context --bridge >"$W/out/bridge" 2>&1; then fail 'bridge reports second replacement failure'; else pass 'bridge reports second replacement failure'; fi
check 'second replacement failure injected' test -f "$INJECTED"
check 'bridge preserves first destination' cmp -s "$V/AGENTS.md" "$W/out/agents.before"
check 'bridge preserves second destination' cmp -s "$V/CLAUDE.md" "$W/out/claude.before"

printf 'luna-open-risks: failures=%s work=%s\n' "$fails" "$W"
[ "$fails" -eq 0 ]
