#!/bin/sh
# Fast Windows checks, run from the repository root before the full suite.
#
#   1. T-377 (wget fallback without curl) and T-1065 (client hints in the install
#      summary): the REAL fixture blocks are cut out of tests/run.sh by marker
#      lines (same technique as the mawk step in ci.yml) and run on their own,
#      each followed by a diagnostic block that prints synthetic fixture facts
#      only (never the environment). Both always run and both are reported, even
#      when the first one is red; the script fails if either is.
#   2. Strict fixture-identity assertions in each runner: fixture wget picked and
#      no curl (T-377; MZ header on Windows only), exit status 0 of the real
#      ih0/ih1 installs plus positive/negative client lookup (T-1065). The old
#      wide-PATH wget-shim / cmd.exe-copy checks were removed (duplicate cost).
#
# Linux short variant:  KNOTLOG_SMOKE_ALLOW_NON_WINDOWS=1 sh tests/ci/windows-smoke.sh
set -eu

case $(uname -s) in
  MINGW*|MSYS*|CYGWIN*) ;;
  *)
    [ "${KNOTLOG_SMOKE_ALLOW_NON_WINDOWS:-}" = 1 ] || {
      printf '%s\n' 'windows-smoke.sh must run under Git Bash on Windows (KNOTLOG_SMOKE_ALLOW_NON_WINDOWS=1 for the Linux short variant)' >&2
      exit 2
    } ;;
esac
[ -f tests/run.sh ] && [ -f tests/ci/compile-wget-shim.ps1 ] || {
  printf '%s\n' 'run windows-smoke.sh from the repository root' >&2
  exit 2
}

KNOTLOG_SMOKE_ROOT=$(pwd)
export KNOTLOG_SMOKE_ROOT
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
mkdir -p "$TMP/bin" "$TMP/gen"
SMOKE_FAIL=0

# ---- extraction from tests/run.sh (marker lines, not line numbers) ----
OUT=
part() { # name, first-line regex, line-after-the-range regex (that line is left out)
  if [ "$(grep -c -- "$2" tests/run.sh)" -ne 1 ] || ! grep -q -- "$3" tests/run.sh; then
    printf 'marker missing or not unique for %s: %s .. %s\n' "$1" "$2" "$3" >&2
    exit 1
  fi
  sed -n "/$2/,/$3/{/$3/!p;}" tests/run.sh > "$TMP/gen/part.$1"
  [ -s "$TMP/gen/part.$1" ] || { printf 'empty range: %s\n' "$1" >&2; exit 1; }
  cat "$TMP/gen/part.$1" >> "$OUT"
}

# Header (counters, ok/not_ok/t/assert_eq, grep wrapper, stdin closed), then the
# install-tool PATH builder the full suite uses for both tests.
build_common() { # output file
  OUT=$1
  sed -n '1,/^TAB=/p' tests/run.sh > "$OUT"
  grep -q '^TAB=' "$OUT" || { printf '%s\n' 'marker missing: TAB=' >&2; exit 1; }
  # The runner lives in a temp dir, so the header's own ROOT guess is wrong.
  cat >> "$OUT" <<'ROOTEOF'
ROOT=$KNOTLOG_SMOKE_ROOT
ROOTEOF
  part mkpath '^mk_install_tool_path() ' '^assert_install_rc() '
  grep '^INSTALL_TOOLS=' tests/run.sh >> "$OUT" || { printf '%s\n' 'marker missing: INSTALL_TOOLS=' >&2; exit 1; }
}

finish_runner() {
  cat >> "$OUT" <<'TAILEOF'
printf '# pass %d, fail %d, skip %d\n' "$PASS" "$FAIL" "$SKIP"
[ "$FAIL" -eq 0 ] || exit 1
TAILEOF
  sh -n "$OUT"
}

run_check() { # label, runner
  _rc=0
  printf '===== %s =====\n' "$1"
  sh "$2" > "$TMP/gen/$1.log" 2>&1 < /dev/null || _rc=$?
  cat "$TMP/gen/$1.log"
  printf 'SMOKE %s rc=%s (%s not-ok lines)\n' "$1" "$_rc" "$(grep -c '^not ok' "$TMP/gen/$1.log" || :)"
  [ "$_rc" -eq 0 ] || SMOKE_FAIL=1
}

