#!/bin/sh
# Checks the local-vault adaptations (Y1, Y3-Y10, Y13) on synthetic fixtures,
# through the real CLI. Real marker shapes: <!-- kurallar:start --> ..,
# <!-- temeller:start --> .., <!-- konular:start --> .. (whole lines).
#
#   sh tests/bench/vault-rehearsal.sh WORKDIR
#
#   WORKDIR  new or empty directory (absolute path); fixtures stay for inspection
#   KNOTLOG  env: the knotlog script to check (default: this checkout's)
#
# Exits 1 on any mismatch, 2 on usage or setup errors. Every name, path and
# sentence below is made up. Never deletes anything outside its own fixtures,
# never touches git, never uses the network. Not called by run.sh.

[ "$#" -eq 1 ] || { echo "usage: $0 WORKDIR" >&2; exit 2; }
set -eu
umask 077
unset CDPATH
HERE=$(cd "$(dirname "$0")" && pwd) || exit 2
ROOT=$(cd "$HERE/../.." && pwd) || exit 2
KL=${KNOTLOG:-$ROOT/knotlog}
[ -f "$KL" ] || { echo "vault-rehearsal: no knotlog at $KL" >&2; exit 2; }

case $1 in /*) ;; *) echo "use an absolute work directory" >&2; exit 2 ;; esac
mkdir -p "$1" || exit 2
W=$(cd "$1" && pwd) || exit 2
entries=$(ls -A "$W") || exit 2
[ -z "$entries" ] || { echo "vault-rehearsal: $W is not empty" >&2; exit 2; }

mkdir -p "$W/home" "$W/xdg/config" "$W/xdg/data" "$W/xdg/cache" "$W/tmp" "$W/out" "$W/run"
HOME=$W/home
XDG_CONFIG_HOME=$W/xdg/config
XDG_DATA_HOME=$W/xdg/data
XDG_CACHE_HOME=$W/xdg/cache
XDG_RUNTIME_DIR=$W/run
TMPDIR=$W/tmp
unset KNOTLOG_HOME QUIPU_HOME KNOTLOG_HOOK QUIPU_HOOK KNOTLOG_CTX_MAX QUIPU_CTX_MAX KNOTLOG_LANG QUIPU_LANG
export HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_RUNTIME_DIR TMPDIR

FAILS=0
PASS=0
TAB=$(printf '\t')
ok() { PASS=$((PASS + 1)); }
bad() { FAILS=$((FAILS + 1)); printf 'FAIL %s\n' "$1"; }
expect() { # label expected actual
  if [ "$2" = "$3" ]; then ok; else bad "$1: want [$2] got [$3]"; fi
}
same() { # label file-a file-b
  if cmp -s "$2" "$3"; then ok; else bad "$1: $2 differs from $3"; fi
}
cnt() { # needle file: lines holding the needle (fixed string)
  grep -c -F -- "$1" "$2" || true
}
sum() { # numbers...: their total
  _s=0
  for _n in "$@"; do _s=$((_s + _n)); done
  echo "$_s"
}
cntx() { # whole-line needle file
  grep -c -x -F -- "$1" "$2" || true
}
i18n() { # LANG KEY
  awk -F= -v k="$2" '$1 == k { sub(/^[^=]*=/, ""); print; exit }' "$ROOT/i18n/$1.txt"
}

# mkv DIR LANG LAYOUT: a vault folder with a config and nothing else.
mkv() {
  mkdir -p "$1/.knotlog"
  printf 'lang=%s\nlayout=%s\n' "$2" "$3" > "$1/.knotlog/config"
}
hand() { # DIR: opt that vault in to a hand-kept Son-Oturum.md (session_hand=1)
  printf 'session_hand=1\n' >> "$1/.knotlog/config"
}
use() { # DIR: point every command at that vault
  KNOTLOG_VAULT=$1
  QUIPU_VAULT=$1
  export KNOTLOG_VAULT QUIPU_VAULT
}
kl() { # args...: run knotlog in the current vault, stdin closed
  sh "$KL" "$@" </dev/null
}
doctor() { # OUT-NAME: run doctor inside the current vault
  (cd "$KNOTLOG_VAULT" && sh "$KL" doctor </dev/null) > "$W/out/$1.txt" 2>&1 || true
}
rows() { # file name: doctor rows whose second column is that name
  awk -F"$TAB" -v n="$2" '$2 == n { c++ } END { print c + 0 }' "$1"
}
RULES_BLK='<!-- kurallar:start -->
## Blokta Kural Bir
- onay almadan silme yok
<!-- kurallar:end -->'
FACTS_BLK='<!-- temeller:start -->
- Karar: blok olgusu bir
- Tercih: blok olgusu iki
<!-- temeller:end -->'

# ---------------------------------------------------------------- Y1 + Y13 + Y7
# Rules and facts blocks in the root CLAUDE.md: no seed files, the block is
# the source, --bridge prints it once, AGENTS.md text is not the blocks' place.
V=$W/y1; mkv "$V" tr tr; use "$V"
printf '# Proje\n\n%s\n\n%s\n' "$RULES_BLK" "$FACTS_BLK" > "$V/CLAUDE.md"
kl init --no-prompt >"$W/out/y1-init.txt" 2>&1 || bad "y1 init rc"
expect "Y1 no Kurallar.md seed" no "$([ -f "$V/Kurallar.md" ] && echo yes || echo no)"
expect "Y1 no Rules.md seed" no "$([ -f "$V/Rules.md" ] && echo yes || echo no)"
expect "Y1 no Temeller.md seed" no "$([ -f "$V/Temeller.md" ] && echo yes || echo no)"
expect "Y1 no Gerçekler.md seed" no "$([ -f "$V/Gerçekler.md" ] && echo yes || echo no)"
expect "Y1 init says nothing about seeding facts" 0 "$(cnt "$(i18n tr init_facts)" "$W/out/y1-init.txt")"
expect "Y1 blocks survive init, once each" "1 1" \
  "$(cntx '<!-- kurallar:start -->' "$V/CLAUDE.md") $(cntx '<!-- temeller:start -->' "$V/CLAUDE.md")"
kl context > "$W/out/y1-ctx.txt" 2>&1 || bad "y1 context rc"
expect "Y1 context uses the rules block heading" 1 "$(cntx '## Blokta Kural Bir' "$W/out/y1-ctx.txt")"
expect "Y1 context uses the facts block lines" "1 1" \
  "$(cntx '- Karar: blok olgusu bir' "$W/out/y1-ctx.txt") $(cntx '- Tercih: blok olgusu iki' "$W/out/y1-ctx.txt")"
# --bridge: the blocks are in CLAUDE.md already; the context block must not repeat them.
cp "$V/AGENTS.md" "$W/out/y1-agents.before"
kl context --bridge >/dev/null 2>&1 || bad "y1 bridge rc"
kl context --bridge >/dev/null 2>&1 || bad "y1 bridge rc (2nd)"
expect "Y1 bridge: block lines appear once in CLAUDE.md" "1 1 1" \
  "$(cnt 'Blokta Kural Bir' "$V/CLAUDE.md") $(cnt 'blok olgusu bir' "$V/CLAUDE.md") $(cnt 'blok olgusu iki' "$V/CLAUDE.md")"
expect "Y1 bridge: one context block in CLAUDE.md" 1 "$(cnt 'knotlog:context:start' "$V/CLAUDE.md")"
expect "Y1 bridge: AGENTS.md never receives the blocks" 0 "$(sum "$(cnt 'blok olgusu' "$V/AGENTS.md")" "$(cnt 'Blokta Kural' "$V/AGENTS.md")")"
# AGENTS.md outside the context block is the static bridge: byte for byte as init wrote it.
sed '/knotlog:context:start/,/knotlog:context:end/d' "$V/AGENTS.md" > "$W/out/y1-agents.after"
sed '/knotlog:context:start/,/knotlog:context:end/d' "$W/out/y1-agents.before" > "$W/out/y1-agents.before2"
same "Y1 AGENTS.md static text unchanged by bridge" "$W/out/y1-agents.before2" "$W/out/y1-agents.after"
# Doctor counts the blocks: rules block = the rules file, facts block = the facts record.
printf 'oturum\n' > "$V/Son-Oturum.md"
printf 'cekirdek\n' > "$V/Çekirdek.md"
printf 'gunluk\n' > "$V/Günlük.md"
printf 'konular\n' > "$V/Konular.md"
doctor y1-doc
FULL=$(printf "$(i18n tr doc_mem_full)" 5 5)
expect "Y1 doctor: memory 5/5 with the rules block and no rules file" 1 "$(cnt "$FULL" "$W/out/y1-doc.txt")"
FACTN=$(printf "$(i18n tr doc_facts_n)" 2)
expect "Y1 doctor: facts row counts the block's 2 lines" 1 "$(cnt "$FACTN" "$W/out/y1-doc.txt")"
# Control: only the facts block removed -> the old behaviour (no facts row, no file).
V=$W/y1c; mkv "$V" tr tr; use "$V"
printf '# Proje\n' > "$V/CLAUDE.md"
kl init --no-prompt >/dev/null 2>&1 || bad "y1c init rc"
expect "Y1 control: without blocks the seeds are made" "yes yes" \
  "$([ -f "$V/Kurallar.md" ] && echo yes || echo no) $([ -f "$V/Temeller.md" ] && echo yes || echo no)"
# Blocks that are not real ones leave the old behaviour (seeds are made):
# English words, the invented knotlog: prefix, markers inside a line, a start
# without its end, an end before its start, and markers inside a code fence.
seeds() { # DIR: "rules facts" seed presence for a tr vault whose CLAUDE.md is given
  echo "$([ -f "$1/Kurallar.md" ] && echo yes || echo no) $([ -f "$1/Temeller.md" ] && echo yes || echo no)"
}
fake() { # NAME CLAUDE.md-content: a tr vault with that CLAUDE.md, then init; prints the seed state
  V=$W/$1; mkv "$V" tr tr; use "$V"
  printf '%s\n' "$2" > "$V/CLAUDE.md"
  kl init --no-prompt >/dev/null 2>&1 || bad "$1 init rc"
  seeds "$V"
}
NL='
'
expect "Y1 English words are not markers" "yes yes" \
  "$(fake y1en "<!-- rules:start -->${NL}- x${NL}<!-- rules:end -->${NL}<!-- facts:start -->${NL}- Karar: x${NL}<!-- facts:end -->")"
expect "Y1 the knotlog: prefix is not assumed" "yes yes" \
  "$(fake y1pre "<!-- knotlog:rules:start -->${NL}- x${NL}<!-- knotlog:rules:end -->${NL}<!-- knotlog:facts:start -->${NL}- Karar: x${NL}<!-- knotlog:facts:end -->")"
expect "Y1 markers inside a line are not markers" "yes yes" \
  "$(fake y1inl "metin <!-- kurallar:start --> - x <!-- kurallar:end -->${NL}metin <!-- temeller:start --> - Karar: x <!-- temeller:end -->")"
expect "Y1 a start without its end is not a block" "yes yes" \
  "$(fake y1open "<!-- kurallar:start -->${NL}- x${NL}<!-- temeller:start -->${NL}- Karar: x")"
expect "Y1 an end before its start is not a block" "yes yes" \
  "$(fake y1rev "<!-- kurallar:end -->${NL}- x${NL}<!-- kurallar:start -->${NL}<!-- temeller:end -->${NL}<!-- temeller:start -->")"
expect "Y1 markers inside a code fence are not blocks" "yes yes" \
  "$(fake y1fence "\`\`\`${NL}<!-- kurallar:start -->${NL}- x${NL}<!-- kurallar:end -->${NL}<!-- temeller:start -->${NL}- Karar: x${NL}<!-- temeller:end -->${NL}\`\`\`")"
expect "Y1 one real block only: the other kind is still seeded" "no yes" \
  "$(fake y1one "$RULES_BLK")"
expect "Y1 trailing blanks and CRLF on a marker line are fine" "no no" \
  "$(fake y1crlf "<!-- kurallar:start --> ${NL}- x${NL}<!-- kurallar:end -->${NL}<!-- temeller:start -->$(printf '\r')${NL}- Karar: x${NL}<!-- temeller:end -->$(printf '\r')")"
# Repeat: init and context a second time change nothing.
V=$W/y1; use "$V"
kl init --no-prompt >/dev/null 2>&1 || bad "y1 init rc (2nd)"
kl init --no-prompt >/dev/null 2>&1 || bad "y1 init rc (3rd)"
kl context > "$W/out/y1-ctx2.txt" 2>&1 || bad "y1 context rc (2nd)"
expect "Y1 repeat: each block once in CLAUDE.md after more inits" "1 1 1 1" \
  "$(cntx '<!-- kurallar:start -->' "$V/CLAUDE.md") $(cntx '<!-- kurallar:end -->' "$V/CLAUDE.md") $(cntx '<!-- temeller:start -->' "$V/CLAUDE.md") $(cntx '<!-- temeller:end -->' "$V/CLAUDE.md")"
expect "Y1 repeat: still no seed files" "no no" "$(seeds "$V")"
expect "Y1 repeat: context still quotes each block line once" "1 1 1" \
  "$(cntx '## Blokta Kural Bir' "$W/out/y1-ctx2.txt") $(cntx '- Karar: blok olgusu bir' "$W/out/y1-ctx2.txt") $(cntx '- Tercih: blok olgusu iki' "$W/out/y1-ctx2.txt")"

# Y13: a threads block in the root `Açık Konular.md` is the threads file.
V=$W/y13; mkv "$V" tr tr; use "$V"
printf '# Açık işler\n<!-- konular:start -->\n### Aktif konular\n- sentetik konu bir\n### Kapanmış konular\n<!-- konular:end -->\n' > "$V/Açık Konular.md"
kl init --no-prompt >/dev/null 2>&1 || bad "y13 init rc"
expect "Y13 init makes no Konular.md next to it" no "$([ -f "$V/Konular.md" ] && echo yes || echo no)"
expect "Y13 init makes no Threads.md next to it" no "$([ -f "$V/Threads.md" ] && echo yes || echo no)"
kl context > "$W/out/y13-ctx.txt" 2>&1 || bad "y13 context rc"
expect "Y13 context quotes the line from Açık Konular.md" 1 "$(cntx '- sentetik konu bir' "$W/out/y13-ctx.txt")"
printf '%s\n' '2026-06-15T10:00 | PostToolUse | Edit | notes/a.md' >> "$V/.knotlog/activity.log"
kl remember >/dev/null 2>&1 || bad "y13 remember rc"
expect "Y13 remember adds no second block and no Konular.md" "1 1 0 no" \
  "$(cntx '<!-- konular:start -->' "$V/Açık Konular.md") $(cntx '<!-- konular:end -->' "$V/Açık Konular.md") $(cnt 'knotlog:threads' "$V/Açık Konular.md") $([ -f "$V/Konular.md" ] && echo yes || echo no)"
# Repeat: a second remember (new event) and note --thread keep it one block, in the same file.
printf '%s\n' '2026-06-15T10:30 | PostToolUse | Edit | notes/b.md' >> "$V/.knotlog/activity.log"
kl remember >/dev/null 2>&1 || bad "y13 remember rc (2nd)"
kl note --thread "ikinci sentetik konu" >/dev/null 2>&1 || bad "y13 note --thread rc"
expect "Y13 repeat: still one block, the new thread line is inside it, no Konular.md" "1 1 1 no" \
  "$(cntx '<!-- konular:start -->' "$V/Açık Konular.md") $(cntx '<!-- konular:end -->' "$V/Açık Konular.md") \
$(awk '/^<!-- konular:start -->$/{i=1} i && /ikinci sentetik konu/{c++} /^<!-- konular:end -->$/{i=0} END{print c+0}' "$V/Açık Konular.md") \
$([ -f "$V/Konular.md" ] && echo yes || echo no)"
# An older Konular.md next to it, even one with its own threads block, does not take precedence.
V=$W/y13old; mkv "$V" tr tr; use "$V"
printf '# Açık işler\n<!-- konular:start -->\n### Aktif konular\n- yeni dosya satiri\n### Kapanmış konular\n<!-- konular:end -->\n' > "$V/Açık Konular.md"
printf '<!-- knotlog:threads:start -->\n### Aktif konular\n- eski dosya satiri\n### Kapanmış konular\n<!-- knotlog:threads:end -->\n' > "$V/Konular.md"
cp "$V/Konular.md" "$W/out/y13old.before"
kl init --no-prompt >/dev/null 2>&1 || bad "y13old init rc"
kl context > "$W/out/y13old-ctx.txt" 2>&1 || bad "y13old context rc"
expect "Y13 precedence: context quotes Açık Konular.md, not the old Konular.md" "1 0" \
  "$(cntx '- yeni dosya satiri' "$W/out/y13old-ctx.txt") $(cntx '- eski dosya satiri' "$W/out/y13old-ctx.txt")"
printf '%s\n' '2026-06-15T10:00 | PostToolUse | Edit | notes/a.md' >> "$V/.knotlog/activity.log"
kl remember >/dev/null 2>&1 || bad "y13old remember rc"
kl note --thread "yeni sentetik konu" >/dev/null 2>&1 || bad "y13old note --thread rc"
same "Y13 precedence: the old Konular.md is byte for byte untouched" "$W/out/y13old.before" "$V/Konular.md"
expect "Y13 precedence: the thread line landed in Açık Konular.md" 1 "$(cnt 'yeni sentetik konu' "$V/Açık Konular.md")"
# Control: the same file WITHOUT the block is not a threads file; the old resolution seeds Konular.md.
V=$W/y13c; mkv "$V" tr tr; use "$V"
printf '# Açık işler\nserbest metin\n' > "$V/Açık Konular.md"
kl init --no-prompt >/dev/null 2>&1 || bad "y13c init rc"
expect "Y13 control: no block, old behaviour seeds Konular.md" yes "$([ -f "$V/Konular.md" ] && echo yes || echo no)"
# Control: markers that are not on a line of their own do not make a block.
V=$W/y13d; mkv "$V" tr tr; use "$V"
printf '# Açık işler\nmetin <!-- konular:start --> ### Aktif konular <!-- konular:end -->\n' > "$V/Açık Konular.md"
kl init --no-prompt >/dev/null 2>&1 || bad "y13d init rc"
expect "Y13 control: inline markers are no block, Konular.md is seeded" yes "$([ -f "$V/Konular.md" ] && echo yes || echo no)"
# Control: the usual knotlog:threads block in Konular.md keeps working, no Açık file involved.
V=$W/y13e; mkv "$V" tr tr; use "$V"
kl init --no-prompt >/dev/null 2>&1 || bad "y13e init rc"
printf '%s\n' '2026-06-15T10:00 | PostToolUse | Edit | notes/a.md' >> "$V/.knotlog/activity.log"
kl remember >/dev/null 2>&1 || bad "y13e remember rc"
expect "Y13 control: no Açık Konular.md, Konular.md keeps its single knotlog:threads block" "1 no" \
  "$(cnt 'knotlog:threads:start' "$V/Konular.md") $([ -f "$V/Açık Konular.md" ] && echo yes || echo no)"

# Y13 block-only: the context reads ONLY the lines inside a valid root threads
# block; headings, text and a pin outside it never enter, in `context` or in either
# --bridge text. The file itself is never written by it.
V=$W/y13blk; mkv "$V" tr tr; use "$V"
printf '# DISBASLIK-ON-7Q\ndis metin DISMETIN-ON-7Q\n<!-- knotlog:pin:start -->\n- DISPIN-7Q\n<!-- knotlog:pin:end -->\n<!-- konular:start -->\n### Aktif konular\n- ICKONU-7Q\n### Kapanmış konular\n<!-- konular:end -->\n## DISBASLIK-ARKA-7Q\ndis metin DISMETIN-ARKA-7Q\n' > "$V/Açık Konular.md"
cp "$V/Açık Konular.md" "$W/out/y13blk.before"
kl init --no-prompt >/dev/null 2>&1 || bad "y13blk init rc"
kl context > "$W/out/y13blk-ctx.txt" 2>&1 || bad "y13blk context rc"
expect "Y13 block-only: the block lines are in the context once" "1 1 1" \
  "$(cntx '- ICKONU-7Q' "$W/out/y13blk-ctx.txt") $(cntx '### Aktif konular' "$W/out/y13blk-ctx.txt") $(cntx '### Kapanmış konular' "$W/out/y13blk-ctx.txt")"
expect "Y13 block-only: no outside heading, text or pin, no marker line" "0" \
  "$(sum "$(cnt 'DISBASLIK' "$W/out/y13blk-ctx.txt")" "$(cnt 'DISMETIN' "$W/out/y13blk-ctx.txt")" "$(cnt 'DISPIN' "$W/out/y13blk-ctx.txt")" "$(cnt 'konular:start' "$W/out/y13blk-ctx.txt")" "$(cnt 'konular:end' "$W/out/y13blk-ctx.txt")")"
kl context --bridge >/dev/null 2>&1 || bad "y13blk bridge rc"
kl context --bridge >/dev/null 2>&1 || bad "y13blk bridge rc (2nd)"
expect "Y13 block-only bridge: the block is written into neither AGENTS.md nor CLAUDE.md" "0 0" \
  "$(cnt 'ICKONU-7Q' "$V/AGENTS.md") $(cnt 'ICKONU-7Q' "$V/CLAUDE.md")"
expect "Y13 block-only bridge: no outside text or pin in either file" "0 0" \
  "$(sum "$(cnt 'DISBASLIK' "$V/AGENTS.md")" "$(cnt 'DISMETIN' "$V/AGENTS.md")" "$(cnt 'DISPIN' "$V/AGENTS.md")") $(sum "$(cnt 'DISBASLIK' "$V/CLAUDE.md")" "$(cnt 'DISMETIN' "$V/CLAUDE.md")" "$(cnt 'DISPIN' "$V/CLAUDE.md")")"
expect "Y13 block-only bridge: one context block in each file" "1 1" \
  "$(cnt 'knotlog:context:start' "$V/AGENTS.md") $(cnt 'knotlog:context:start' "$V/CLAUDE.md")"
same "Y13 block-only: Açık Konular.md untouched by init, context and bridge" "$W/out/y13blk.before" "$V/Açık Konular.md"
# A pin INSIDE the block is still the pinned block and shows once.
V=$W/y13pin; mkv "$V" tr tr; use "$V"
printf '# DISBASLIK-7Q\n<!-- konular:start -->\n<!-- knotlog:pin:start -->\n- ICPIN-7Q\n<!-- knotlog:pin:end -->\n### Aktif konular\n- ICKONU-7Q\n<!-- konular:end -->\n' > "$V/Açık Konular.md"
kl init --no-prompt >/dev/null 2>&1 || bad "y13pin init rc"
kl context > "$W/out/y13pin-ctx.txt" 2>&1 || bad "y13pin context rc"
expect "Y13 block-only: a pin inside the block shows once, the outside heading does not" "1 1 0" \
  "$(cntx '- ICPIN-7Q' "$W/out/y13pin-ctx.txt") $(cntx '- ICKONU-7Q' "$W/out/y13pin-ctx.txt") $(cnt 'DISBASLIK' "$W/out/y13pin-ctx.txt")"
# Control: a standalone Konular.md (no root block file) is read whole, in context and in both bridge texts, as before.
V=$W/y13std; mkv "$V" tr tr; use "$V"
printf 'ESKIDIS-ON-7Q\n<!-- knotlog:threads:start -->\n### Aktif konular\n- ESKIKONU-7Q\n### Kapanmış konular\n<!-- knotlog:threads:end -->\nESKIDIS-ARKA-7Q\n' > "$V/Konular.md"
kl init --no-prompt >/dev/null 2>&1 || bad "y13std init rc"
kl context > "$W/out/y13std-ctx.txt" 2>&1 || bad "y13std context rc"
expect "Y13 control: standalone Konular.md is read whole" "1 1 1" \
  "$(cntx 'ESKIDIS-ON-7Q' "$W/out/y13std-ctx.txt") $(cntx '- ESKIKONU-7Q' "$W/out/y13std-ctx.txt") $(cntx 'ESKIDIS-ARKA-7Q' "$W/out/y13std-ctx.txt")"
kl context --bridge >/dev/null 2>&1 || bad "y13std bridge rc"
expect "Y13 control: standalone Konular.md still rides both bridge texts" "1 1 1 1" \
  "$(cnt 'ESKIDIS-ON-7Q' "$V/AGENTS.md") $(cnt 'ESKIDIS-ON-7Q' "$V/CLAUDE.md") $(cnt 'ESKIDIS-ARKA-7Q' "$V/AGENTS.md") $(cnt 'ESKIDIS-ARKA-7Q' "$V/CLAUDE.md")"

# Y1 bridge, both files: with a rules and a facts block in CLAUDE.md, neither bridge
# text repeats them -- not from the block, and not from a rules/facts FILE next to it.
V=$W/y1both; mkv "$V" tr tr; use "$V"
printf '# Proje\n\n%s\n\n%s\n' "$RULES_BLK" "$FACTS_BLK" > "$V/CLAUDE.md"
printf '## DOSYAKURAL-7Q\n- dosya kural satiri\n' > "$V/Kurallar.md"
printf -- '- Karar: DOSYAOLGU-7Q\n' > "$V/Temeller.md"
kl init --no-prompt >/dev/null 2>&1 || bad "y1both init rc"
kl context --bridge >/dev/null 2>&1 || bad "y1both bridge rc"
kl context --bridge >/dev/null 2>&1 || bad "y1both bridge rc (2nd)"
expect "Y1 both: AGENTS.md has no block line and no rules/facts file line" "0 0 0 0" \
  "$(cnt 'Blokta Kural Bir' "$V/AGENTS.md") $(cnt 'blok olgusu' "$V/AGENTS.md") $(cnt 'DOSYAKURAL-7Q' "$V/AGENTS.md") $(cnt 'DOSYAOLGU-7Q' "$V/AGENTS.md")"
expect "Y1 both: CLAUDE.md has each block line once (its own block), no file line" "1 1 1 0 0" \
  "$(cnt 'Blokta Kural Bir' "$V/CLAUDE.md") $(cnt 'blok olgusu bir' "$V/CLAUDE.md") $(cnt 'blok olgusu iki' "$V/CLAUDE.md") $(cnt 'DOSYAKURAL-7Q' "$V/CLAUDE.md") $(cnt 'DOSYAOLGU-7Q' "$V/CLAUDE.md")"
expect "Y1 both: one context block in each file" "1 1" \
  "$(cnt 'knotlog:context:start' "$V/AGENTS.md") $(cnt 'knotlog:context:start' "$V/CLAUDE.md")"
# Control: without blocks the bridge text of AGENTS.md and CLAUDE.md still carries the files' headings/lines.
V=$W/y1nob; mkv "$V" tr tr; use "$V"
printf '# Proje\n' > "$V/CLAUDE.md"
printf '## DOSYAKURAL-7Q\n- dosya kural satiri\n' > "$V/Kurallar.md"
kl init --no-prompt >/dev/null 2>&1 || bad "y1nob init rc"
kl context --bridge >/dev/null 2>&1 || bad "y1nob bridge rc"
expect "Y1 control: without blocks the rules file heading rides both bridge texts" "1 1" \
  "$(cnt 'DOSYAKURAL-7Q' "$V/AGENTS.md") $(cnt 'DOSYAKURAL-7Q' "$V/CLAUDE.md")"

# Y7: Turkish facts file is Temeller.md, template and key agree; the old name still resolves.
expect "Y7 i18n tr facts_file" Temeller.md "$(i18n tr facts_file)"
expect "Y7 template title and heading" "title: Temeller|# Temeller" \
  "$(sed -n 's/^title: Temeller$/title: Temeller/p' "$ROOT/templates/tr/facts.md" | head -n 1)|$(sed -n 's/^# Temeller$/# Temeller/p' "$ROOT/templates/tr/facts.md" | head -n 1)"
expect "Y7 template no longer says Gerçekler" 0 "$(cnt 'Gerçekler' "$ROOT/templates/tr/facts.md")"
V=$W/y7; mkv "$V" tr tr; use "$V"
kl init --no-prompt >/dev/null 2>&1 || bad "y7 init rc"
same "Y7 seed is the template" "$ROOT/templates/tr/facts.md" "$V/Temeller.md"
expect "Y7 no Gerçekler.md" no "$([ -f "$V/Gerçekler.md" ] && echo yes || echo no)"
V=$W/y7old; mkv "$V" tr tr; use "$V"
printf '# Gerçekler\n- Karar: eski dosya\n' > "$V/Gerçekler.md"
kl init --no-prompt >/dev/null 2>&1 || bad "y7old init rc"
expect "Y7 an old Gerçekler.md is kept, no Temeller.md beside it" "yes no" \
  "$([ -f "$V/Gerçekler.md" ] && echo yes || echo no) $([ -f "$V/Temeller.md" ] && echo yes || echo no)"

# ---------------------------------------------------------------- Y3
# Hand-kept Son-Oturum.md: newest block first, so the FIRST heading is the live one.
mkmem() { # DIR: tr vault with the five memory files; Kurallar edited so it counts as adopted
  mkv "$1" tr tr; hand "$1"; use "$1"
  printf '# Kurallar\n- sentetik kural\n' > "$1/Kurallar.md"
  printf 'cekirdek\n' > "$1/Çekirdek.md"
  printf 'gunluk\n' > "$1/Günlük.md"
  printf 'konular\n' > "$1/Konular.md"
}
DEAD='`Olmayan Klasor/yok.md`'
V=$W/y3a; mkmem "$V"
printf '## 2026-09-02\n\nyeni blok\n\n## 2026-09-01\n\neski blok %s\n' "$DEAD" > "$V/Son-Oturum.md"
doctor y3a
expect "Y3 dead path in an OLD (lower) block is history" 0 "$(rows "$W/out/y3a.txt" "$(i18n tr doc_paths)")"
printf '## 2026-09-02\n\nyeni blok %s\n\n## 2026-09-01\n\neski blok\n' "$DEAD" > "$V/Son-Oturum.md"
doctor y3b
expect "Y3 dead path in the FIRST block warns" 1 "$([ "$(rows "$W/out/y3b.txt" "$(i18n tr doc_paths)")" -gt 0 ] && echo 1 || echo 0)"
# The first heading rules a Son-Oturum.md whatever its format: card headings and
# a knotlog:start block do not bring back the newest-at-bottom rule.
V=$W/y3c; mkmem "$V"
printf '## 2026-09-02 10:00 · claude · bbbbbbbb\n\nyeni kart\n\n## 2026-09-01 10:00 · claude · aaaaaaaa\n\neski kart %s\n' "$DEAD" > "$V/Son-Oturum.md"
doctor y3c
expect "Y3 card-format Son-Oturum.md: dead path in the lower (old) card is history" 0 "$(rows "$W/out/y3c.txt" "$(i18n tr doc_paths)")"
printf '## 2026-09-02 10:00 · claude · bbbbbbbb\n\nyeni kart %s\n\n## 2026-09-01 10:00 · claude · aaaaaaaa\n\neski kart\n' "$DEAD" > "$V/Son-Oturum.md"
doctor y3d
expect "Y3 card-format Son-Oturum.md: dead path in the FIRST card warns" 1 "$([ "$(rows "$W/out/y3d.txt" "$(i18n tr doc_paths)")" -gt 0 ] && echo 1 || echo 0)"
printf '# Oturum\n<!-- knotlog:start -->\n- ozet\n<!-- knotlog:end -->\n\n## 2026-09-02\n\nyeni blok\n\n## 2026-09-01\n\neski blok %s\n' "$DEAD" > "$V/Son-Oturum.md"
doctor y3e
expect "Y3 Son-Oturum.md with a knotlog:start block: the first heading still decides (old block silent)" 0 "$(rows "$W/out/y3e.txt" "$(i18n tr doc_paths)")"
# Control: the English Last-Session.md keeps the last-heading rule (cards appended at the bottom).
V=$W/y3f; mkv "$V" en en; use "$V"
printf '# Rules\n- r\n' > "$V/Rules.md"; printf 'core\n' > "$V/Core.md"; printf 'journal\n' > "$V/Journal.md"; printf 'threads\n' > "$V/Threads.md"
printf '## 2026-09-01 10:00 · claude · aaaaaaaa\n\nold card %s\n\n## 2026-09-02 10:00 · claude · bbbbbbbb\n\nnew card\n' "$DEAD" > "$V/Last-Session.md"
doctor y3f
expect "Y3 control: Last-Session.md keeps newest-at-bottom (old card silent)" 0 "$(rows "$W/out/y3f.txt" "$(i18n en doc_paths)")"
printf '## 2026-09-01 10:00 · claude · aaaaaaaa\n\nold card\n\n## 2026-09-02 10:00 · claude · bbbbbbbb\n\nnew card %s\n' "$DEAD" > "$V/Last-Session.md"
doctor y3g
expect "Y3 control: Last-Session.md keeps newest-at-bottom (last card warns)" 1 "$([ "$(rows "$W/out/y3g.txt" "$(i18n en doc_paths)")" -gt 0 ] && echo 1 || echo 0)"

# ---------------------------------------------------------------- Y4 / Y9
V=$W/y4; mkv "$V" en en; use "$V"
{
  printf '%s\n' '2026-06-15T10:00 | PostToolUse | Edit | notes/a.md'
  printf '%s\n' '2026-06-15T10:01 | PostToolUse | Edit | /home/outsider/x/secret.txt'
  printf '%s\n' '2026-06-15T10:02 | PostToolUse | Edit | C:\Users\outsider\x.txt'
  printf '%s\n' '2026-06-15T10:03 | PostToolUse | Edit | D:/work/outsider/y.txt'
  printf '%s\n' '2026-06-15T10:04 | PostToolUse | Edit | notes/a.md'
  printf '%s\n' '2026-06-15T10:05 | PostToolUse | Read | notes/readonly.md'
  printf '%s\n' '2026-06-15T10:06 | PostToolUse | Edit | notes/b.md'
} > "$V/.knotlog/activity.log"
KNOTLOG_CTX_MAX=20000 sh "$KL" context </dev/null > "$W/out/y4.txt" 2>&1 || bad "y4 context rc"
expect "Y4 no outside Linux or Windows path in the context" 0 "$(cnt outsider "$W/out/y4.txt")"
expect "Y9 window dedupe: the older row of a repeated path is gone" 0 "$(cnt '10:00 | PostToolUse | Edit | notes/a.md' "$W/out/y4.txt")"
expect "Y9 window dedupe: the newest row stays" 1 "$(cnt '10:04 | PostToolUse | Edit | notes/a.md' "$W/out/y4.txt")"
expect "Y9 the other in-vault rows stay" "1 1" \
  "$(cnt '10:05 | PostToolUse | Read | notes/readonly.md' "$W/out/y4.txt") $(cnt '10:06 | PostToolUse | Edit | notes/b.md' "$W/out/y4.txt")"
expect "Y9 table: the repeated path has one row with its count" 1 "$(cntx "notes/a.md${TAB}2${TAB}Edit" "$W/out/y4.txt")"
expect "Y9 table: a path that was only Read is not in the table" 0 "$(grep -c "^notes/readonly.md${TAB}" "$W/out/y4.txt" || true)"
V=$W/y9; mkv "$V" en en; use "$V"
{
  i=1
  while [ "$i" -le 20 ]; do
    printf '2026-06-15T11:%02d | PostToolUse | Edit | notes/p%02d.md\n' "$i" "$i"
    i=$((i + 1))
  done
  printf '%s\n' '2026-06-15T12:00 | PostToolUse | Read | notes/r1.md' '2026-06-15T12:01 | PostToolUse | Read | notes/r2.md'
} > "$V/.knotlog/activity.log"
KNOTLOG_CTX_MAX=20000 sh "$KL" context </dev/null > "$W/out/y9.txt" 2>&1 || bad "y9 context rc"
expect "Y9 table: at most 15 in-vault paths, Read left out" 15 "$(grep -c -E "${TAB}[0-9]+${TAB}Edit\$" "$W/out/y9.txt" || true)"
expect "Y9 table: the newest path made it, the oldest did not" "1 0" \
  "$(cntx "notes/p20.md${TAB}1${TAB}Edit" "$W/out/y9.txt") $(cntx "notes/p01.md${TAB}1${TAB}Edit" "$W/out/y9.txt")"
expect "Y9 table: no Read row" 0 "$(grep -c -E "${TAB}[0-9]+${TAB}Read\$" "$W/out/y9.txt" || true)"

# ---------------------------------------------------------------- Y6
V=$W/y6; mkv "$V" tr tr; use "$V"
{
  printf '%s\n' '2026-06-15T10:00 | PostToolUse | Edit | notes/ok.md'
  printf '%s\n' '2026-06-15T10:01 | PostToolUse | Edit | /home/outsider/gizli/plan.md'
  printf '%s\n' '2026-06-15T10:02 | PostToolUse | Edit | Kişisel İşler/gunluk-ornek.md'
  printf '%s\n' '2026-06-15T10:03 | PostToolUse | Edit | C:\Users\outsider\a.md'
  # The private folder, spelled every way it can appear: with the emoji prefix,
  # nested, behind the vault's own absolute path, repeated, and as a deeper path.
  printf '%s\n' '2026-06-15T10:04 | PostToolUse | Edit | 🏠 Kişisel İşler/ev-ornek.md'
  printf '%s\n' '2026-06-15T10:05 | PostToolUse | Edit | proje/🏠 Kişisel İşler/alt/derin-ornek.md'
  printf '%s\n' "2026-06-15T10:06 | PostToolUse | Edit | $V/Kişisel İşler/mutlak-ornek.md"
  printf '%s\n' '2026-06-15T10:07 | PostToolUse | Edit | Kişisel İşler/gunluk-ornek.md'
  # Ordinary notes that only look alike: whole path components decide.
  printf '%s\n' '2026-06-15T10:08 | PostToolUse | Edit | Kişisel İşler Notları/sade-bir.md'
  printf '%s\n' '2026-06-15T10:09 | PostToolUse | Edit | Eski Kişisel İşler/sade-iki.md'
  printf '%s\n' '2026-06-15T10:10 | PostToolUse | Edit | Kişisel İşlerim/sade-uc.md'
  printf '%s\n' '2026-06-15T10:11 | PostToolUse | Edit | notes/Kişisel İşler.md'
  printf '%s\n' '2026-06-15T10:12 | PostToolUse | Edit | Kişisel/sade-bes.md'
  printf '%s\n' '2026-06-15T10:13 | PostToolUse | Edit | 2024 Kişisel İşler/sade-alti.md'
} > "$V/.knotlog/activity.log"
MASK=$(i18n tr digest_masked)
expect "Y6 translation key exists in every language" "6" \
  "$(for l in en es ja pt-br tr zh-cn; do [ -n "$(i18n "$l" digest_masked)" ] && echo x; done | wc -l | tr -d ' ')"
kl digest --date 2026-06-15 --dry-run > "$W/out/y6-digest.txt" 2>&1 || bad "y6 digest rc"
PRIVNAMES='outsider gizli gunluk-ornek ev-ornek derin-ornek mutlak-ornek'
leaks() { # file: lines naming an outside or private path
  _l=0
  for _n in $PRIVNAMES; do _l=$((_l + $(cnt "$_n" "$1"))); done
  echo "$_l"
}
expect "Y6 digest: nothing outside the vault, nothing private (plain, emoji, nested, absolute)" 0 "$(leaks "$W/out/y6-digest.txt")"
expect "Y6 digest: the seven outside/private paths are one masked row" 1 "$(cntx "- $MASK (7)" "$W/out/y6-digest.txt")"
expect "Y6 digest: the in-vault path is listed" 1 "$(cntx '- notes/ok.md (1)' "$W/out/y6-digest.txt")"
expect "Y6 digest: look-alike names are NOT swallowed (component match only)" "1 1 1 1 1 1" \
  "$(cntx '- Kişisel İşler Notları/sade-bir.md (1)' "$W/out/y6-digest.txt") $(cntx '- Eski Kişisel İşler/sade-iki.md (1)' "$W/out/y6-digest.txt") $(cntx '- Kişisel İşlerim/sade-uc.md (1)' "$W/out/y6-digest.txt") $(cntx '- notes/Kişisel İşler.md (1)' "$W/out/y6-digest.txt") $(cntx '- Kişisel/sade-bes.md (1)' "$W/out/y6-digest.txt") $(cntx '- 2024 Kişisel İşler/sade-alti.md (1)' "$W/out/y6-digest.txt")"
kl remember --dry-run > "$W/out/y6-summary.txt" 2>&1 || bad "y6 remember dry-run rc"
expect "Y6 session summary (dry run): masked too, look-alikes kept" "0 1 1" \
  "$(leaks "$W/out/y6-summary.txt") $(cnt "$MASK" "$W/out/y6-summary.txt") $(cnt 'Kişisel İşler Notları/sade-bir.md' "$W/out/y6-summary.txt")"
kl remember >/dev/null 2>&1 || bad "y6 remember rc"
DAY=$(date +%Y-%m-%d)
NOTE=$(ls "$V"/*/"$DAY.md" 2>/dev/null | head -n 1 || true)
expect "Y6 the session note exists" yes "$([ -n "$NOTE" ] && [ -f "$NOTE" ] && echo yes || echo no)"
if [ -n "$NOTE" ]; then
  expect "Y6 the session note is masked, look-alikes kept" "0 1" \
    "$(leaks "$NOTE") $(cnt 'Eski Kişisel İşler/sade-iki.md' "$NOTE")"
  # Repeat: a second remember with nothing new leaves the note as it is.
  cp "$NOTE" "$W/out/y6-note.before"
  kl remember >/dev/null 2>&1 || bad "y6 remember rc (2nd)"
  same "Y6 repeat: a second remember does not change the session note" "$W/out/y6-note.before" "$NOTE"
