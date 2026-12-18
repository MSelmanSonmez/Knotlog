# knotlog - session id from one hook payload (stdin).
# Loaded alongside jsonfield.awk, like prompt.awk. Prints the "session_id" field
# (Claude Code and Codex name it so), or nothing when the payload has none or
# is not JSON. The caller keeps a checksum of it, never the id itself.
# No regex, no literal backslash.
{ s = s $0 }
# -v fld=NAME reads another top-level field (SessionStart's "source"); default session_id.
END { printf "%s", jsonfield(s, (fld == "" ? "session_id" : fld)) }