# ---- T-377 runner: B7 fixture + the T-377 block, then diagnostics ----
build_common "$TMP/gen/T-377.sh"
part b7 '^INST=' '^# T-375: an archive'
part t377 '^# T-377: without curl' '^# T-378: the defaults'
cat >> "$OUT" <<'DIAG377EOF'
# ---- diagnostics: synthetic fixture facts only, no environment dump ----
dg() { printf 'DIAG377 %s\n' "$*"; }
dgsh() { PATH="$B7W" /bin/sh -c "$1" 2>&1 < /dev/null; }
dgfile() { if [ -s "$2" ]; then sed "s|^|DIAG377 $1: |" "$2" | head -n 120; else dg "$1: (empty)"; fi; }
# ---- strict fixture-identity assertions (count toward this runner's result) ----
_w=$(dgsh 'command -v wget')
case $_w in
  "$B7W/wget" | "$B7W/wget.exe") _wy=yes ;;
  *) _wy="no (got [$_w])" ;;
esac
t; assert_eq "T-377 fixture: the restricted PATH resolves wget to the fixture in B7W" 'yes' "$_wy"
t; assert_eq "T-377 fixture: no curl is reachable on the restricted PATH" 'yes' \
  "$(dgsh 'command -v curl > /dev/null 2>&1 && echo no || echo yes')"
t; assert_eq "T-377 fixture: the fixture wget is executable" 'yes' "$([ -x "$B7_WGET" ] && printf yes || printf no)"
case $(uname -s) in
  MINGW* | MSYS* | CYGWIN*)
    t; assert_eq "T-377 fixture: the fixture wget is a PE file (MZ)" 'MZ' "$(head -c 2 "$B7_WGET")" ;;
  *) : ;;
esac
dg "uname=$(uname -s) baseline-rc=$RC377 baseline-stderr-bytes=$(wc -c < "$B7/wget.err" | tr -d ' ')"
dgfile baseline-stderr "$B7/wget.err"
dg "baseline-calls=[$(cat "$B7/calls")] mock-ran=$([ -f "$B7/mock-ran" ] && printf yes || printf no) dest-knotlog-executable=$([ -x "$B7PARENT/wget-dest/knotlog" ] && printf yes || printf no)"
dg "paths posix-B7W=$B7W B7_WGET=$B7_WGET url=$B7URL"
if command -v cygpath > /dev/null 2>&1; then dg "paths windows-B7W=$(cygpath -w "$B7W")"; fi
dg "B7W entries: $(ls "$B7W" | tr '\n' ' ')"
dg "wget fixture: executable=$([ -x "$B7_WGET" ] && printf yes || printf no) bytes=$(wc -c < "$B7_WGET" | tr -d ' ') first-bytes=$(head -c 2 "$B7_WGET" | od -An -c | tr -s ' ')"
dg "restricted PATH wget=[$_w]"
dg "restricted PATH has no curl: $(dgsh 'command -v curl > /dev/null 2>&1 && echo NO-curl-was-found || echo yes')"
dg "restricted PATH lookup: $(dgsh 'for c in sh tar gzip grep sed rm mkdir chmod ls dirname cat mv env touch; do printf "%s=%s " "$c" "$(command -v "$c" 2>&1 || printf MISSING)"; done')"
dg "restricted PATH start-up rc: $(dgsh 'for c in sh tar gzip grep sed rm mkdir chmod ls dirname cat mv env touch; do "$c" --version > /dev/null 2>&1; printf "%s=%s " "$c" "$?"; done')"
PATH="$B7W" /bin/sh -c 'exit 7'; dg "sanity: /bin/sh under the restricted PATH returns rc=$? (7 expected)"
rm -f "$B7/probe.out"
dg "positive control, fixture wget directly: $(dgsh "wget -qO '$B7/probe.out' -- '$B7URL/good.tar.gz'; echo wget-rc=\$?") copied-identical=$(cmp -s "$B7/probe.out" "$B7/good.tar.gz" && printf yes || printf no)"
mkdir -p "$B7/diag-home"
: > "$B7/calls"; rm -f "$B7/mock-ran"
PATH="$B7W" HOME="$B7/diag-home" GITHUB_RELEASE_URL="$B7URL/good.tar.gz" \
  QUIPU_INSTALL_DIR="$B7PARENT/wget-diag" /bin/sh -x "$INST" --no-prompt --user Ada \
  > "$B7/diag.out" 2> "$B7/diag.err" < /dev/null
