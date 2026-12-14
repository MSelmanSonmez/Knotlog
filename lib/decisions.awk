# knotlog decisions / review: read-only views of opt-in decision events.
# stdin: eligible vault-relative .md paths (_q_mdlist); cwd: the vault root.
# env: KL_DEC_ASOF (required), KL_DEC_PROJECT, KL_DEC_MACHINE (filters),
# KL_DEC_REVIEW=1 (one row per actionable issue instead of one per event).
# stdout: unsorted TSV rows without the header. exit 1: a listed note could
# not be read; exit 3: the as-of date is not a real date; exit 4 / 5: the
# project / machine filter is not a valid name. Nothing is printed then.
# Only listed paths are ever opened: metadata is compared, never opened.
# No literal backslash in this file: control characters come from sprintf.

function rtrim(s) { sub(WSR, "", s); return s }
function trim(s) { sub(WSL, "", s); sub(WSR, "", s); return s }
function unquote(s,   c) {
  c = substr(s, 1, 1)
  if (length(s) >= 2 && (c == DQ || c == SQ) && substr(s, length(s), 1) == c)
    s = trim(substr(s, 2, length(s) - 2))
  return s
}
function token(s) { return s ~ "^[A-Za-z0-9][A-Za-z0-9._-]*$" }
function isdate(s,   y, m, d, n) {
  if (s !~ "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$") return 0
  y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
  if (m < 1 || m > 12 || d < 1) return 0
  n = 31
  if (m == 4 || m == 6 || m == 9 || m == 11) n = 30
  if (m == 2) n = (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)) ? 29 : 28
  return d <= n
}

# One pass per note: frontmatter, then block markers outside fenced code.
function readnote(p,   f, line, t, n, rc, infm, closed, dup, fence, i, k, w, parts, fm) {
  f = "./" p
  split("", fm)
  while ((rc = (getline line < f)) > 0) {
    n++
    if (n == 1 && index(line, BOM) == 1) line = substr(line, length(BOM) + 1)
    t = rtrim(line)
    if (n == 1 && t == "---") { infm = 1; continue }
    if (infm) {
      if (t == "---") { infm = 0; closed = 1; continue }
      i = index(t, ":")
      if (i > 1) {
        k = substr(t, 1, i - 1)
        if (k in KNOWN) {
          if (k in fm) dup = 1
          if (k in fm && k == "expires_at") twice_end[p] = 1
          fm[k] = unquote(trim(substr(t, i + 1)))
          # Any rejecting line counts: a later duplicate cannot revive a note.
          if (k == "validity" && tolower(fm[k]) == "rejected") rejected[p] = 1
        }
      }
      continue
    }
    t = trim(t)
    w = substr(t, 1, 3)
    if (fence != "") { if (w == fence) fence = ""; continue }
    if (w == "```" || w == "~~~") { fence = w; continue }
    k = split(t, parts, " ")
    if (k && substr(parts[k], 1, 1) == "^") marks[p, substr(parts[k], 2)]++
  }
  close(f)
  if (rc < 0) failed = 1
  # Any note can be evidence, so keep its explicit expiry for review.
  if ("expires_at" in fm) note_end[p] = fm["expires_at"]
  if (!("knotlog_event" in fm)) return
  nrec++
  file[nrec] = p
  broken_head[nrec] = (dup || !closed)
  for (k in fm) { F[nrec, k] = fm[k]; has[nrec, k] = 1 }
}

# Verified "path#^marker", or "" when the reference does not hold.
function source_of(r,   s, i, p, m) {
  s = F[r, "source_ref"]
  i = index(s, "#^")
  if (i < 2) return ""
  p = substr(s, 1, i - 1); m = substr(s, i + 2)
  if (!(p in listed) || (p in rejected)) return ""
  if (m !~ "^[A-Za-z0-9-]+$" || marks[p, m] != 1) return ""
  return s
}

function same_scope(a, b) {
  return proj[a] == proj[b] && mach[a] == mach[b] && key[a] == key[b]
}
# Does the supersedes chain starting at event t hold a structural fault?
# Ends: every member of a cycle is flawed. Source and expiry do not count.
function unsound(t) {
  while (t) {
    if (flawed[t] || dangling[t]) return t
    t = tgt[t]
  }
  return 0
}
function in_view(r) {
  return want_m == "" || mach[r] == "" || mach[r] == want_m
}
function defect(s) {
  return s == "rejected" || s == "invalid" || s == "date_conflict" || s == "duplicate" || s == "cycle" || s == "future"
}

# Smallest non-empty id, so the related column does not depend on file order.
function least(a, b) {
  if (a == "") return b
  if (b == "") return a
  return ((b "") < (a "")) ? b : a
}

