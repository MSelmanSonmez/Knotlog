# knotlog context --query: the awk side. Read only: no file is ever written.
# One file, one -v mode per step; the caller (_q_ctx_query_find and
# _q_ctx_query_apply in knotlog) chains them without temporary files.
#
#   mode=squeeze  stdin: the typed query. stdout: one line, valid UTF-8,
#                 control bytes turned into spaces, at most 512 bytes. Empty
#                 output means an empty query.
#   mode=scan     stdin: live vault-relative .md paths (_q_mdlist, already
#                 minus every excluded folder and prefix). env: KL_Q_ASOF,
#                 KL_Q_PROJECT, KL_Q_MACHINE, KL_Q_ROOT (empty: the working
#                 directory). Reads only the front matter of each listed file.
#                 stdout: "O TAB path" for an ordinary note that is live (not
#                 validity: rejected, expires_at a real date after the as-of
#                 date, no front matter left open, project and machine keys
#                 matching the scope), "E TAB path" for every decision event
#                 file. Exit 3, 4, 5: as-of date, project, machine invalid.
#   mode=elig     stdin: the scan rows plus "S TAB row" (decisions rows) and
#                 "R TAB row" (review rows) for the same scope. stdout: "P TAB
#                 path" for each ordinary note and for each event whose state
#                 is current and that has no review issue (stale source, bad
#                 source date, ...).
#   mode=bm25count / bm25score
#                 NOT run here: this file is loaded BEFORE lib/search.awk, so
#                 the one rule below sees every record first. "P TAB path"
#                 rows (the first operand, standard input) name the eligible
#                 paths; any index.tsv or blocks.tsv row of another path is
#                 dropped with next, so lib/search.awk ranks the eligible
#                 files only and stays untouched.
#   mode=top      stdin: bm25score rows sorted best first. stdout: the first 40
#                 distinct paths, one per line.
#   mode=pack     stdin: ranked paths. env: KL_Q_HEAD (section heading),
#                 KL_Q_ROOT. vars: room (bytes the section may use in the final
#                 output), esc (1 when the output is JSON: a quote, a backslash
#                 and a line feed cost 2 bytes), hb (bytes a byte above 127
#                 costs on the wire: 1, or 3 when the emitter escapes it),
#                 maxn (items, at most). stdout: the section, or nothing.
#
# Pack in short: a path is taken whole or not at all (one that does not fit is
# skipped and the next is tried); every taken item first reserves its path line
# plus a minimal excerpt; what is left is shared out evenly, an item that needs
# less than its share gives the rest back. Excerpts are one line, valid UTF-8,
# cut on a character boundary (and at a word end when one is near), and end in
# three dots when cut.
# No literal backslash in this file: control characters come from sprintf.

BEGIN {
  QTAB = sprintf("%c", 9)
  QLF = sprintf("%c", 10)
  QCR = sprintf("%c", 13)
  QDQ = sprintf("%c", 34)
  QSQ = sprintf("%c", 39)
  QBS = sprintf("%c", 92)
  qy_priv = ENVIRON["Q_PRIVATE_DIR"]
  while (length(qy_priv) && substr(qy_priv, length(qy_priv), 1) == "/") qy_priv = substr(qy_priv, 1, length(qy_priv) - 1)
  qy_priv = private_fold(qy_priv)
  QBOM = sprintf("%c%c%c", 239, 187, 191)
  QWSL = "^[ " QTAB QCR "]+"
  QWSR = "[ " QTAB QCR "]+$"
  FS = QTAB
  for (qi = 1; qi < 256; qi++) qord[sprintf("%c", qi)] = qi
  QY_MINX = 32
  qy_nf = 0
  qy_nc = 0
}

# ---- eligibility pre-filter for lib/search.awk ---------------------------------

mode == "bm25count" || mode == "bm25score" {
  if ($1 == "P" && NF == 2) { qy_ok[$2] = 1; next }
  if (!(mode == "bm25score" && FNR == NR) && !($1 in qy_ok)) next
}

# ---- collecting input ------------------------------------------------------------

