#!/bin/sh
# Synthetic CLI regressions for the Fable findings. No network or installs.
# Usage: sh tests/bench/fable-regressions.sh /absolute/new-or-empty-directory
# Fixtures (including private Git repositories) remain in that directory.
set -eu
umask 077
unset CDPATH
[ "$#" -eq 1 ] || { echo "usage: $0 /absolute/new-or-empty-directory" >&2; exit 2; }
case $1 in /*) ;; *) echo "absolute work directory required" >&2; exit 2 ;; esac
mkdir -p "$1"
W=$(cd "$1" && pwd)
[ -z "$(ls -A "$W")" ] || { echo "work directory must be empty" >&2; exit 2; }
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
KL=${KNOTLOG:-$ROOT/knotlog}
[ -f "$KL" ] || { echo "missing knotlog: $KL" >&2; exit 2; }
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
event() { printf '%s\n' '2026-06-15T10:12 | PostToolUse | Edit | notes/example.md' > "$V/.knotlog/activity.log"; }

# M2: unsafe later targets must be detected before any digest is appended.
# Git Bash can copy a file for ln -s when Windows symlinks are unavailable.
printf 'probe\n' > "$W/out/symlink-target"
if ln -s symlink-target "$W/out/symlink-probe" 2>/dev/null && [ -L "$W/out/symlink-probe" ]; then
for target in Threads.md Last-Session.md; do
  vault "m2-${target%.md}"
  event
  mkdir -p "$V/700-Sessions"
  printf 'unchanged\n' > "$V/real.md"
  ln -s real.md "$V/$target"
  for attempt in 1 2; do
    : "$attempt"
    KNOTLOG_HOOK=1 sh "$KL" remember >"$W/out/m2.out" 2>"$W/out/m2.err" || true
  done
  check "M2 $target: no daily note on unsafe target" test ! -e "$V/700-Sessions/$(date +%F).md"
  check "M2 $target: no watermark" test ! -e "$V/.knotlog/remembered"
done
else
  printf 'SKIP M2: real symbolic links are unavailable on this filesystem\n'
fi

# M3: simulate an append failure with a private cat shim, including the
# SessionStart && path where POSIX errexit is suppressed inside functions.
vault m3
event
realcat=$(command -v cat)
cat > "$W/bin/cat" <<'SHIM'
#!/bin/sh
if [ "${FAIL_APPEND:-0}" = 1 ]; then
  for arg do
    case $arg in */quipu-remember-*) : > "$INJECTED"; exit 1 ;; esac
  done
fi
exec "$REALCAT" "$@"
SHIM
chmod +x "$W/bin/cat"
REALCAT=$realcat
INJECTED=$W/out/m3-injected
export REALCAT INJECTED
printf '{}' | PATH="$W/bin:$PATH" FAIL_APPEND=1 KNOTLOG_HOOK=1 sh "$KL" hook-session-start >"$W/out/m3.out" 2>"$W/out/m3.err" || true
check "M3 append failure was injected" test -f "$INJECTED"
check "M3 failed append leaves watermark absent" test ! -e "$V/.knotlog/remembered"
kl remember >"$W/out/m3-retry.out" 2>"$W/out/m3-retry.err" || fail "M3 retry succeeds"
check "M3 retry records watermark" test -s "$V/.knotlog/remembered"
check "M3 retry records event" grep -q 'notes/example.md' "$V/700-Sessions/$(date +%F).md"

# M5: both tracked changes and untracked paths in a vault below the Git root.
vault m5
git -C "$V" init -q
mkdir -p "$V/sub/📥 Gelen" "$V/sub/notes"
printf 'old\n' > "$V/sub/📥 Gelen/çalışma.md"
git -C "$V" add -- sub
git -C "$V" -c user.name=Fixture -c user.email=fixture@example.invalid -c core.hooksPath=/dev/null commit -qm baseline
printf 'changed\n' >> "$V/sub/📥 Gelen/çalışma.md"
printf 'new\n' > "$V/sub/notes/özet.md"
V=$V/sub
mkdir -p "$V/.knotlog"
printf 'lang=en\nlayout=plain\n' > "$V/.knotlog/config"
KNOTLOG_VAULT=$V QUIPU_VAULT=$V
export KNOTLOG_VAULT QUIPU_VAULT
kl capture --git >"$W/out/m5.out" 2>"$W/out/m5.err" || fail "M5 capture succeeds"
check "M5 tracked Unicode relative path" grep -Fq ' | 📥 Gelen/çalışma.md' "$V/.knotlog/activity.log"
check "M5 untracked Unicode relative path" grep -Fq ' | notes/özet.md' "$V/.knotlog/activity.log"

# M6: a live lock prevents both destructive commands from editing. Replace
# sleep only for this contention probe so its bounded retry is fast.
vault m6
mkdir "$V/.knotlog/remember.lock"
printf '%s\n' "$$" > "$V/.knotlog/remember.lock/pid"
printf '%s\n' '<!-- knotlog:threads:start -->' '### Active threads' '' '### Closed threads' '- Old entry' '- New entry' '<!-- knotlog:threads:end -->' > "$V/Threads.md"
cp "$V/Threads.md" "$W/out/m6.before"
cat > "$W/bin/sleep" <<'SHIM'
#!/bin/sh
exit 0
SHIM
chmod +x "$W/bin/sleep"
for action in compact archive; do
  case $action in
    compact) PATH="$W/bin:$PATH" kl compact --keep 1 --apply >"$W/out/m6-$action.out" 2>&1 || : ;;
    archive) PATH="$W/bin:$PATH" kl archive 'Closed threads' >"$W/out/m6-$action.out" 2>&1 || : ;;
  esac
  check "M6 $action preserves source under live lock" cmp -s "$V/Threads.md" "$W/out/m6.before"
  check "M6 $action preserves lock owner" grep -qx "$$" "$V/.knotlog/remember.lock/pid"