function row_start(r) {
  return dash(id[r]) TAB dash(proj[r]) TAB (badmach[r] ? "?" : dash(mach[r])) TAB dash(key[r])
}
function clean_path(p) {
  gsub(TAB, "?", p); gsub(CR, "?", p)
  return p
}
function issue(r, what, rel) {
  print row_start(r) TAB what TAB dash(rel) TAB dash(src[r]) TAB clean_path(file[r])
}

# Every actionable issue of one event: one problem never hides another. Only
# the event's own faults are reported once it has been superseded.
function review(r,   t, bad, p) {
  if (file[r] in rejected || st[r] == "historical") return
  if (baddate[r]) issue(r, "invalid_date", "")
  if (badfields[r]) issue(r, "invalid", "")
  if (clash[r]) issue(r, "date_conflict", "")
  if (id[r] != "" && count[id[r]] > 1) issue(r, "duplicate", "")
  if (r in cyc) issue(r, "cycle", sup[r])
  if (future[r] || (r in retired)) return
  if (src[r] == "") {
    if (F[r, "source_ref"] != "") issue(r, "broken_source", "")
  } else {
    p = substr(src[r], 1, index(src[r], "#^") - 1)
    if (p in note_end) {
      if ((p in twice_end) || !isdate(note_end[p])) issue(r, "source_invalid_date", "")
      else if (note_end[p] <= asof) issue(r, "stale_source", "")
    }
  }
  if (sup[r] != "" && !(r in cyc)) {
    t = tgt[r]
    if (count[sup[r]] + 0 == 0) issue(r, "orphan_supersedes", sup[r])
    else if (!t || (t in cyc) || proj[t] == "" || key[t] == "" || badmach[t]) issue(r, "broken_link", sup[r])
    else if (!same_scope(r, t)) {
      if (proj[r] != "" && key[r] != "" && !badmach[r]) issue(r, "cross_scope", sup[r])
    } else {
      bad = unsound(t)
      if (bad) issue(r, "broken_link", id[bad])
    }
  }
  if (expired[r] && !clash[r]) issue(r, "expired", "")
  if (st[r] == "unknown") issue(r, "unknown", doubt[r])
  if (final[r] == "conflict") issue(r, "conflict", rival[r])
}

BEGIN {
  TAB = sprintf("%c", 9); CR = sprintf("%c", 13)
  DQ = sprintf("%c", 34); SQ = sprintf("%c", 39)
  BOM = sprintf("%c%c%c", 239, 187, 191)
  WSL = "^[ " TAB CR "]+"; WSR = "[ " TAB CR "]+$"
  nk = split("knotlog_event id kind project machine key origin recorded_at effective_from expires_at supersedes source_ref validity", names, " ")
  for (i = 1; i <= nk; i++) KNOWN[names[i]] = 1
  asof = ENVIRON["KL_DEC_ASOF"]
  want_p = ENVIRON["KL_DEC_PROJECT"]
  want_m = ENVIRON["KL_DEC_MACHINE"]
  reviewing = ENVIRON["KL_DEC_REVIEW"] == "1"
}

length($0) { order[++nfile] = $0; listed[$0] = 1 }

