# knotlog pending helpers: rejection history and wording similarity. Read only.
# -v mode=rejected  file: .knotlog/pending; env PS_PROJECT. Prints id<TAB>text
#                   of the proposals rejected in exactly that project ("" is
#                   the project-less bucket). Another project never matches.
# -v mode=history   file: .knotlog/pending; env PS_FILTER=1 keeps only
#                   PS_PROJECT. Prints id, rejected-at, project, kind, text.
# -v mode=score     stdin: id<TAB>folded text rows; env PS_TEXT (folded). Prints
#                   the ids whose word sets overlap PS_TEXT's by at least
#                   PS_MINPCT percent of their union (default 60).
# The pending file is append-only: P lines (fields 1-6 are the original
# format, 7 project, 8 source path, 9 source SHA-256 are optional), then A / R
# lines that close an id. Unknown or missing trailing fields are ignored.
# No literal backslash in this file: control characters come from sprintf.

BEGIN {
  TAB = sprintf("%c", 9)
  FS = TAB
  OFS = TAB
  HI = sprintf("%c", 128)
  ALNUM = "abcdefghijklmnopqrstuvwxyz0123456789"
  proj = ENVIRON["PS_PROJECT"]
  filt = ENVIRON["PS_FILTER"] == "1"
  minpct = ENVIRON["PS_MINPCT"] + 0
  if (minpct <= 0 || minpct > 100) minpct = 60
  if (mode == "score") nbase = words(ENVIRON["PS_TEXT"], base)
}

# The set of words of s, in set; returns how many. A word is a run of ASCII
# letters and digits or of bytes above 127 (so UTF-8 letters stay whole).
function words(s, set,   i, n, c, w, cnt) {
  split("", set)
  cnt = 0; w = ""
  s = tolower(s)
  n = length(s)
  for (i = 1; i <= n + 1; i++) {
    c = (i <= n) ? substr(s, i, 1) : " "
    if (index(ALNUM, c) > 0 || c >= HI) w = w c
    else {
      if (w != "" && !(w in set)) { set[w] = 1; cnt++ }
      w = ""
    }
  }
  return cnt
}

mode == "rejected" || mode == "history" {
  if ($1 == "P") {
    np++
    pid[np] = $2; pkind[np] = $4; ptext[np] = $6; pproj[np] = $7
  } else if ($1 == "R" && !($2 in rej)) rej[$2] = $3
}

mode == "score" && NF >= 2 {
  nw = words($2, cur)
  if (nbase == 0 || nw == 0) next
  inter = 0
  for (w in cur) if (w in base) inter++
  union = nbase + nw - inter
  if (inter * 100 >= minpct * union) print $1
}

END {
  if (mode != "rejected" && mode != "history") exit 0
  for (i = 1; i <= np; i++) {
    if (!(pid[i] in rej)) continue
    if (mode == "rejected" && pproj[i] != proj) continue
    if (mode == "history" && filt && pproj[i] != proj) continue
    if (mode == "rejected") print pid[i], ptext[i]
    else print pid[i], rej[pid[i]], (pproj[i] == "" ? "-" : pproj[i]), pkind[i], ptext[i]
  }
}
