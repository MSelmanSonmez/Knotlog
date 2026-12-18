# quipu — activity digest: per-path counts and last TOOL (default, mode unset),
# or fact lines RANGE/TOOL/FILE for the session digest writer (mode=digest).
# Reads TS | EVENT | TOOL | PATH log lines from a file argument or stdin.
# Parses only the first three " | " separators; PATH is everything after the
# third and may itself contain " | ". Lines with fewer than three separators,
# or an empty PATH, are skipped.
# No literal backslash anywhere in this file (PLAN 4.11): the output field
# separator is the TAB control byte, produced from code point 9.
#
# Opt-in extras (nothing changes while they are unset):
#   -v ctx=1 [-v maxrows=N]  the context activity table: Read events and paths
#       outside the vault (absolute Linux or Windows) are left out, only the
#       newest N (default 15) paths are printed, newest first.
#       Paths under Q_DG_PRIV are left out too.
#   mode=keep: copy the log lines, dropping outside-vault and private paths.
#   mode=digest with Q_DG_MASK set: a path outside the vault, or under the
#       private folder Q_DG_PRIV, is printed as the mask text instead.
# Strings travel through the environment (Q_DG_VAULT, Q_DG_MASK, Q_DG_PRIV),
# never -v, so nothing in them is read as an escape.
BEGIN {
  OFS = sprintf("%c", 9); n = 0; ntool = 0; npath = 0; nrow = 0
  vault = ENVIRON["Q_DG_VAULT"]; mask = ENVIRON["Q_DG_MASK"]; priv = ENVIRON["Q_DG_PRIV"]
  vault = canon(vault)
  while (length(vault) > 1 && substr(vault, length(vault)) == "/") vault = substr(vault, 1, length(vault) - 1)
  vpre = (vault == "") ? "" : (vault == "/") ? "/" : vault "/"
  pname = priv
  while (substr(pname, length(pname)) == "/") pname = substr(pname, 1, length(pname) - 1)
  pname = private_fold(pname)
  if (maxrows == "") maxrows = 15
  maxrows += 0
}
# Absolute path that is not inside the vault: /linux/path, C:/dir, C:<bs>dir,
# or a UNC path. The vault's own absolute spelling counts as inside.
function outside(p,   bs, c, q) {
  bs = sprintf("%c", 92)
  c = substr(p, 3, 1)
  if (substr(p, 2, 1) == ":" && (c == "/" || c == bs) && toupper(substr(p, 1, 1)) != tolower(substr(p, 1, 1))) return 1
  if (substr(p, 1, 2) == bs bs) return 1
  q = canon(p)
  if (escaped) return 1
  if (substr(q, 1, 1) == "/") return (vpre == "" || index(q, vpre) != 1)
  return 0
}
# Lexical normal form of a path: both separators count, "." and empty parts
# vanish, ".." pops one part. Sets escaped=1 when a relative path climbs above
# its start (it leaves the vault); an absolute path keeps its leading "/" and
# a trailing separator stays as a trailing "/". Nothing touches the disk.
function canon(p,   bs, a, t, parts, np, i, out, sp, stack) {
  bs = sprintf("%c", 92)
  escaped = 0
  while ((i = index(p, bs)) > 0) p = substr(p, 1, i - 1) "/" substr(p, i + 1)
  a = (substr(p, 1, 1) == "/")
  t = (substr(p, length(p)) == "/")
  np = split(p, parts, "/"); sp = 0
  for (i = 1; i <= np; i++) {
    if (parts[i] == "" || parts[i] == ".") continue
    if (parts[i] == "..") { if (sp > 0) sp--; else if (!a) escaped = 1; continue }
    stack[++sp] = parts[i]
  }
  out = ""
  for (i = 1; i <= sp; i++) out = out (i > 1 ? "/" : "") stack[i]
  if (a) out = "/" out
  if (t && sp > 0) out = out "/"
  return out
}
# Compare the Turkish letters in either NFC or NFD. Use literal UTF-8
# sequences so this works in both byte-oriented and multibyte awk locales.
# This is deliberately limited to the decompositions used in Turkish names.
function private_fold(s) {
  gsub("K", "K", s)
  gsub("Ç", "Ç", s)
  gsub("ç", "ç", s)
  gsub("Ğ", "Ğ", s)
  gsub("ğ", "ğ", s)
  gsub("İ", "İ", s)
  gsub("Ö", "Ö", s)
  gsub("ö", "ö", s)
  gsub("Ş", "Ş", s)
  gsub("ş", "ş", s)
  gsub("Ü", "Ü", s)
  gsub("ü", "ü", s)
  gsub("Â", "Â", s)
  gsub("â", "â", s)
  gsub("Î", "Î", s)
  gsub("î", "î", s)
  gsub("Û", "Û", s)
  gsub("û", "û", s)
  return s
}

