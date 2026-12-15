# quipu - idempotent marker-block injector (AGENTS.md bridge, PLAN Dilim 4).
# Reads the replacement body from stdin, one line per record, and joins the
# lines with sprintf("%c",10) so this file contains no literal backslash
# (PLAN 4.11, test 29).
#
# For every file argument:
#   * the span from "<!-- knotlog:start -->" through "<!-- knotlog:end -->"
#     inclusive is replaced by the marker pair with the new body between them;
#   * the legacy "quipu:" spelling of the same pair is recognized too: the
#     family found first in a file is the one rewritten (its markers are kept
#     as they were, no second block is added); a block of the other family in
#     the same file passes through untouched;
#   * when no marker is present, the block is appended at end of file with
#     the "knotlog:" markers;
#   * every other line passes through verbatim (user content is preserved).

BEGIN {
  if (start == "") start = "<!-- knotlog:start -->"
  if (end   == "") end   = "<!-- knotlog:end -->"
  # legacy spelling of the same markers (only the "knotlog:" prefix differs)
  lstart = start; sub(/knotlog:/, "quipu:", lstart)
  lend   = end;   sub(/knotlog:/, "quipu:", lend)
  body  = ""
  while ((getline line < "-") > 0) {
    if (body == "") body = line
    else body = body sprintf("%c", 10) line
  }
  close("-")
}

function fence_skip(s,    i,c,n,j,t) {
  i=1; while (i<=4 && substr(s,i,1)==" ") i++
  c=substr(s,i,1); n=0
  if (i<=4 && (c==sprintf("%c",96) || c=="~")) { while (substr(s,i+n,1)==c) n++ }
  if (FENCE_LEN) {
    if (c==FENCE_CHAR && n>=FENCE_LEN) {
      t=substr(s,i+n); gsub("[ " sprintf("%c",9) sprintf("%c",13) "]", "", t)
      if (t=="") { FENCE_CHAR=""; FENCE_LEN=0 }
    }
    return 1
  }
  if (n>=3) { FENCE_CHAR=c; FENCE_LEN=n; return 1 }
  return 0
}

FNR == 1 {
  if (NR > 1 && (inblk || (FENCE_LEN && !seen))) { bad = 1; exit 1 }
  if (NR > 1 && !seen) {
    print start
    if (body != "") print body
    print end
  }
  inblk = 0
  seen  = 0
  cs = ""
  ce = ""
  FENCE_CHAR = ""; FENCE_LEN = 0
}

# Fence contents are examples, including any marker lines they contain.
fence_skip($0) {
  if (!inblk) print
  next
}

inblk {
  if ($0 == ce) {
    print cs
    if (body != "") print body
    print ce
    seen = 1
    inblk = 0
  } else if ($0 == cs || $0 == start || $0 == lstart) {
    bad = 1
    exit 1
  }
  next
}

# the first marker pair found fixes the family for this file
cs == "" && ($0 == start || $0 == lstart) {
  cs = $0
  ce = ($0 == start) ? end : lend
}

cs != "" && $0 == cs {
  inblk = 1
  next
}

{
  print
}

END {
  # Never append or report success for an incomplete block. Callers only
  # replace the destination after a successful exit.
  if (bad || inblk || (FENCE_LEN && !seen)) {
    print "Knotlog: incomplete marker block; update refused" > "/dev/stderr"
    exit 1
  }
  if (!seen) {
    print start
    if (body != "") print body
    print end
  }
}