mode == "squeeze" { qy_in = qy_in (NR > 1 ? " " : "") $0 }
mode == "scan" && length($0) { qy_list[++qy_nf] = $0 }
mode == "pack" && length($0) { qy_cand[++qy_nc] = $0 }
mode == "top" && NF >= 2 && length($2) && !($2 in qy_seen) && qy_nt < 40 { qy_seen[$2] = 1; qy_rank[++qy_nt] = $2 }
mode == "elig" {
  if ($1 == "O") qy_note[$2] = 1
  else if ($1 == "E") qy_evt[$2] = 1
  else if ($1 == "S" && NF == 10 && $8 == "current") qy_cur[$10] = 1
  else if ($1 == "R" && NF == 9) qy_bad[$9] = 1
}

END {
  if (mode == "squeeze") qy_do_squeeze()
  else if (mode == "scan") qy_do_scan()
  else if (mode == "elig") qy_do_elig()
  else if (mode == "top") qy_do_top()
  else if (mode == "pack") qy_do_pack()
}

# ---- small helpers ---------------------------------------------------------------

function qy_byte(c) { return (c in qord) ? qord[c] : 0 }
function qy_rtrim(s) { sub(QWSR, "", s); return s }
function qy_trim(s) { sub(QWSL, "", s); sub(QWSR, "", s); return s }
function qy_unquote(s,   c) {
  c = substr(s, 1, 1)
  if (length(s) >= 2 && (c == QDQ || c == QSQ) && substr(s, length(s), 1) == c)
    s = qy_trim(substr(s, 2, length(s) - 2))
  return s
}
function qy_token(s) { return s ~ "^[A-Za-z0-9][A-Za-z0-9._-]*$" }
function qy_isdate(s,   y, m, d, n) {
  if (s !~ "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$") return 0
  y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
  if (m < 1 || m > 12 || d < 1) return 0
  n = 31
  if (m == 4 || m == 6 || m == 9 || m == 11) n = 30
  if (m == 2) n = (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)) ? 29 : 28
  return d <= n
}
function qy_path(p) { return ((qy_root == "") ? "." : qy_root) "/" p }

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

# Match directory components as in digest.awk, including a non-ASCII
# symbol prefix such as the default folder icon. The final component is a file.
function qy_private(p,   parts, n, i, c, k, pre) {
  if (qy_priv == "") return 0
  while ((i = index(p, QBS)) > 0) p = substr(p, 1, i - 1) "/" substr(p, i + 1)
  n = split(p, parts, "/")
  for (i = 1; i < n; i++) {
    c = private_fold(parts[i])
    if (c == qy_priv) return 1
    k = length(c) - length(qy_priv)
    if (k >= 2 && substr(c, k + 1) == qy_priv && substr(c, k, 1) == " ") {
      pre = substr(c, 1, k - 1)
      if (pre != "" && pre !~ /[ -~]/) return 1
    }
  }
  return 0
}

# Valid UTF-8 only: every control byte (and a C1 control) becomes a space, every
# byte that is not part of a well-formed sequence becomes a question mark.
function qy_clean(s,   out, i, len, c, b, need, j, d, ok, seq, lo, hi) {
  out = ""
  len = length(s)
  i = 1
  while (i <= len) {
    c = substr(s, i, 1)
    b = qy_byte(c)
    if (b < 128) {
      out = out ((b < 32 || b == 127) ? " " : c)
      i++
      continue
    }
    need = 0
    if (b >= 194 && b <= 223) need = 1
    else if (b >= 224 && b <= 239) need = 2
    else if (b >= 240 && b <= 244) need = 3
    ok = (need > 0 && i + need <= len)
    seq = c
    if (ok) {
      for (j = 1; j <= need; j++) {
        d = qy_byte(substr(s, i + j, 1))
        lo = 128; hi = 191
        if (j == 1) {
          if (b == 224) lo = 160
          else if (b == 237) hi = 159
          else if (b == 240) lo = 144
          else if (b == 244) hi = 143
        }
        if (d < lo || d > hi) { ok = 0; break }
        seq = seq substr(s, i + j, 1)
      }
    }
    if (ok) {
      if (b == 194 && qy_byte(substr(s, i + 1, 1)) < 160) out = out " "
      else out = out seq
      i += need + 1
    } else {
      out = out "?"
      i++
    }
  }
  return out
}

function qy_squeeze(s) {
  gsub(/ +/, " ", s)
  sub(/^ /, "", s)
  sub(/ $/, "", s)
  return s
}