DRC=$?
dg "xtrace run rc=$DRC (arguments: --no-prompt --user Ada; target: wget-diag)"
dgfile xtrace-stdout "$B7/diag.out"
dgfile xtrace-stderr "$B7/diag.err"
dg "after xtrace run: calls=[$(cat "$B7/calls")] mock-ran=$([ -f "$B7/mock-ran" ] && printf yes || printf no) target-knotlog-executable=$([ -x "$B7PARENT/wget-diag/knotlog" ] && printf yes || printf no) staging-left=[$(ls -A "$B7PARENT" | tr '\n' ' ')]"
# Probe the restricted-PATH shell wrapper (it execs the original sh from its installed location).
_csh="$B7W/sh"
dg "wrapper shell root probe: $(PATH="$B7W" "$_csh" -c 'cd / && pwd -W; [ -x /bin/sh ] && printf " bin-sh=ok" || printf " bin-sh=MISSING"; [ -d /tmp ] && printf " tmp=ok" || printf " tmp=MISSING"' 2>&1 < /dev/null)"
for _who in "/bin/sh" "$_csh"; do
  : > "$B7/calls"
  PATH="$B7W" "$_who" -c "\"$B7/pkg/Knotlog-1.0.0/knotlog\" probe" > "$B7/diag2.out" 2>&1 < /dev/null
  dg "run the mock knotlog (shebang) from [${_who##*/}]: rc=$? calls=[$(cat "$B7/calls")] output=[$(head -c 200 "$B7/diag2.out")]"
done
DIAG377EOF
finish_runner

# ---- T-1065 runner: sm_inst + the client-on-PATH fixture, then diagnostics ----
build_common "$TMP/gen/T-1065.sh"
# Wrap sm_inst so the exit status of the real ih0/ih1 installs is recorded
# (the full-suite block drops it). The block itself stays untouched.
_save_out=$OUT
OUT="$TMP/gen/sminst.raw"; : > "$OUT"
part sminst '^sm_inst() {' '^sm_pty() '
OUT=$_save_out
sed 's/^sm_inst() {/sm_inst_real() {/' "$TMP/gen/sminst.raw" >> "$OUT"
grep -q '^sm_inst_real() {' "$OUT" || { printf '%s\n' 'sm_inst rename failed' >&2; exit 1; }
cat >> "$OUT" <<'WRAPEOF'
sm_inst() {
  sm_inst_real "$@"
  _wr=$?
  case $1 in
    ih0) RCI_ih0=$_wr ;;
    ih1) RCI_ih1=$_wr ;;
    *) : ;;
  esac
  return "$_wr"
}
WRAPEOF
part ih '^# A PATH with every host tool' '^# ---- install scenarios from the 1.2.0 audit'
cat >> "$OUT" <<'DIAG1065EOF'
# ---- diagnostics: synthetic fixture facts only, no environment dump ----
dg() { printf 'DIAG1065 %s\n' "$*"; }
dgfile() { if [ -s "$2" ]; then sed "s|^|DIAG1065 $1: |" "$2" | head -n "${3:-60}"; else dg "$1: (empty)"; fi; }
dg "uname=$(uname -s) INSTALL_TOOLS=[$INSTALL_TOOLS]"
dg "fixture: ih-clean entries=$(ls "$TMP/ih-clean" | wc -l | tr -d ' ') msys-dlls=$(ls "$TMP/ih-clean" | grep -c '^msys-.*\.dll$') ih-bin=[$(ls "$TMP/ih-bin" | tr '\n' ' ')]"
for _n in ih0 ih1; do
  dg "baseline $_n: out-lines=$(wc -l < "$TMP/$_n.out" | tr -d ' ') err-lines=$(wc -l < "$TMP/$_n.err" | tr -d ' ') OpenCode-found=$(grep -c 'OpenCode found' "$TMP/$_n.out") setup-opencode=$(grep -c 'setup opencode' "$TMP/$_n.out") setup-windsurf=$(grep -c 'setup windsurf' "$TMP/$_n.out")"