END {
  if (!isdate(asof)) exit 3
  if (want_p != "" && !token(want_p)) exit 4
  if (want_m != "" && !token(want_m)) exit 5
  for (i = 1; i <= nfile; i++) readnote(order[i])
  if (failed) exit 1

  # Fields.
  for (r = 1; r <= nrec; r++) {
    id[r] = token(F[r, "id"]) ? F[r, "id"] : ""
    proj[r] = token(F[r, "project"]) ? F[r, "project"] : ""
    key[r] = token(F[r, "key"]) ? F[r, "key"] : ""
    mach[r] = token(F[r, "machine"]) ? F[r, "machine"] : ""
    badmach[r] = ((r, "machine") in has) && mach[r] == ""
    sup[r] = token(F[r, "supersedes"]) ? F[r, "supersedes"] : ""
    k = F[r, "kind"]
    kind[r] = (k == "decision" || k == "preference" || k == "fact" || k == "lesson") ? k : ""
    o = F[r, "origin"]
    origin[r] = (o == "declaration" || o == "inference") ? o : ""
    rec = F[r, "recorded_at"]; eff = F[r, "effective_from"]; end = F[r, "expires_at"]
    badfields[r] = (broken_head[r] || F[r, "knotlog_event"] != "1" || id[r] == "" ||
      proj[r] == "" || key[r] == "" || kind[r] == "" || origin[r] == "" || badmach[r] ||
      !((r, "recorded_at") in has) || !((r, "effective_from") in has) || F[r, "source_ref"] == "" ||
      (((r, "supersedes") in has) && sup[r] == ""))
    baddate[r] = (((r, "recorded_at") in has) && !isdate(rec)) ||
      (((r, "effective_from") in has) && !isdate(eff)) ||
      (((r, "expires_at") in has) && !isdate(end))
    invalid[r] = badfields[r] || baddate[r]
    future[r] = (isdate(rec) && rec > asof) || (isdate(eff) && eff > asof)
    expired[r] = isdate(end) && end <= asof
    if (id[r] != "") { count[id[r]]++; byid[id[r]] = r }
  }

  # Cycles along supersedes, over unique ids only.
  for (r = 1; r <= nrec; r++) {
    if (id[r] == "" || count[id[r]] != 1) continue
    split("", seen)
    c = sup[r]
    while (c != "" && count[c] == 1 && !(c in seen)) {
      if (c == id[r]) { cyc[r] = 1; break }
      seen[c] = 1
      c = sup[byid[c]]
    }
  }

  # Structural faults of each record, needed before any chain is walked.
  for (r = 1; r <= nrec; r++) {
    t = (sup[r] != "" && count[sup[r]] == 1) ? byid[sup[r]] : 0
    tgt[r] = t
    end = F[r, "expires_at"]; eff = F[r, "effective_from"]
    clash[r] = isdate(eff) && isdate(end) && end <= eff
    if (t && isdate(eff) && isdate(F[t, "effective_from"]) && eff < F[t, "effective_from"]) clash[r] = 1
    flawed[r] = (file[r] in rejected) || invalid[r] || clash[r] ||
      (id[r] != "" && count[id[r]] > 1) || (r in cyc) || future[r]
    dangling[r] = sup[r] != "" && (!t || !same_scope(r, t))
  }

  # Each record with its chain.
  for (r = 1; r <= nrec; r++) {
    t = tgt[r]
    src[r] = source_of(r)
    link = ""
    if (sup[r] != "") {
      if (!t || (t in cyc) || proj[t] == "" || key[t] == "" || badmach[t]) link = "broken_link"
      else if (!same_scope(r, t)) link = "cross_scope"
      else if (unsound(t)) link = "broken_link"
    }
    if (file[r] in rejected) st[r] = "rejected"
    else if (invalid[r]) st[r] = "invalid"
    else if (clash[r]) st[r] = "date_conflict"
    else if (count[id[r]] > 1) st[r] = "duplicate"
    else if (r in cyc) st[r] = "cycle"
    else if (future[r]) st[r] = "future"
    else if (src[r] == "") st[r] = "broken_source"
    else if (link != "") st[r] = link
    else if (expired[r]) st[r] = "expired"
    else st[r] = "ok"
  }

  # A successor retires its target even when it is broken or expired. One that
  # cannot be trusted at all leaves the target unknown, never current again.
  for (r = 1; r <= nrec; r++) {
    if (sup[r] == "" || count[sup[r]] != 1 || (file[r] in rejected) || future[r]) continue
    t = byid[sup[r]]
    if (proj[r] != "" && key[r] != "" && !badmach[r] && !same_scope(r, t)) continue
    if (st[r] == "invalid" || st[r] == "date_conflict" || st[r] == "duplicate" || st[r] == "cycle") {
      unsure[t] = 1
      doubt[t] = least(doubt[t], id[r])
    } else retired[t] = 1
  }
  for (r = 1; r <= nrec; r++) {
    if (defect(st[r])) continue
    if (r in retired) st[r] = "historical"
    else if (r in unsure) st[r] = "unknown"
  }

  # Competing claims on one project and key.
  for (r = 1; r <= nrec; r++) {
    if (proj[r] == "" || key[r] == "" || future[r] || expired[r]) continue
    if (st[r] == "rejected" || st[r] == "historical" || st[r] == "expired" || !in_view(r)) continue
    slot = proj[r] SUBSEP key[r]
    member[slot, ++size[slot]] = r
  }
  for (r = 1; r <= nrec; r++) {
    final[r] = st[r]
    if (st[r] != "ok") continue
    final[r] = "current"
    slot = proj[r] SUBSEP key[r]
    for (i = 1; i <= size[slot]; i++) {
      s = member[slot, i]
      if (s != r && (mach[s] == mach[r] || mach[s] == "" || mach[r] == "")) {
        final[r] = "conflict"
        if (!reviewing) break
        rival[r] = least(rival[r], id[s])
      }
    }
  }

  for (r = 1; r <= nrec; r++) {
    if (want_p != "" && proj[r] != want_p) continue
    if (!in_view(r)) continue
    if (reviewing) { review(r); continue }
    print row_start(r) TAB dash(kind[r]) TAB dash(origin[r]) TAB final[r] TAB dash(src[r]) TAB clean_path(file[r])
  }
}

function dash(s) {
  if (s == "") return "-"
  gsub(TAB, "?", s); gsub(CR, "?", s)
  return s
}