# At most lim bytes of s, never inside a character.
function qy_cut(s, lim,   c, b) {
  if (length(s) <= lim) return s
  c = lim
  while (c > 0) {
    b = qy_byte(substr(s, c + 1, 1))
    if (b >= 128 && b < 192) c--
    else break
  }
  s = substr(s, 1, c)
  sub(/ +$/, "", s)
  return s
}

# ---- squeeze ---------------------------------------------------------------------

function qy_do_squeeze(   s) {
  s = qy_squeeze(qy_clean(qy_in))
  print qy_cut(s, 512)
}

# ---- scan ------------------------------------------------------------------------

function qy_do_scan(   i, asof, wp, wm) {
  qy_root = ENVIRON["KL_Q_ROOT"]
  asof = ENVIRON["KL_Q_ASOF"]
  wp = ENVIRON["KL_Q_PROJECT"]
  wm = ENVIRON["KL_Q_MACHINE"]
  if (!qy_isdate(asof)) exit 3
  if (wp != "" && !qy_token(wp)) exit 4
  if (wm != "" && !qy_token(wm)) exit 5
  for (i = 1; i <= qy_nf; i++) qy_scan_one(qy_list[i], asof, wp, wm)
}

function qy_scan_one(p, asof, wp, wm,   f, line, n, rc, t, i, k, v, infm, closed, evt, rej, nxp, xp, hasp, pv, hasm, mv) {
  if (qy_private(p)) return
  f = qy_path(p)
  n = 0
  while ((rc = (getline line < f)) > 0) {
    n++
    if (n == 1 && index(line, QBOM) == 1) line = substr(line, 4)
    t = qy_rtrim(line)
    if (n == 1) {
      if (t != "---") break
      infm = 1
      continue
    }
    if (t == "---") { closed = 1; break }
    i = index(t, ":")
    if (i > 1) {
      k = substr(t, 1, i - 1)
      v = qy_unquote(qy_trim(substr(t, i + 1)))
      if (k == "knotlog_event") evt = 1
      else if (k == "validity") { if (tolower(v) == "rejected") rej = 1 }
      else if (k == "expires_at") { nxp++; xp = v }
      else if (k == "project") { hasp = 1; pv = v }
      else if (k == "machine") { hasm = 1; mv = v }
    }
  }
  close(f)
  if (rc < 0) return
  if (evt) { print "E" QTAB p; return }
  if (infm && !closed) return
  if (rej) return
  if (nxp > 1) return
  if (nxp == 1 && (!qy_isdate(xp) || xp <= asof)) return
  if (wp != "" && hasp && pv != wp) return
  if (wm != "" && hasm && mv != wm) return
  print "O" QTAB p
}

# ---- elig ------------------------------------------------------------------------

function qy_do_elig(   p) {
  for (p in qy_note) print "P" QTAB p
  for (p in qy_cur) if ((p in qy_evt) && !(p in qy_bad)) print "P" QTAB p
}

# ---- top -------------------------------------------------------------------------

function qy_do_top(   i) {
  for (i = 1; i <= qy_nt; i++) print qy_rank[i]
}

# ---- pack ------------------------------------------------------------------------

# Bytes s takes up in the final output.
function qy_cost(s,   i, len, c, t) {
  t = 0
  len = length(s)
  for (i = 1; i <= len; i++) {
    c = substr(s, i, 1)
    if (c == QDQ || c == QBS) t += qy_qb
    else if (qy_byte(c) >= 128) t += qy_hb
    else t++
  }
  return t
}

# The longest prefix of the (clean) s that costs at most lim, ending on a
# character boundary and, when the cut falls inside a word that began in the
# second half of the prefix, at the word's start. qy_takec is its cost.
function qy_take(s, lim,   i, len, c, b, u, w, t, r, k) {
  len = length(s)
  i = 1
  t = 0
  while (i <= len) {
    c = substr(s, i, 1)
    b = qy_byte(c)
    if (b < 128) { u = 1; w = (c == QDQ || c == QBS) ? qy_qb : 1 }
    else {
      u = (b >= 240) ? 4 : ((b >= 224) ? 3 : 2)
      w = u * qy_hb
    }
    if (t + w > lim) break
    t += w
    i += u
  }
  r = substr(s, 1, i - 1)
  if (i <= len && substr(s, i, 1) != " ") {
    for (k = length(r); k > 0; k--) if (substr(r, k, 1) == " ") break
    if (k * 2 > length(r)) r = substr(r, 1, k - 1)
  }
  sub(/ +$/, "", r)
  qy_takec = qy_cost(r)
  return r
}