# Is the directory component c the private folder? Whole component only:
# the bare name, or the name behind an emoji-style prefix ("<symbols> name",
# the prefix holding no ASCII at all). "Eski Kişisel İşler", "Kişisel İşlerim"
# and a FILE called "Kişisel İşler" are not it.
function private_comp(c,   k, pre) {
  c = private_fold(c)
  if (c == pname) return 1
  k = length(c) - length(pname)
  if (k < 2 || substr(c, k + 1) != pname || substr(c, k, 1) != " ") return 0
  pre = substr(c, 1, k - 1)
  return (pre != "" && pre !~ /[ -~]/)
}
# Path under the private folder (vault-relative, or below the vault's own
# prefix), at any depth. The last component is the file, never the folder.
function private_path(p,   q, n, parts, i) {
  if (pname == "") return 0
  q = canon(p)
  if (escaped) return 0
  if (vpre != "" && index(q, vpre) == 1) q = substr(q, length(vpre) + 1)
  n = split(q, parts, "/")
  for (i = 1; i < n; i++) if (private_comp(parts[i])) return 1
  return 0
}
# mode=keep: the log lines as they were, minus those naming a path outside the
# vault or under the private folder. Lines with no path pass through.
mode == "keep" {
  s = $0; k = 0
  while (k < 3 && (p = index(s, " | ")) > 0) { s = substr(s, p + 3); k++ }
  if (k < 3 || s == "" || !(outside(s) || private_path(s))) print
  next
}
{
  s = $0
  p = index(s, " | ")
  if (p == 0) next
  ts = substr(s, 1, p - 1)
  s = substr(s, p + 3)
  p = index(s, " | ")
  if (p == 0) next
  s = substr(s, p + 3)
  p = index(s, " | ")
  if (p == 0) next
  tool = substr(s, 1, p - 1)
  path = substr(s, p + 3)
  if (path == "") next
  if (ctx && mode != "digest" && (tool == "Read" || outside(path) || private_path(path))) next
  if (mode == "digest" && mask != "" && (outside(path) || private_path(path))) path = mask
  n++
  if (n == 1) first = ts
  last = ts
  cnt[path]++
  lasttool[path] = tool
  toolcnt[tool]++
  if (!(tool in toolseen)) { toolseen[tool] = 1; toolord[ntool] = tool; ntool++ }
  if (!(path in pathseen)) { pathseen[path] = 1; pathord[npath] = path; npath++ }
  rowpath[++nrow] = path
  lastrow[path] = nrow
}
END {
  if (mode == "digest") {
    print "RANGE", first, last, n
    for (i = 0; i < ntool; i++) print "TOOL", toolord[i], toolcnt[toolord[i]]
    for (i = 0; i < npath; i++) print "FILE", pathord[i], cnt[pathord[i]]
  } else if (ctx) {
    shown = 0
    for (i = nrow; i >= 1 && shown < maxrows; i--) {
      path = rowpath[i]
      if (lastrow[path] != i) continue
      print path, cnt[path], lasttool[path]
      shown++
    }
  } else {
    for (path in cnt) print path, cnt[path], lasttool[path]
  }
}
