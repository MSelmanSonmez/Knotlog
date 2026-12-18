# knotlog suggest helper. No literal backslash (PLAN 4.11): TAB and CR come
# from code points. Values arrive through ENVIRON, never awk -v (escapes).
#   mode=lines     SG_LIST names a file of vault-relative session note paths;
#                  every list line of each becomes path TAB line TAB text
#   mode=mistake   rows path TAB line TAB text TAB folded -> mistakes that
#                  recur in SG_MIN or more distinct sessions
#   mode=relation  file 1 = session note paths, file 2 = links.tsv -> pairs of
#                  notes linked together in SG_MIN or more distinct sessions
#                  that do not link to each other
# Output rows: kind TAB sessions TAB path[:line];path[:line]... TAB text
# A session is one note file. Evidence inside one session counts once.
BEGIN {
  TAB = sprintf("%c", 9); CR = sprintf("%c", 13)
  BUL = "^[ " TAB "]*[-*+] "
  for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i
  MIN = ENVIRON["SG_MIN"] + 0
  if (MIN < 2) MIN = 2
  STEM = 5
  if (mode == "mistake") nw = split(ENVIRON["SG_WORDS"], wd, "|")
  if (mode == "mistake" || mode == "relation") FS = TAB
  if (mode == "lines") lines_()
}
function clean(s) {
  gsub(TAB, " ", s); gsub(CR, " ", s); gsub(/[[:cntrl:]]/, " ", s)
  gsub(/  +/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s)
  return s
}
# At most m bytes, never ending inside a UTF-8 sequence.
function cut(s, m,   r) {
  if (length(s) <= m) return s
  r = substr(s, 1, m)
  if (ord[substr(s, m + 1, 1)] >= 128 && ord[substr(s, m + 1, 1)] < 192) {
    while (length(r) > 0 && ord[substr(r, length(r), 1)] < 192) r = substr(r, 1, length(r) - 1)
    r = substr(r, 1, length(r) - 1)
  }
  return r
}
function lines_(   list, p, n, t) {
  list = ENVIRON["SG_LIST"]
  while ((getline p < list) > 0) {
    if (p == "") continue
    n = 0
    while ((getline t < p) > 0) {
      n++
      sub(CR "$", "", t)
      if (t !~ BUL) continue
      sub(BUL, "", t)
      sub(/^[0-9][0-9]:[0-9][0-9] +/, "", t)
      t = cut(clean(t), 160)
      if (t != "") print p TAB n TAB t
    }
    close(p)
  }
  close(list)
}
function stem(w,   i, k, o, c) {
  k = 0; o = ""
  for (i = 1; i <= length(w); i++) {
    c = substr(w, i, 1)
    if (ord[c] < 128 || ord[c] >= 192) { if (++k > STEM) break }
    o = o c
  }
  return o
}
# Folded text -> the set of word stems in out[1..n]; returns n. Words under 3
# bytes and numbers are dropped.
function tokenize(s, out,   i, c, w, u, n, seen) {
  delete out
  s = s " "
  w = ""; n = 0
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1)
    if ((c >= "a" && c <= "z") || (c >= "0" && c <= "9") || ord[c] >= 128) { w = w c; continue }
    if (length(w) >= 3 && w !~ /^[0-9]+$/) {
      u = stem(w)
      if (!(u in seen)) { seen[u] = 1; out[++n] = u }
    }
    w = ""
  }
  return n
}
# Link target as a bare lowercase note name: no alias, anchor, folder or .md.
function norm(t,   p) {
  p = index(t, "|"); if (p > 0) t = substr(t, 1, p - 1)
  p = index(t, "#"); if (p > 0) t = substr(t, 1, p - 1)
  gsub(CR, "", t)
  while ((p = index(t, "/")) > 0) t = substr(t, p + 1)
  sub(/[.][mM][dD]$/, "", t)
  sub(/^ +/, "", t); sub(/ +$/, "", t)
  return tolower(t)
}
mode == "mistake" {
  if (NF < 4) next
  hit = 0
  for (i = 1; i <= nw; i++) if (wd[i] != "" && index($4, wd[i])) { hit = 1; break }
  if (!hit) next
  n = tokenize($4, tk)
  if (n < 2) next
  best = 0; bsc = 0
  for (c = 1; c <= nc; c++) {
    x = 0
    for (k = 1; k <= n; k++) if ((c, tk[k]) in ct) x++
    sc = x / (n + cn[c] - x)
    if (sc > bsc) { bsc = sc; best = c }
  }
  if (bsc < 0.5) {
    best = ++nc
    cn[best] = n
    ctext[best] = $3
    for (k = 1; k <= n; k++) ct[best, tk[k]] = 1
  }
  # One entry per session: the first line of it that joins this cluster.
  if (!((best, $1) in cs)) { cs[best, $1] = 1; csn[best]++; cpath[best, csn[best]] = $1 ":" $2 }
}
mode == "relation" && FILENAME == ARGV[1] { if ($0 != "") { sess[$0] = 1; sorder[++ns] = $0 }; next }
mode == "relation" {
  src = $1; tgt = norm($2)
  if (src == "" || tgt == "") next
  nm = src
  while ((p = index(nm, "/")) > 0) nm = substr(nm, p + 1)
  sub(/[.][mM][dD]$/, "", nm)
  linked[tolower(nm), tgt] = 1
  if ((src in sess) && tgt !~ /^[0-9][0-9._-]*$/ && !((src, tgt) in tset)) {
    tset[src, tgt] = 1
    if (tn[src] < 40) { tn[src]++; tl[src, tn[src]] = tgt }
  }
}
END {
  if (mode == "mistake") {
    for (c = 1; c <= nc; c++) {
      if (csn[c] < MIN) continue
      lst = cpath[c, 1]
      for (k = 2; k <= csn[c]; k++) lst = lst ";" cpath[c, k]
      print "mistake" TAB csn[c] TAB lst TAB ctext[c]
    }
  }
  if (mode == "relation") {
    for (s = 1; s <= ns; s++) {
      p = sorder[s]
      for (i = 1; i <= tn[p]; i++) for (j = i + 1; j <= tn[p]; j++) {
        a = tl[p, i]; b = tl[p, j]
        if (a == b) continue
        if (a > b) { z = a; a = b; b = z }
        k = a SUBSEP b
        if (!(k in pk)) { pk[k] = 1; pord[++np] = k }
        if (!((k, p) in ps)) { ps[k, p] = 1; pc[k]++; pp[k, pc[k]] = p }
      }
    }
    for (x = 1; x <= np; x++) {
      k = pord[x]
      if (pc[k] < MIN) continue
      split(k, ab, SUBSEP)
      if (((ab[1], ab[2]) in linked) || ((ab[2], ab[1]) in linked)) continue
      lst = pp[k, 1]
      for (i = 2; i <= pc[k]; i++) lst = lst ";" pp[k, i]
      print "relation" TAB pc[k] TAB lst TAB ab[1] " <-> " ab[2]
    }
  }
}
