#!/bin/sh
# Repeatable local timings on a synthetic vault, with no network or Git writes.
# Usage: sh tests/bench/context-performance.sh /absolute/new-or-empty-directory
# Optional: NOTES=100 REPS=3 KNOTLOG=/path/to/knotlog
# The checkpoint probe uses a deterministic, read-only Git command stub.
set -eu
umask 077
unset CDPATH
[ "$#" -eq 1 ] || { echo "usage: $0 /absolute/new-or-empty-directory" >&2; exit 2; }
case $1 in /*) ;; *) echo 'absolute work directory required' >&2; exit 2 ;; esac
for n in "${NOTES:-40}" "${REPS:-3}"; do
  case $n in ''|*[!0-9]*|0*) echo 'NOTES and REPS must be positive integers without leading zeros' >&2; exit 2 ;; esac
done
NOTES=${NOTES:-40} REPS=${REPS:-3}
mkdir -p "$1"
W=$(cd "$1" && pwd)
[ -z "$(ls -A "$W")" ] || { echo 'work directory must be empty' >&2; exit 2; }
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
KL=${KNOTLOG:-$ROOT/knotlog}
[ -f "$KL" ] || { echo "missing $KL" >&2; exit 2; }
V=$W/vault
mkdir -p "$V/.knotlog" "$V/notes" "$W/home" "$W/tmp" "$W/xdg" "$W/bin" "$W/out"
HOME=$W/home TMPDIR=$W/tmp XDG_CONFIG_HOME=$W/xdg/config XDG_DATA_HOME=$W/xdg/data XDG_CACHE_HOME=$W/xdg/cache XDG_RUNTIME_DIR=$W/xdg/run
KNOTLOG_VAULT=$V QUIPU_VAULT=$V GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export HOME TMPDIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_RUNTIME_DIR KNOTLOG_VAULT QUIPU_VAULT GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
unset KNOTLOG_HOME QUIPU_HOME KNOTLOG_HOOK QUIPU_HOOK KNOTLOG_CTX_MAX QUIPU_CTX_MAX KNOTLOG_LANG QUIPU_LANG
printf 'lang=en\nlayout=plain\n' > "$V/.knotlog/config"
i=1
while [ "$i" -le "$NOTES" ]; do
  printf -- '---\ntitle: Synthetic note %s\n---\n# Synthetic note %s\n\nbenchmarkquasar sample %s\n' "$i" "$i" "$i" > "$V/notes/n$i.md"
  i=$((i+1))
done
sh "$KL" index >"$W/out/index" 2>&1 || { echo "index failed: $W/out/index" >&2; exit 1; }
# GNU date provides nanoseconds; fall back to whole seconds on other systems.
stamp=$(date +%s%N)
case $stamp in
  *[!0-9]*) clock_kind=seconds ;;
  *) clock_kind=nanos ;;
esac
stamp_now() {
  if [ "$clock_kind" = nanos ]; then date +%s%N; else date +%s; fi
}
measure() {
  label=$1; shift
  start=$(stamp_now)
  i=0
  while [ "$i" -lt "$REPS" ]; do
    sh "$KL" "$@" </dev/null >/dev/null 2>"$W/out/$label.err" || {
      echo "$label failed; see $W/out/$label.err" >&2; return 1;
    }
    i=$((i+1))
  done
  end=$(stamp_now)
  awk -v a="$start" -v b="$end" -v kind="$clock_kind" -v label="$label" -v reps="$REPS" '
    BEGIN {
      scale = kind == "nanos" ? 1000000000 : 1
      elapsed = (b - a) / scale
      printf "%s reps=%s total=%.3fs mean=%.3fs\n", label, reps, elapsed, elapsed / reps
    }'
}
printf 'Synthetic vault: notes=%s, repetitions=%s\n' "$NOTES" "$REPS"
measure context context
measure query context --query benchmarkquasar
# doctor reads and validates configuration, including other environment checks.
measure doctor-config doctor
# Exercise the checkpoint path without initializing or committing a repository.
cat > "$W/bin/git" <<'SHIM'
#!/bin/sh
case "$*" in
  'rev-parse --git-dir') echo .git ;;
  *'log -1 --format=%ct') echo 1000000000 ;;
  *'rev-parse --verify --quiet HEAD') exit 0 ;;
  *'diff --relative --name-only HEAD') echo notes/n1.md ;;
  *) exit 1 ;;
esac
SHIM
chmod +x "$W/bin/git"
PATH="$W/bin:$PATH" QUIPU_CHECKPOINT_AFTER=0
export PATH QUIPU_CHECKPOINT_AFTER
sh "$KL" context --json Stop </dev/null >"$W/out/checkpoint-check" 2>&1
grep -q 'Checkpoint:' "$W/out/checkpoint-check" || { echo "checkpoint not reached: $W/out/checkpoint-check" >&2; exit 1; }
measure checkpoint context --json Stop
printf 'Timing files: %s/out\n' "$W"