fi
expect "Y6 no outside or private path in any file remember wrote" 0 \
  "$(grep -rl -F -e outsider -e gunluk-ornek -e ev-ornek -e derin-ornek -e mutlak-ornek "$V" --include='*.md' --exclude-dir=.knotlog 2>/dev/null | wc -l | tr -d ' ')"

# ---------------------------------------------------------------- Y5
HAND='## 2026-09-02

en yeni elle yazilmis blok

## 2026-09-01

eski blok
'
V=$W/y5; mkv "$V" tr tr; hand "$V"; use "$V"
printf '%s' "$HAND" > "$V/Son-Oturum.md"
cp "$V/Son-Oturum.md" "$W/out/y5.before"
printf '%s\n' '2026-06-15T10:00 | PostToolUse | Edit | notes/a.md' >> "$V/.knotlog/activity.log"
kl remember >/dev/null 2>&1 || bad "y5 remember rc"
same "Y5 hand-kept Son-Oturum.md is byte for byte untouched" "$W/out/y5.before" "$V/Son-Oturum.md"
expect "Y5 no root Last-Session.md appears" no "$([ -f "$V/Last-Session.md" ] && echo yes || echo no)"
NOTE=$(ls "$V"/*/"$(date +%Y-%m-%d).md" 2>/dev/null | head -n 1 || true)
expect "Y5+ the day's session note is still written" yes "$([ -n "$NOTE" ] && [ -f "$NOTE" ] && echo yes || echo no)"
expect "Y5+ the watermark still moves" yes "$([ -s "$V/.knotlog/remembered" ] && echo yes || echo no)"
# Whatever the content format, an existing Son-Oturum.md is never written:
# card headings, a knotlog:start block, free text without any heading, an
# empty file, CRLF, no trailing newline.
y5fmt() { # NAME CONTENT: a tr vault whose Son-Oturum.md holds CONTENT; two remembers; unchanged?
  V=$W/$1; mkv "$V" tr tr; hand "$V"; use "$V"
  printf '%s' "$2" > "$V/Son-Oturum.md"
  cp "$V/Son-Oturum.md" "$W/out/$1.before"
  printf '%s\n' '2026-06-15T10:00 | PostToolUse | Edit | notes/a.md' >> "$V/.knotlog/activity.log"
  kl remember >/dev/null 2>&1 || bad "$1 remember rc"
  printf '%s\n' '2026-06-15T10:30 | PostToolUse | Edit | notes/b.md' >> "$V/.knotlog/activity.log"
  kl remember >/dev/null 2>&1 || bad "$1 remember rc (2nd)"
  same "Y5 $1: Son-Oturum.md unchanged after two remembers" "$W/out/$1.before" "$V/Son-Oturum.md"
  expect "Y5 $1: no Last-Session.md appears, the watermark still moves" "no yes" \
    "$([ -f "$V/Last-Session.md" ] && echo yes || echo no) $([ -s "$V/.knotlog/remembered" ] && echo yes || echo no)"
}
y5fmt y5card "## 2026-09-01 10:00 · claude · aaaaaaaa

eski kart
"
y5fmt y5blk "<!-- knotlog:start -->
- eski ozet
<!-- knotlog:end -->

## 2026-09-01

eski blok
"
y5fmt y5flat "heading yok, sadece serbest metin
ikinci satir"
y5fmt y5empty ""
y5fmt y5crlf "## 2026-09-01$(printf '\r')
$(printf '\r')
eski blok$(printf '\r')
"
# The check is the file NAME, so a Son-Oturum.md in the companion folder counts too.
V=$W/y5comp; mkv "$V" tr tr; hand "$V"; use "$V"
CD=$(awk -F"$TAB" '$1 == "companion" { print $2; exit }' "$ROOT/layout/tr.txt")
mkdir -p "$V/$CD"
printf '## 2026-09-01 10:00 · claude · aaaaaaaa\n\nkart\n' > "$V/$CD/Son-Oturum.md"
cp "$V/$CD/Son-Oturum.md" "$W/out/y5comp.before"
printf '%s\n' '2026-06-15T10:00 | PostToolUse | Edit | notes/a.md' >> "$V/.knotlog/activity.log"
kl remember >/dev/null 2>&1 || bad "y5comp remember rc"
same "Y5 the companion-folder Son-Oturum.md is untouched too" "$W/out/y5comp.before" "$V/$CD/Son-Oturum.md"
expect "Y5 and no second Son-Oturum.md is made at the root" no "$([ -f "$V/Son-Oturum.md" ] && echo yes || echo no)"
# Contract: with no session file at all, remember does not create Son-Oturum.md
# either (not at the root, not in the companion folder), twice over; the day's
# note and the watermark still happen.
V=$W/y5new; mkv "$V" tr tr; hand "$V"; use "$V"
CDN=$(awk -F"$TAB" '$1 == "companion" { print $2; exit }' "$ROOT/layout/tr.txt")
printf '%s\n' '2026-06-15T10:00 | PostToolUse | Edit | notes/a.md' >> "$V/.knotlog/activity.log"
kl remember >/dev/null 2>&1 || bad "y5new remember rc"
printf '%s\n' '2026-06-15T10:30 | PostToolUse | Edit | notes/b.md' >> "$V/.knotlog/activity.log"
kl remember >/dev/null 2>&1 || bad "y5new remember rc (2nd)"
expect "Y5 a missing Son-Oturum.md is never created (root, companion folder, Last-Session.md)" "no no no" \
  "$([ -f "$V/Son-Oturum.md" ] && echo yes || echo no) $([ -f "$V/$CDN/Son-Oturum.md" ] && echo yes || echo no) $([ -f "$V/Last-Session.md" ] && echo yes || echo no)"
expect "Y5 missing file: the watermark still moves" yes "$([ -s "$V/.knotlog/remembered" ] && echo yes || echo no)"
# A session file that is not named Son-Oturum.md is not covered.
V=$W/y5e; mkv "$V" en en; use "$V"
printf '## 2026-09-02\n\nhand text\n' > "$V/Last-Session.md"
printf '%s\n' '2026-06-15T10:00 | PostToolUse | Edit | notes/a.md' >> "$V/.knotlog/activity.log"
kl remember >/dev/null 2>&1 || bad "y5e remember rc"
expect "Y5 other session files are unaffected: Last-Session.md gets the block" 1 "$(cnt 'knotlog:start' "$V/Last-Session.md")"

# ---------------------------------------------------------------- Y8
threads_fixture() { # FILE
  {
    printf '<!-- knotlog:threads:start -->\n### Aktif konular\n- acik\n### Kapanmış konular\n'
    i=1
    while [ "$i" -le 5 ]; do printf -- '- eski %s\n' "$i"; i=$((i + 1)); done
    printf '<!-- knotlog:threads:end -->\n'
  } > "$1"
}
V=$W/y8; mkv "$V" tr tr; hand "$V"; use "$V"
kl init --no-prompt >/dev/null 2>&1 || bad "y8 init rc"
{
  i=1
  while [ "$i" -le 8 ]; do printf '## 2026-08-%02d\n\nblok %s\n\n' "$i" "$i"; i=$((i + 1)); done
} > "$V/Son-Oturum.md"
threads_fixture "$V/Konular.md"
cp "$V/Son-Oturum.md" "$W/out/y8.before"
kl compact --keep 2 --apply >"$W/out/y8.txt" 2>&1 || bad "y8 compact rc"
same "Y8 compact leaves Son-Oturum.md alone" "$W/out/y8.before" "$V/Son-Oturum.md"
expect "Y8 no session archive is made" 0 "$(find "$V" -name 'Son-Oturum-Arsivi.md' | wc -l | tr -d ' ')"
expect "Y8 the threads compaction still runs (2 closed entries kept)" "2 1" \
  "$(grep -c -E '^- eski [0-9]+$' "$V/Konular.md" || true) $(find "$V" -name 'Konular-Arsivi.md' | wc -l | tr -d ' ')"
# Repeat, and the other formats: card headings (more blocks than --keep), dry run, a second apply.
kl compact --keep 2 --apply >"$W/out/y8b.txt" 2>&1 || bad "y8 compact rc (2nd)"
same "Y8 a second compact leaves Son-Oturum.md alone too" "$W/out/y8.before" "$V/Son-Oturum.md"
{
  i=1
  while [ "$i" -le 8 ]; do printf '## 2026-08-%02d 10:00 · claude · aaaaaa%02d\n\nkart %s\n\n' "$i" "$i" "$i"; i=$((i + 1)); done
} > "$V/Son-Oturum.md"
cp "$V/Son-Oturum.md" "$W/out/y8c.before"
kl compact --keep 2 >"$W/out/y8c-dry.txt" 2>&1 || bad "y8 compact dry rc"
kl compact --keep 2 --apply >"$W/out/y8c.txt" 2>&1 || bad "y8 compact rc (cards)"
same "Y8 card-format Son-Oturum.md is not compacted either (dry run and apply)" "$W/out/y8c.before" "$V/Son-Oturum.md"
expect "Y8 neither run mentions the session file or makes a session archive" "0 0" \
  "$(sum "$(cnt 'Son-Oturum.md' "$W/out/y8c-dry.txt")" "$(cnt 'Son-Oturum.md' "$W/out/y8c.txt")") $(find "$V" -name 'Son-Oturum-Arsivi.md' | wc -l | tr -d ' ')"
# Control: an English Last-Session.md is still compacted as before.
V=$W/y8e; mkv "$V" en en; use "$V"
kl init --no-prompt >/dev/null 2>&1 || bad "y8e init rc"
{
  i=1
  while [ "$i" -le 8 ]; do printf '## 2026-08-%02d\n\nblock %s\n\n' "$i" "$i"; i=$((i + 1)); done
} > "$V/Last-Session.md"
threads_fixture "$V/Threads.md"
kl compact --keep 2 --apply >/dev/null 2>&1 || bad "y8e compact rc"
expect "Y8 control: Last-Session.md keeps its newest 2 blocks" 2 "$(grep -c '^## ' "$V/Last-Session.md" || true)"

# ---------------------------------------------------------------- Y10
expect "Y10 tr card template: status draft" 1 "$(cntx 'status: draft' "$ROOT/templates/tr/card.md")"
expect "Y10 tr card template: the state comment uses status and explains draft" "1 1" \
  "$(cntx '<!-- status: draft | ready | running | review | done | stuck -->' "$ROOT/templates/tr/card.md") $(grep -c -E '^<!-- draft: ' "$ROOT/templates/tr/card.md" || true)"
V=$W/y10; mkv "$V" tr tr; use "$V"
PD=$(awk -F"$TAB" '$1 == "projects" { print $2; exit }' "$ROOT/layout/tr.txt")
mkdir -p "$V/$PD/Ornek"
kl card ilk-is --project Ornek >/dev/null 2>&1 || bad "y10 card rc"
CARD=$(find "$V/$PD/Ornek" -name '001-ilk-is.md' | head -n 1)
expect "Y10 a new Turkish card is a draft" "1 1" \
  "$(cntx 'status: draft' "$CARD") $(grep -c -E '^<!-- draft: ' "$CARD" || true)"
kl board --project Ornek > "$W/out/y10-board.txt" 2>&1 || bad "y10 board rc"
expect "Y10 the board reads it as draft" 1 "$(grep -c -E '001-ilk-is +draft' "$W/out/y10-board.txt" || true)"

printf 'vault-rehearsal: pass=%s fail=%s work=%s\n' "$PASS" "$FAILS" "$W"
[ "$FAILS" -eq 0 ] || exit 1
exit 0