# s whole when it costs at most lim, else a prefix plus three dots that does.
# Empty when not even one character fits. qy_fitc is the cost of the result.
function qy_fit(s, lim,   c, r) {
  c = qy_cost(s)
  if (c <= lim) { qy_fitc = c; return s }
  qy_fitc = 0
  if (lim < 4) return ""
  r = qy_take(s, lim - 3)
  if (r == "") return ""
  qy_fitc = qy_takec + 3
  return r "..."
}

# The readable text of a note: front matter skipped, lines joined with single
# spaces, about cap bytes of it at most.
function qy_body(p, cap,   f, line, n, infm, rc, t, acc) {
  f = qy_path(p)
  n = 0
  infm = 0
  acc = ""
  while ((rc = (getline line < f)) > 0) {
    n++
    if (n == 1 && index(line, QBOM) == 1) line = substr(line, 4)
    t = qy_rtrim(line)
    if (n == 1 && t == "---") { infm = 1; continue }
    if (infm) { if (t == "---") infm = 0; continue }
    line = qy_squeeze(qy_clean(line))
    if (line == "") continue
    acc = (acc == "") ? line : acc " " line
    if (length(acc) >= cap) break
  }
  close(f)
  return acc
}

function qy_do_pack(   head, avail, used, n, i, p, pc, body, mp, mc, need, left, nact, share, chg, ex, out, tot, lfw) {
  qy_root = ENVIRON["KL_Q_ROOT"]
  qy_hb = (hb + 0 < 1) ? 1 : hb + 0
  qy_qb = (esc + 0) ? 2 : 1
  lfw = (esc + 0) ? 2 : 1
  head = qy_squeeze(qy_clean(ENVIRON["KL_Q_HEAD"]))
  room += 0
  maxn += 0
  if (maxn < 1) maxn = 5
  if (head == "") return
  avail = room - (qy_cost(head) + lfw)
  if (avail <= 0) return
  used = 0
  n = 0
  for (i = 1; i <= qy_nc && n < maxn; i++) {
    p = qy_cand[i]
    if (qy_private(p)) continue
    if (qy_clean(p) != p) continue
    pc = 2 + qy_cost(p) + lfw
    if (used + pc > avail) continue
    body = qy_body(p, avail)
    need = pc
    mc = 0
    if (body != "") {
      mp = qy_fit(body, QY_MINX)
      mc = qy_fitc
      if (mp == "") continue
      need = pc + 2 + lfw + mc
    }
    if (used + need > avail) continue
    n++
    sp[n] = p
    spc[n] = pc
    sb[n] = body
    sal[n] = mc
    sfull[n] = (body == "") ? 0 : qy_cost(body)
    used += need
  }
  if (n == 0) return

  # Share what is left: equal parts, an item that needs less hands the rest back.
  left = avail - used
  while (left > 0) {
    nact = 0
    for (i = 1; i <= n; i++) if (sal[i] < sfull[i]) nact++
    if (nact == 0) break
    share = int(left / nact)
    if (share < 1) {
      for (i = 1; i <= n && left > 0; i++) if (sal[i] < sfull[i]) { sal[i]++; left-- }
      break
    }
    chg = 0
    for (i = 1; i <= n; i++) {
      if (sal[i] >= sfull[i]) continue
      if (sfull[i] - sal[i] <= share) { left -= sfull[i] - sal[i]; sal[i] = sfull[i]; chg = 1 }
    }
    if (!chg) {
      for (i = 1; i <= n; i++) if (sal[i] < sfull[i]) { sal[i] += share; left -= share }
    }
  }

  tot = qy_cost(head) + lfw
  out = head QLF
  for (i = 1; i <= n; i++) {
    out = out "- " sp[i] QLF
    tot += spc[i]
    if (sb[i] != "") {
      ex = qy_fit(sb[i], sal[i])
      if (ex != "") {
        out = out "  " ex QLF
        tot += 2 + lfw + qy_fitc
      }
    }
  }
  if (tot > room) return
  printf "%s", out
}