done
dgfile baseline-ih1-stderr "$TMP/ih1.err" 40
dgfile baseline-ih1-stdout "$TMP/ih1.out" 60
# Same PATH strings the real block passes to sm_inst.
IH1P="$TMP/ih-bin:$TMP/ih1-bin:$TMP/ih-clean"
IH0P="$TMP/ih0-bin:$TMP/ih-clean"
# ---- strict assertions: the installs themselves must succeed, and the lookups must hold ----
t; assert_eq "T-1065 fixture: sm_inst ih0 (no clients) exits 0" '0' "${RCI_ih0:-not-run}"
t; assert_eq "T-1065 fixture: sm_inst ih1 (clients on PATH) exits 0" '0' "${RCI_ih1:-not-run}"
_cl='command -v opencode > /dev/null 2>&1 || command -v opencode.exe > /dev/null 2>&1'
_cw='command -v windsurf > /dev/null 2>&1 || command -v windsurf.exe > /dev/null 2>&1'
t; assert_eq "T-1065 fixture: positive lookup, opencode and windsurf are found on the ih1 PATH" 'yes yes' \
  "$(PATH="$IH1P" /bin/sh -c "$_cl" < /dev/null && printf yes || printf no) $(PATH="$IH1P" /bin/sh -c "$_cw" < /dev/null && printf yes || printf no)"
t; assert_eq "T-1065 fixture: negative lookup, neither client is found on the ih0 PATH" 'no no' \
  "$(PATH="$IH0P" /bin/sh -c "$_cl" < /dev/null && printf yes || printf no) $(PATH="$IH0P" /bin/sh -c "$_cw" < /dev/null && printf yes || printf no)"
dg "client lookup, with clients (positive): $(PATH="$IH1P" /bin/sh -c 'for c in opencode opencode.exe windsurf windsurf.exe devin-desktop devin-desktop.exe; do printf "%s=%s " "$c" "$(command -v "$c" || printf none)"; done' 2>&1 < /dev/null)"
dg "client lookup, without clients (negative): $(PATH="$IH0P" /bin/sh -c 'for c in opencode opencode.exe windsurf windsurf.exe devin-desktop devin-desktop.exe; do printf "%s=%s " "$c" "$(command -v "$c" || printf none)"; done' 2>&1 < /dev/null)"
dg "tool lookup in the product PATH: $(PATH="$IH1P" /bin/sh -c 'for c in sh awk sed grep cat git; do printf "%s=%s " "$c" "$(command -v "$c" || printf none)"; done' 2>&1 < /dev/null)"
for _c in opencode windsurf; do
  if [ -e "$TMP/ih-bin/$_c.exe" ]; then
    dg "placeholder client $_c.exe: real PE first-bytes=$(head -c 2 "$TMP/ih-bin/$_c.exe" | od -An -c | tr -s ' ')"
  fi
done
if [ -e "$TMP/ih-bin/opencode.exe" ]; then
  "$TMP/ih-bin/opencode.exe" < /dev/null > /dev/null 2>&1; dg "placeholder client opencode.exe runs: rc=$? (0 expected)"
fi
dg "ih-clean has no repo-root wrappers: $([ -e "$TMP/ih-clean/knotlog" ] && printf 'NO (knotlog wrapped)' || printf yes)"
if [ -e "$TMP/ih-clean/sh" ]; then
  dg "wrapper shell probe: $(PATH="$IH1P" "$TMP/ih-clean/sh" -c 'printf "wrapper-sh-ok"' 2>&1 < /dev/null)"
fi
dg "real install rc: ih0=${RCI_ih0:-not-run} ih1=${RCI_ih1:-not-run}"
dg "summary checks, ih1 (yes yes yes expected): $(grep -qF '  ! OpenCode found' "$TMP/ih1.out" && printf yes || printf no) $(grep -qF 'fix: knotlog setup opencode' "$TMP/ih1.out" && printf yes || printf no) $(grep -qF 'fix: knotlog setup windsurf' "$TMP/ih1.out" && printf yes || printf no)"
dg "summary checks, ih0 (no no expected): $(grep -qF 'setup opencode' "$TMP/ih0.out" && printf yes || printf no) $(grep -qF 'setup windsurf' "$TMP/ih0.out" && printf yes || printf no)"
dgfile baseline-ih0-stderr "$TMP/ih0.err" 40
DIAG1065EOF
finish_runner

# Both short checks always run; a red first one must not hide the second.
run_check T-377 "$TMP/gen/T-377.sh"
run_check T-1065 "$TMP/gen/T-1065.sh"
printf 'SMOKE short tests: %s\n' "$([ "$SMOKE_FAIL" -eq 0 ] && printf green || printf RED)"

[ "$SMOKE_FAIL" -eq 0 ] || { printf '%s\n' 'windows-smoke: T-377 and/or T-1065 short test is red; the full suite must not start' >&2; exit 1; }