done
rm "$V/.knotlog/remember.lock/pid"
rmdir "$V/.knotlog/remember.lock"

# L6: incomplete bridge markers must never discard the user's trailing text.
vault l6
printf '%s\n' 'before' '<!-- knotlog:context:start -->' 'keep trailing user text' > "$V/AGENTS.md"
printf '%s\n' 'other file' > "$V/CLAUDE.md"
cp "$V/AGENTS.md" "$W/out/l6.before"
kl context --bridge >"$W/out/l6.out" 2>"$W/out/l6.err" || :
check "L6 bridge preserves unclosed block" cmp -s "$V/AGENTS.md" "$W/out/l6.before"
# An unclosed pin must not exempt the remainder from the context budget.
vault l6pin
printf 'ctx_max=2000\n' >> "$V/.knotlog/config"
{
  printf '%s\n' '<!-- knotlog:pin:start -->'
  i=0
  while [ "$i" -lt 200 ]; do printf 'long ordinary content %04d xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n' "$i"; i=$((i+1)); done
} > "$V/Threads.md"
kl context >"$W/out/l6pin.out" 2>"$W/out/l6pin.err" || :
size=$(wc -c < "$W/out/l6pin.out" | tr -d ' ')
check "L6 unclosed pin respects budget" test "$size" -le 2000

# L8: only added hunk lines count. No real credentials are used.
vault l8
git -C "$V" init -q
fake=$(printf 'sk-%s' 'abcdefghijklmnopqrstuvwxyz123456')
printf '%s\n' "$fake" > "$V/sample.txt"
git -C "$V" add sample.txt
git -C "$V" -c user.name=Fixture -c user.email=fixture@example.invalid -c core.hooksPath=/dev/null commit -qm baseline
printf 'clean\n' > "$V/sample.txt"
git -C "$V" add sample.txt
if (cd "$V" && sh "$ROOT/hooks/pre-commit") >"$W/out/l8-remove.out" 2>&1; then pass "L8 removal allowed"; else fail "L8 removal allowed"; fi
git -C "$V" -c user.name=Fixture -c user.email=fixture@example.invalid -c core.hooksPath=/dev/null commit -qm clean
printf '++%s\n' "$fake" > "$V/sample.txt"
git -C "$V" add sample.txt
if (cd "$V" && sh "$ROOT/hooks/pre-commit") >"$W/out/l8-add.out" 2>&1; then fail "L8 added ++ content rejected"; else pass "L8 added ++ content rejected"; fi

# L7: an example above the live threads block must stay byte-for-byte intact.
vault l7
printf '%s\n' '~~~' '<!-- knotlog:threads:start -->' '### Active threads' '- Example entry' \
  '<!-- knotlog:threads:end -->' '~~~' > "$W/out/l7-example"
{
  cat "$W/out/l7-example"
  printf '%s\n' '<!-- knotlog:threads:start -->' '### Active threads' '- Live entry' \
    '### Closed threads' '<!-- knotlog:threads:end -->'
} > "$V/Threads.md"
kl note --thread 'new-live-entry' >"$W/out/l7.out" 2>"$W/out/l7.err" || fail "L7 note succeeds"
head -n 6 "$V/Threads.md" > "$W/out/l7-prefix"
check "L7 fenced example unchanged" cmp -s "$W/out/l7-example" "$W/out/l7-prefix"
if awk '/^~~~/{f=!f; next} !f && /^### Active threads$/{active=1; next} !f && /^### /{active=0} !f && active && /new-live-entry/{found=1} END{exit !found}' "$V/Threads.md"; then
  pass "L7 note inserted in live active section"
else
  fail "L7 note inserted in live active section"
fi

# M4: private notes never appear in context query or search, while public
# notes with the same term remain discoverable.
vault m4
mkdir -p "$V/Kişisel İşler" "$V/notes"
printf 'zirconiumpublic sharedquasar\n' > "$V/notes/public.md"
printf 'zirconiumprivate sharedquasar\n' > "$V/Kişisel İşler/private.md"
kl index >"$W/out/m4-index.out" 2>&1 || fail "M4 index succeeds"
for mode in search context; do
  case $mode in
    search) kl search --brief sharedquasar >"$W/out/m4-$mode.out" 2>"$W/out/m4-$mode.err" || fail "M4 search succeeds" ;;
    context) env KNOTLOG_CTX_QUERY_TIMEOUT=30 sh "$KL" context --query sharedquasar </dev/null >"$W/out/m4-$mode.out" 2>"$W/out/m4-$mode.err" || fail "M4 context succeeds" ;;
  esac
  check "M4 $mode includes public note" grep -Fq 'notes/public.md' "$W/out/m4-$mode.out"
  if grep -Eq 'Kişisel İşler|zirconiumprivate' "$W/out/m4-$mode.out"; then fail "M4 $mode hides private note"; else pass "M4 $mode hides private note"; fi
done
printf 'Failures: %s\nFixtures: %s\n' "$fails" "$W"
[ "$fails" -eq 0 ]
