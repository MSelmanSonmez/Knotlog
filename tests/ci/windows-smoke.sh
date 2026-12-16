#!/bin/sh
# Fast checks for Windows executable lookup and the T-377 wget fallback.
set -eu

case $(uname -s) in
  MINGW*|MSYS*|CYGWIN*) ;;
  *) printf '%s\n' 'windows-smoke.sh must run under Git Bash on Windows' >&2; exit 2 ;;
esac

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
mkdir -p "$TMP/bin"

cat > "$TMP/wget-shim.cs" <<'EOF'
using System;
using System.IO;
class WgetShim {
  static int Main(string[] args) {
    try {
      if (args.Length != 4 || args[0] != "-qO" || args[2] != "--") return 2;
      File.Copy(new Uri(args[3]).LocalPath, args[1], true);
      return 0;
    } catch (Exception ex) {
      Console.Error.WriteLine(ex);
      return 1;
    }
  }
}
EOF
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass \
  -File tests/ci/compile-wget-shim.ps1 \
  "$(cygpath -w "$TMP/wget-shim.cs")" "$(cygpath -w "$TMP/bin/wget.exe")"

printf '%s\n' 'windows wget smoke payload' > "$TMP/source file.txt"
WIN_TMP=$(cygpath -m "$TMP")
URL="file:///$WIN_TMP/source file.txt"
PATH="$TMP/bin:$PATH"
export PATH
command -v wget >/dev/null || { printf '%s\n' 'wget.exe was not found as wget' >&2; exit 1; }
wget -qO "$(cygpath -w "$TMP/copied file.txt")" -- "$URL"
cmp -s "$TMP/source file.txt" "$TMP/copied file.txt" || {
  printf '%s\n' 'wget shim did not copy the requested file' >&2
  exit 1
}

# Verify Git Bash resolves actual PE files with their .exe suffixes.
for client in opencode windsurf; do
  cp "$(command -v cmd.exe)" "$TMP/bin/$client.exe"
  PATH="$TMP/bin:$PATH" command -v "$client.exe" >/dev/null || {
    printf 'Git Bash did not resolve %s.exe\n' "$client" >&2
    exit 1
  }
done

printf '%s\n' 'Windows command lookup and wget fallback passed.'
