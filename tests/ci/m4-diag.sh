#!/bin/sh
# Diagnostic only: reproduce the M4 context probe and print what the selector sees.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
KL=$ROOT/knotlog
W=$(cd "$RUNNER_TEMP" && pwd -P)/m4diag-$$
mkdir -p "$W/home" "$W/tmp" "$W/xdg" "$W/out" "$W/v/.knotlog" "$W/v/notes" "$W/v/Kişisel İşler"
HOME=$W/home TMPDIR=$W/tmp XDG_CONFIG_HOME=$W/xdg/config XDG_DATA_HOME=$W/xdg/data XDG_CACHE_HOME=$W/xdg/cache XDG_RUNTIME_DIR=$W/xdg/run
GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export HOME TMPDIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_RUNTIME_DIR GIT_CONFIG_NOSYSTEM GIT_CONFIG_GLOBAL
unset KNOTLOG_HOME QUIPU_HOME KNOTLOG_HOOK QUIPU_HOOK KNOTLOG_CTX_MAX QUIPU_CTX_MAX KNOTLOG_LANG QUIPU_LANG
V=$W/v
printf 'lang=en\nlayout=plain\n' > "$V/.knotlog/config"
printf 'zirconiumpublic sharedquasar\n' > "$V/notes/public.md"
printf 'zirconiumprivate sharedquasar\n' > "$V/Kişisel İşler/private.md"
KNOTLOG_VAULT=$V QUIPU_VAULT=$V
export KNOTLOG_VAULT QUIPU_VAULT
echo "== env"; uname -a; command -v sh awk mktemp kill; awk --version 2>&1 | head -1; echo "V=$V"
echo "== index"; sh "$KL" index </dev/null 2>&1 | tail -5; echo "rc=$?"
echo "== search"; sh "$KL" search --brief sharedquasar </dev/null 2>&1 | head; 
for t in 2 30; do
  echo "== context timeout=$t"
  KNOTLOG_CTX_QUERY_TIMEOUT=$t sh "$KL" context --query sharedquasar </dev/null >"$W/out/c$t.out" 2>"$W/out/c$t.err"; echo "rc=$?"
  echo "-- out"; cat "$W/out/c$t.out"; echo "-- err"; cat "$W/out/c$t.err"
done
echo "== xtrace (selection lines)"
sh -x "$KL" context --query sharedquasar </dev/null >"$W/out/x.out" 2>"$W/out/x.err"; echo "rc=$?"
wc -l "$W/out/x.err"
grep -nE "_q_ctx_query_find|_q_qy_cand|query\.awk|search\.awk|_q_a7|mktemp|kill|wait " "$W/out/x.err" | head -80
echo "== xtrace tail"; tail -40 "$W/out/x.err"
exit 0
