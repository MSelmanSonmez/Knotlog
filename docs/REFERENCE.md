# Knotlog reference

The full manual: install internals, every command, each agent adapter, the vault layout, search, and the honest limits. New here? Start with the [README](../README.md).

## Install

One line, no checkout (macOS/Linux; needs `curl`, or `wget` as a fallback):

```bash
curl -fsSL https://raw.githubusercontent.com/MSelmanSonmez/Knotlog/main/install.sh | sh
```

The script downloads the release tarball, checks it against a version anchor before unpacking anything (a text match that the archive holds the expected script, not a signature), and hands over to `knotlog install`. Note: the `main`-branch copy of `install.sh` is the development channel — it tracks the tip of `main` rather than a frozen release tag.

Or start from a local checkout — `install` itself is deliberately **not** a bootstrap downloader:

```bash
git clone https://github.com/MSelmanSonmez/Knotlog.git && cd Knotlog
./knotlog install
```

On a real interactive terminal, setup advances one clear screen at a time through this localized five-step flow:

1. **Language** — the first interaction is the `Language / Dil (<codes>):` question, listing every shipped language (`en/tr/es/pt-br/ja/zh-cn`); Enter selects English, and the answer is folded like `--lang` (`PT_BR` means `pt-br`).
2. **Vault location** — choose the parent directory, with your home directory shown as the default. Enter accepts it. Literal `~` and `~/…` expand to your home directory; relative input is resolved from the directory where `install` started.
3. **Identity** — provide the required user name, then optionally a companion name; Enter skips it. (The vault-purpose question was removed; `--purpose` still sets it.)
4. **Style** — three short menus: tone preset (`varsayilan` by default; `kaomoji` is a flair, so it is not listed, though `--tone kaomoji` still works), flair (`none` by default) and folder names (emoji or plain). Enter on each keeps today's defaults. Each menu is skipped when its flag is given (`--tone`, `--flair`, `--plain`); the page disappears (and the counter shrinks) when all three are, and in `--no-prompt` runs. The counter reads `[n/5]` when the language is a numbered page (`--lang` given, or the plain-text prompt) and `[n/4]` after the arrow-key language menu, which is step 1 but carries no counter of its own.
5. **Install** — Knotlog creates or reuses the vault, wires the integrations, and prints a compact status summary plus one `knotlog doctor` next action.

Supplying a positional parent path skips the location question. `--lang`, `--user`, `--companion`, and `--purpose` likewise skip their corresponding questions. For automation and other non-interactive use, pass the required values explicitly:

```bash
./knotlog install "$HOME" --no-prompt --user "Ada" --companion "Kuz" --lang en
```

Without a positional path, **interactive** setup defaults to `$HOME`; non-interactive/`--no-prompt` setup preserves the original current-directory default. The vault folder is always named `<user>'s Knotlog`, independent of language. `install` also accepts `--plain` and `--git`; `--no-link` skips symlink creation for wrappers such as `install.ps1`; `--force` allows replacing an existing symlink (see below). New Turkish and English installs use the localized number-free layouts; `--plain` selects the ASCII layout, while an existing vault's layout is never renamed or migrated.

**Agent wiring and icon.** A successful install copies `adapters/claude-code.json` byte-for-byte to `<vault>/.claude/settings.json`, installs the omp hook at `<vault>/.omp/hooks/pre/knotlog.ts`, and brands the vault with a folder icon derived from `icon/Knotlog.png`/`icon/Knotlog.ico`: KDE's `.directory` metadata on Linux, and `desktop.ini` on Windows, given the hidden/system attributes it needs — Explorer only honors a folder's `desktop.ini` when the folder itself carries the System attribute. Identical files are left untouched on reinstall. The omp hook and icon are tool-owned and refresh from the checkout when they differ. Claude settings are user-owned: if `.claude/settings.json` already differs, Knotlog preserves it byte-for-byte and prints both paths for a manual merge; it never overwrites or tries to merge arbitrary JSON. `.directory` is a KDE/Linux mechanism and is inert on Windows and macOS; `desktop.ini` is the Windows counterpart and is inert on Linux/macOS. Folder-icon metadata is cosmetic — nothing functional depends on it, and a failure here does not block the vault or the `knotlog` command; install reports it as a warning instead.

**Preflight and idempotence.** Shipped adapter assets, the vault target, and (unless `--no-link` is used) the command destination are checked before vault creation. A missing target or existing empty directory becomes a vault; an existing Knotlog vault is reused; a non-empty directory without `.knotlog/config` is rejected. The normal command is a symlink to this checkout's real `knotlog` script in the first non-empty existing writable `PATH` entry. A matching link is reported separately as already available—even when the vault itself was just created. A different symlink on that path is replaced only with your consent: an interactive install shows where it points and asks (default no), `--force` replaces it without asking, and a non-interactive run without `--force` is refused with exit 2 and a message naming `--force` and `--no-link`. Only the link is replaced, never its target. A regular file or directory there is never replaced, even with `--force`; remove it yourself or use `--no-link`. The one directory install makes is `$HOME/.local/bin`, when `PATH` names it but it does not exist yet and no earlier entry is usable; with no usable entry at all it exits 2 and tells you to `mkdir -p "$HOME/.local/bin"`, add it to `PATH`, or use `--no-link`. It never edits shell startup files. The replace-the-link question shows the language's own letters (`[e/H]` in Turkish, `[s/N]` in Spanish and Portuguese) and accepts that language's yes as well as `y`/`yes`.

**A shadowing `knotlog`.** Hooks call plain `knotlog`, so the first one on `PATH` is the one that runs. After linking, install checks that `command -v knotlog` is the link it just made; when another file comes first (an older release in `/usr/bin`, say) the summary lists it under Skipped with its version and a `fix:` line. `doctor` warns on the same condition (a `knotlog` row: not on `PATH`, or a different version than the one running), without failing.

**Summary.** The closing summary is grouped under Vault, Hooks, Safety and Skipped, one line per item: `✔` for what was done, `!` for what was not, with the reason and, where one command fixes it (for example a missing git identity), a dim `fix:` line. It is coloured only on a real terminal with `NO_COLOR` unset (https://no-color.org) and `TERM` not `dumb`; in a pipe, in CI or with `NO_COLOR` the same text prints with no escape bytes.

`install` makes the new vault a **git repository by default** and closes it with one **baseline commit**, so the vault's starting state is already in history — the memory is only as safe as its history, and every other safety net here (the uncommitted-memory check in `doctor`, `capture --git`, `remember --git`) already assumes a repository. A `.gitignore` is seeded alongside it so the machine state Knotlog regenerates (`activity.log`, both derived indexes, folder-icon metadata) stays out of the history. Pass `--no-git` to skip the whole step; if `git` is not on `PATH` it is skipped and reported rather than failing the install. The default applies to a vault `install` **creates** — reinstalling over an existing vault that you kept outside git leaves it that way, and `--git` is how you ask for the conversion.

The baseline commit is made only when the repository has **no commits yet** — an existing history is yours, and Knotlog never writes into it. If no git identity resolves, the commit is skipped and reported; the vault is complete either way.

A vault under git also gets a `.githooks/pre-commit` **secret gate** that scans added staged lines for known secret shapes and rejects the commit — `git commit --no-verify` or `KNOTLOG_SKIP_SECRET_SCAN=1` stays your deliberate way around it. `init` keeps `--git` as an opt-in flag, so running `init` by hand in a plain folder behaves as it always did.

Prerequisites: POSIX sh plus `sed`, `awk`, `grep`, `tr`, and `git`.

**Vaults made before the rename.** A new vault keeps its machine state in `.knotlog/`. A vault created while the project was still called Quipu has `.quipu/` instead, and it keeps working as it is: the vault is found by the same walk-up, every command reads and writes its `.quipu/`, and `init` over it never adds a second state directory. If both exist, `.knotlog/` is used. To bring such a vault over, see `knotlog migrate` under Commands; until then `knotlog doctor` warns that the old name is still in use.

**Symbolic links.** The state directory (`.knotlog/` or `.quipu/`) must not be a symbolic link and must not contain one: every command except `doctor`, `help` and `--version` stops (a hook exits 0 silently, a manual run exits 1) and `doctor` reports a failure until the link is removed. The vault root itself may be a link, for example to a vault moved to another disk. A file Knotlog writes inside the vault (the session note, `Threads.md`, the last-session file, the facts file and `companion.md` that `distill` appends to, `AGENTS.md`/`CLAUDE.md`, the compiled folder, a plan, an archive) is refused when it is a link or when its folder resolves outside the vault, so a cloned repository that carries `.knotlog/` cannot make the hooks write elsewhere. `init`, `install`, `migrate`, `uninstall` and `repair-hooks` apply the same test to every file they write or remove, and `init` refuses a linked state directory even before it holds a config. Reads follow the same rule: `context` leaves out a threads, rules, facts or `companion.md` file that is a link or resolves outside the vault, and `compile`, `doctor` and `tui` read only the vault's own `.md` files, whatever `index.tsv` lists. The walk-up adopts only a vault whose config the running user owns (not checked under Git Bash). The secret gate sets `core.hooksPath=.githooks` only when `.githooks/` is not a link and holds nothing but `pre-commit`; otherwise it reports why and leaves `core.hooksPath` alone, so a repository's other hooks never become active.

**Windows**: from Git Bash, `./knotlog install` still uses a symlink and normally requires Developer Mode. From PowerShell, run `.\install.ps1`; it discovers Git for Windows from `PATH` or the standard install locations/registry when a stale session omits Git, prompts for the required user name when `--user` is not supplied (PowerShell does not provide Bash with a POSIX tty), delegates vault setup to `knotlog install --no-link`, creates both `%LOCALAPPDATA%\Knotlog\bin\knotlog.cmd` and an executable POSIX `knotlog` shim for Bash hooks, and adds that directory to the user PATH without administrator rights. An existing stale `knotlog.cmd` shim is replaced only with `-Force` (or a yes at the prompt); a file that is not a Knotlog shim is never replaced. Restart the shell after installation.

## Setup

`knotlog setup <claude|codex|omp|gemini|cursor|antigravity|windsurf|opencode|copilot> [--dry-run]` writes one agent's hook file into the vault, the vault being found the same way every command finds it:

| Agent | Written to | Shipped from |
|---|---|---|
| `claude` | `<vault>/.claude/settings.json` | `adapters/claude-code.json`; also `<vault>/.claude/commands/learn.md` from `adapters/claude-code-learn.md` (the `/learn` command, see [Review loop](#review-loop)) |
| `codex` | `<vault>/.codex/hooks.json` | `adapters/codex/hooks.json` |
| `omp` | `<vault>/.omp/hooks/pre/knotlog.ts` | `adapters/omp/hooks/pre/knotlog.ts` |
| `gemini` | `<vault>/.gemini/settings.json` | `adapters/gemini/settings.json` (SessionStart, BeforeAgent, AfterTool, SessionEnd; no AfterAgent: its output is not documented as reaching the model) |
| `cursor` | `<vault>/.cursor/hooks.json` | `adapters/cursor/hooks.json` (sessionStart with `context --json SessionStart --cursor`, afterFileEdit with `capture`; per-prompt context is not wired: the documented beforeSubmitPrompt output has no context field) |
| `antigravity` | `<vault>/.agents/hooks.json` | `adapters/antigravity/hooks.json` (see [Antigravity](#antigravity)) |
| `windsurf` (alias `devin`) | `<vault>/.devin/hooks.json` | `adapters/windsurf/hooks.json` (see [Windsurf / Devin Desktop](#windsurf--devin-desktop)) |
| `opencode` | `<vault>/.opencode/plugins/knotlog.js` | `adapters/opencode/knotlog.js` (see [OpenCode](#opencode)) |
| `copilot` | `<vault>/.github/hooks/knotlog.json` | `adapters/copilot/hooks.json` (see [GitHub Copilot CLI](#github-copilot-cli)) |

Per target, exactly one of three results is printed:

- **written**: the target did not exist; the shipped file was copied there.
- **already up to date**: the target is byte-for-byte the shipped file; nothing is touched.
- **preserved**: the target exists and differs. Nothing is written, and the shipped source path is printed so you can merge it by hand.

A file that exists is never overwritten. `--dry-run` prints the same decisions and writes nothing. An unknown agent name prints the supported list and exits 2. `install` does its own copy and is unchanged by this command.

## Uninstall

Trying Knotlog should not be a one-way door. Uninstall removes only what install
put **outside** your vault, and never touches the vault itself — those are your
notes, and deleting them stays a deliberate, separate act.

```bash
knotlog uninstall --dry-run   # show what would be removed
knotlog uninstall             # remove the command from PATH
```

After the command, it looks at the client hook files in the vault (`.claude/settings.json`, `.codex/hooks.json`, `.omp/hooks/pre/knotlog.ts`, `.gemini/settings.json`, `.cursor/hooks.json`, `.agents/hooks.json`, `.devin/hooks.json`, `.opencode/plugins/knotlog.js`): a file still byte-identical to its shipped template is removed (and the directories that leave empty), one you changed is left and listed as `Kept:`. They are Knotlog machinery, not notes; the notes and `.knotlog/` are never touched.

It scans every `PATH` entry — not just the one install happened to pick, since
`PATH` may have changed since — and removes a `knotlog` there only when it is a
symlink that resolves into a real Knotlog checkout. A plain file, or a symlink
pointing anywhere else, is reported and left alone: matching on the name alone
would delete a stranger's command. Afterwards it prints the vault path and the
Knotlog machinery still inside it (`.claude`, `.omp`, `.icon`, `.directory`,
`desktop.ini`, `repair-hooks`, `.githooks`, `.gitignore`), plus the exact
`rm -rf` line to remove the vault yourself if that is what you want. Your
`.git` directory is not on that list: the history is yours, not leftovers.

**Windows**: the shims and PATH entry come from `install.ps1`, which is not a
POSIX symlink, so the command above cannot see them. Run the matching remover
from PowerShell:

```powershell
.\uninstall.ps1 -DryRun
.\uninstall.ps1
```

It deletes `%LOCALAPPDATA%\Knotlog\bin\knotlog.cmd` and the POSIX `knotlog` shim only
when their contents match what `install.ps1` writes, removes that directory when
it is left empty, and drops the entry it added to the user `PATH`. Restart the
shell afterwards to refresh `PATH`.

## Update

`knotlog update` checks this checkout — the Knotlog program itself, not your
vault — against the latest GitHub release, and updates it in place when asked.
Two checkout shapes behave differently: a **git clone** (`.git` present)
updates with `git fetch` + checkout of the release tag; a **tarball
checkout** (installed via `install.sh`, no `.git`) downloads and verifies the
release tarball, then swaps it in atomically.

```bash
knotlog update --check   # compare shipped version against the latest release
knotlog update --apply   # actually update: git fetch+checkout, or tarball swap
```

`--check` only reaches out to the network to compare versions — it never
touches a file. `--apply` does the real update. A bare `knotlog update`, with
neither flag, is a deliberate error rather than a silent no-op or a silent
network-touching default: an update that reaches the network and rewrites
files is not something that should happen just because a flag was forgotten.

An interrupted `--apply` on a tarball checkout leaves a staging directory
behind instead of a half-swapped checkout; the next `update --apply` or
`knotlog doctor` reports it explicitly rather than reusing or ignoring it —
nothing here fixes itself silently. `--apply` also keeps prior copies of the
checkout so `knotlog rollback` can undo updates: up to three, newest first
(`.knotlog-previous`, `.knotlog-previous.2`, `.knotlog-previous.3`); the oldest is
dropped when a fourth is made. Backups made before the rename (`.quipu-previous`
and its `.2`/`.3`) are renamed to the new names the first time `update --apply` or
`rollback` runs.

A tarball `--apply` downloads `knotlog-<version>.tar.gz` from the release's
assets together with `knotlog-<version>.tar.gz.sha256` (`<hex>  <filename>`,
as `sha256sum` writes it). The hash is computed with `sha256sum`, else
`shasum -a 256`, else `openssl dgst -sha256`, and compared **before** anything
is extracted; a mismatch, a missing hash file, or a hash file that names a
different file stops the update and leaves the checkout untouched. With none of
those tools installed the update refuses; `--no-verify` skips the check
(use it only for an archive you made yourself). The hash file comes from the same release, so the check catches a broken or truncated download, not a release that was itself replaced; releases are not signed. Before downloading, `--apply`
also refuses if the directory holding the checkout is not writable, if an
interrupted update (`….quipu-update-staging`) or rollback
(`….quipu-rollback-tmp`) left its tree behind, or if free space (`df -P`) is
below twice the checkout size. The release workflow builds both files from the tag.

The download address is never taken from the release reply: only its
`tag_name` is read, and it must be a plain version token (letters, digits and
`. _ + -`), otherwise the run stops before fetching anything. Versions are
compared as numbers, never by file content: a checkout whose
version string equals the latest release counts as up to date even if its files
came from a different commit. A tarball `--apply` replaces the whole checkout
directory, so a file you edited (or added) inside it is not carried into the
new copy; it survives in the backups above, and `knotlog rollback` brings it
back. Each `update --apply` moves the older copies one slot down, so a copy
made by the first update is dropped only by the fourth. A git checkout leaves git in charge: a local
edit to a file the release changes makes `--apply` fail instead of overwriting it.

**Update never touches your vault.** It only ever changes the Knotlog checkout
— the program's own files — the same boundary [Uninstall](#uninstall) keeps:
your notes stay exactly where they are.

Rollback to the previous version: `knotlog rollback` restores the checkout from
the newest backup (`.knotlog-previous`). Each rollback steps one copy further
back, so running it again goes to the next older version; when no backup is
left it says so and changes nothing.

## Commands

| Command | What it does |
|---|---|
| `knotlog help [--<code>]` | show English help by default; `--<code>` (e.g. `--tr`, `--ja`) prints it in any shipped language |
| `knotlog doctor` | environment diagnostics: tools present, agents installed, what's broken |
| `knotlog init` | create `.knotlog/` + ten layout folders + AGENTS.md/CLAUDE.md bridges (`--plain`: ASCII names; `--layout tr|en`: localized number-free names; repeated `--scope goals|money|body|mind`, or `full`, adds optional folders) |
| `knotlog migrate [--apply]` | bring a pre-rename (Quipu) vault over to Knotlog: renames `.quipu/` to `.knotlog/`, rewrites the `QUIPU_*` keys in the state folder's `config`, the `<!-- quipu:` block markers, the hook commands in `.claude/settings.json`, `.codex/hooks.json`, `.gemini/settings.json`, `.cursor/hooks.json` and `.agents/hooks.json`, the `.quipu` entries in `.gitignore`, the secret-gate hook and the old omp hook (replaced by `knotlog.ts`). Dry run unless `--apply`; safe to repeat. A bridge block in `AGENTS.md`/`CLAUDE.md` is refreshed only if unedited; a hand-edited one keeps its text, only its markers are renamed, and a warning says so. Stops if both `.quipu/` and `.knotlog/` exist |
| `knotlog setup <agent> [--dry-run]` | write one agent's hook file into the vault (`claude`, `codex`, `omp`, `gemini`, `cursor`, `antigravity`, `windsurf`, `opencode`, `copilot`); an existing, differing file is never overwritten; see Setup |
| `knotlog tui` | browse the newest session notes in the terminal; see Terminal browser |
| `knotlog mcp` | run a stdio MCP server exposing `knotlog_search`, `knotlog_context` and `knotlog_note`; takes no arguments; see MCP server |
| `knotlog uninstall` | remove the `knotlog` command from PATH; never touches your vault (`--dry-run` previews) |
| `knotlog capture` | append event line(s) to `activity.log` (stdin or `--event`/`--tool`/`--path`; `--git`: multi-line tree diff) |
| `knotlog index` | build/refresh `.knotlog/index.tsv` (incremental; `--full` rebuilds) |
| `knotlog compile` | manual, deterministic: writes one derived note per concept under the knowledge folder's `Compiled/` (first/last seen, occurrences, source pointers, co-mentioned concepts), built from `index.tsv`, wikilinks and Markdown headings; needs an existing `index.tsv` (run `knotlog index` first); takes no arguments; the notes are derived, not your memory, and never enter context |
| `knotlog search` | folded lexical search + BM25 (`--tag`/`--status`: narrow by frontmatter; `--all`: include `validity: rejected` notes) |
| `knotlog links` | print a note's outgoing/incoming `[[wikilinks]]` |
| `knotlog decisions [--project NAME] [--machine NAME] [--as-of YYYY-MM-DD]` | read-only TSV of opt-in decision events and their state on a date; writes nothing and needs no index; see [Decisions](#decisions) |
| `knotlog review [--project NAME] [--machine NAME] [--as-of YYYY-MM-DD]` | read-only TSV of only the decision events that need attention; writes nothing and needs no index; see [Review of decision events](#review-of-decision-events) |
| `knotlog context` | recent-session context; `--json EVENT` emits the hook envelope; `--cursor` (with `--json`) emits Cursor's `additional_context` shape instead; `--antigravity` (with `--json SessionStart` or `Stop`) emits Antigravity's shapes; `--bridge` writes it to AGENTS.md; approved lessons ride along (see [Review loop](#review-loop), `lessons=`); opt-in `--query TEXT [--project NAME] [--machine NAME] [--as-of YYYY-MM-DD]` adds up to five matching live notes within `ctx_max`, read only (see [Context query](#context-query)); `--shared-query TEXT` is the vault-opt-in form the MCP server and the Claude Code and Codex prompt hooks use (see [Shared query selection](#shared-query-selection-mcp-claude-code-codex)) |
| `knotlog remember` | mechanical digest: `activity.log` → `<sessions>/YYYY-MM-DD.md` + a pointer block in the session file doctor reads (`Last-Session.md`, `Son-Oturum.md` in a Turkish vault) (`--dry-run`/`--git`/`--limit`); with `session_hand=1` (or any nonempty value other than `0`; CR/blanks ignored) in `.knotlog/config` a `Son-Oturum.md` is never written or created (absent, empty or `0`: managed like `Last-Session.md`) |
| `knotlog note "<text>"` | appends one line (`- HH:MM <text>`) to today's session reflection block, after the existing lines of the first heading; never rewrites other lines; shares `remember`'s lock; the session note never enters context, so no budget check applies; a secret-shaped text is refused (exit 4) and, with `write_approval=on`, the line is queued instead (see Admission, Write approval) |
| `knotlog digest` | write/refresh a deterministic date-scoped digest under the layout's dump folder (`--date YYYY-MM-DD`, `--dry-run`, `--limit`; or `--since YYYY-MM-DD [--until YYYY-MM-DD]` to print a range to stdout) |
| `knotlog note --thread "<text>"` | appends one line (`- YYYY-MM-DD HH:MM <text>`) to the end of the active threads section (`Threads.md` / `Konular.md`) inside the threads block; never inside the pin block; exits 1 and writes nothing when the file or the active section is missing; exits 3 and writes nothing when the new line would push the file past the context budget (see Large vaults); shares `remember`'s lock; admission and write approval as for `note` |
| `knotlog note --sha256 [--thread]` / `knotlog note --expect-sha256 <hex> [--thread] "<text>"` | hash-guarded write, so two agents that write into the same session file (or, with `--thread`, the same threads file) cannot lose each other's update. Read the file, take its hash with `note --sha256` (64 lowercase hex on one line, exit 0; the hash of the empty file while today's session file does not exist yet; nothing is written and no lock is taken), then write with `note --expect-sha256 <that hash> "<text>"`. Under the remember lock, and before anything is touched, `note` hashes the target again: if it no longer matches (upper-case hex is accepted), nothing is written, stderr says `conflict: <file> changed since you read it (expected …, found …); read it again` and the exit code is 2; read the file again, take a fresh hash and retry. A hash that is not 64 hex characters exits 2. The hash is computed with `sha256sum`, else `shasum -a 256`, else `openssl dgst -sha256`; if none works, the two options exit 1 with a message. A plain `note` never calls them. A note that `write_approval=on` queues for review writes to neither file, so its hash is not checked, and `pending --approve` writes later without a hash guard |
| `knotlog pending [--approve N [--to note\|facts\|thread] [--dry-run] [--accept-changed]\|--reject N\|--history [--project NAME]]` | (a changed `--source` stops an approval unless `--accept-changed`; `--history` lists the rejected, see [Source-linked proposals](#source-linked-proposals-and-rejection-history)) list the notes and proposals waiting for review (notes queue when `write_approval=on`; `propose` always queues), write one (to today's note by default; `--to facts` or `--to thread` pick another target; `--dry-run` shows the target and line and writes nothing), or drop one; see Write approval and Review loop |
| `knotlog propose --kind lesson\|skill\|fix [--project NAME] [--source NOTE.md] "<text>"` | (`--project`/`--source`: see [Source-linked proposals](#source-linked-proposals-and-rejection-history)) the agent's answer to the review ask: queue one finding in `.knotlog/pending` for the user's approval, whatever `write_approval` says; writes no vault file; see Review loop |
| `knotlog import FILE` | convert a local JSON export with role/content messages (Claude transcript, ChatGPT export, or JSONL) into a session note (`--date YYYY-MM-DD`); `import claude [--project DIR] [--apply]` turns Claude Code transcripts into session notes (dry run unless `--apply`) |
| `knotlog plan <name> --project <Project>` | open a plan note under `<projects>/<Project>/<Plans>/` from the localized front-matter template; a missing project folder is an error, never auto-created; `--proje` is accepted as an alias of `--project`; the name is checked like a `card` name (a slash, backslash, `: * ? < > | "`, a control character, or only dots exits 2) and the project like a `card` project (`.`, `..`, a slash, a backslash or a control character exits 2); a Windows device name (`CON`, `PRN`, `AUX`, `NUL`, `COM1`-`COM9`, `LPT1`-`LPT9`, any case, with or without an extension) or a name or project ending in a dot or a space exits 2 too, on every operating system; nothing is written when either is rejected |
| `knotlog card <name> [--project <Project>] [--type code\|content]` | open a numbered work card `NNN-<name>.md` under `<projects>/<Project>/<Cards>/` from the localized template (`status: draft` in the front matter). `--proje` and `--tur kod\|icerik` are accepted as aliases; the type is written in the vault language (`code`/`content`, `kod`/`icerik` in Turkish) and defaults to code. NNN is the highest number in the folder plus one; an existing file is never overwritten; a missing project folder is an error like `plan`'s. A name with a slash, backslash or control character, or a project name that is `.`, `..` or holds one, exits 2, as does a Windows device name (`CON`, `PRN`, `AUX`, `NUL`, `COM1`-`COM9`, `LPT1`-`LPT9`, any case, with or without an extension) or a name or project ending in a dot or a space, on every operating system. Cards never enter `context` |
| `knotlog board [--project <Project>] [--status <status>] [--ready]` | a read-only board of every work card under `<projects>/*/<Cards>/*.md`; writes nothing (no file, no index, no `.knotlog/` state). `--proje` is accepted as an alias of `--project`. Columns CARD, STATUS, TYPE, WAITING ON, PROJECT (headers in the vault language), sorted by card name, then a blank line, a `summary:` line (counts in the order `draft, ready, running, review, done, stuck`, zeros left out) and one attention line per `stuck` card. `--status <status>` shows one status only (anything but those six exits 2); `--ready` prints only card names, one per line: `status: ready` and not waiting on anything, or waiting on a card that is `done` among the scanned cards (an unknown card is not ready). At most 200 card rows, then `… N more cards`. A missing `--project` folder, or a name that is `.`, `..` or holds a slash, backslash or control character, exits 2. See [board](#board) |
| `knotlog tone [--list\|<slug>]` | show which tone is active and why (preset or companion.md); `--list` browses the nine shipped presets; `<slug>` writes `tone=` to `.knotlog/config` (never touches companion.md) |
| `knotlog flair [--list\|none\|kaomoji\|emoji]` | show or set the reply flair (`flair=` in `.knotlog/config`), independent of the tone; `init --flair` and `install --flair` set it too (never touches companion.md) |
| `knotlog compact [--keep N] [--apply]` | move old `Closed threads` entries of `Threads.md` into the archive, losslessly; dry run unless `--apply`; the newest `--keep N` (default 20) stay; also trims the last-session file (newest 5 `## ` blocks stay, or `--keep N`); see Session reflection |
| `knotlog distill [--apply]` | move marked lines up: session note `[fact]` to the facts file, facts-file `[core]` to the core block of `companion.md`; dry run unless `--apply`; see Distill |
| `knotlog similar [--min X]` | list line pairs that may be the same topic (facts lines, active thread lines, approved proposals); read only, merges nothing; see Similar |
| `knotlog update --check` | compare this checkout's version against the latest GitHub release; network read only, touches no file |
| `knotlog update --apply [--no-verify]` | update this checkout in place (tarball checkout: download, SHA-256 check, atomic swap; git-clone checkout: `git fetch` + checkout `<tag>`); bare `knotlog update` errors on purpose |
| `knotlog rollback` | undo the last `update --apply`, restoring the checkout from its newest backup (`.knotlog-previous`); repeat to step back through up to three |

## Claude Code
The `adapters/claude-code.json` adapter wires Knotlog into Claude Code's local hooks. This is the first adapter **verified against a live session** and the most tested one; prefer it when you have the choice. It wires four hooks: `SessionStart` injects recent-session context, including: a `now: <date> <time> <weekday>` line (so the model writing memory later knows what time it is instead of guessing); an `identity: companion=…, user=…` line whenever `.knotlog/config` has those keys set (with a `purpose: …` line when `init --purpose` set one); a tone block — `.knotlog/config`'s `tone=<slug>` preset when one is set and shipped (`knotlog tone --list` shows the nine choices), otherwise companion.md's own Tone section (`## Üslup`/`## Tone`, resolved in either language) — closed with a one-line note that it never outranks the rules file; the localized rules file's headings (`Kurallar.md`/`Rules.md` — seeded by `init` with four sections: approval gates, zero-level protocols, the receipt rule, and record discipline), followed by one line that names the file, since only the headings enter context and the full text stays on disk (`ctx_rules_hint`; it only uses the slack left after every section, so a full budget leaves it out); and the localized facts file's fact lines (`Gerçekler.md`/`Facts.md` — seeded once and silent in context until you add the first fact) — so the model sees who it and the user are, which behavior contract holds, and how to speak, without reading the rest of `companion.md` itself (only its Tone section reaches context) — plus `PostToolUse` capturing `Edit|Write|NotebookEdit|Read` events into `activity.log` (async, silent), `UserPromptSubmit` nudging the model to write memory o…

`knotlog install` places this adapter at `<vault>/.claude/settings.json`, making the hook configuration project-scoped and ready on a fresh vault. If that destination is already byte-identical, reinstall is a true no-op with no mtime churn. If it differs, Knotlog preserves the existing file byte-for-byte and prints a warning naming both the destination and `adapters/claude-code.json`; review and merge the adapter's `hooks` object manually. Knotlog never overwrites or automatically merges arbitrary Claude settings.

- `knotlog` must be on your `PATH` for the hooks; otherwise write its absolute path in each `command`.
- **Restart Claude Code after editing `settings.json`** — hook configuration is not loaded into a running session.
- **`/learn`.** `knotlog setup claude` also places the `/learn` slash command at `.claude/commands/learn.md` (never overwriting a file that differs); it queues one lesson for your approval, see [Review loop](#review-loop). Restart Claude Code or open a new session to see it in the command list.
- On Windows, Git for Windows puts only `cmd/` on `PATH` — if a hook reports `Executable not found in $PATH: bash`, add `C:\Program Files\Git\bin` to `PATH` (or write the absolute bash path in the `shell` field).
- `knotlog remember --git` auto-commits the vault (`--git` is opt-in; the adapter never commits by itself).
- **Profiles.** `profile=` in `.knotlog/config` bundles how much context the hooks inject. `normal` (the default, also for an absent or unknown value; `doctor` warns on an unknown one) changes nothing. `economical` caps the session-start context at 4000 bytes and silences the per-turn output (the prompt nudge, the Stop reminder and the review ask); `manual` injects nothing at session start or per turn. In both, `capture`, `remember` and `index` still run, and `knotlog context` run by hand prints normally. Precedence for the size cap: `KNOTLOG_CTX_MAX` (env) > `ctx_max=` > `economical` (4000) > default (4096). `doctor` prints a `profile` row only when the key is set.
- Languages: the supported set is the set of `i18n/<code>.txt` files; nothing else lists languages. Codes are lowercase file names — `en`, `tr`, `pt-br`, `zh-cn` — and `--lang`, `lang=`, `KNOTLOG_LANG` and `LANG` accept any case and `_` for `-` (`pt_BR.UTF-8` and `PT-BR` both mean `pt-br`; a region with no file of its own, such as `en_US`, means its language). An unsupported code works as English. The install wizard accepts the same spellings. Per-language assets (`persona/`, `templates/`, `tone/`, `layout/<code>.txt`, `layout/scope-<code>.txt`) are optional and fall back to English. The fold profile follows the language: `tr` → `tr`, `es`/`pt-br` → `latin`, every other language → `default`.
- Env knobs: `KNOTLOG_CTX_MAX`, `KNOTLOG_NUDGE_AFTER`, `KNOTLOG_CHECKPOINT_AFTER`, `KNOTLOG_REVIEW_AFTER`, `KNOTLOG_LOG_MAX`, `KNOTLOG_HOOK`. `KNOTLOG_CTX_MAX` also has a vault-local fallback — `.knotlog/config`'s `ctx_max=` — so the setting survives moving the vault to another machine, where an env var would not; `doctor` reports which one is in effect. Each `KNOTLOG_*` setting (and `KNOTLOG_VAULT`, `KNOTLOG_LANG`, `KNOTLOG_HOME`) also answers to its pre-rename `QUIPU_*` name; when both are set, `KNOTLOG_*` wins.

### board

`knotlog board` reads the work cards `knotlog card` opens; it never writes. Per card it takes `status:` from the front matter (a card without one is a `draft`) and the Type and Waiting on bold lines from the body, by the field names of all six languages, so cards written before the vault language changed still read. A backtick around the waiting card's name and a leading space are dropped; `none`, `yok`, `ninguno`, `nenhum`, `なし`, `无`, `-` and an empty value all mean "not waiting", and so does one of those words followed by a space or `(` (`yok (see card 001)`), which the table then shows whole. Nothing after a `#` is cut from a waiting value. The card name is the file name without `.md`. The PROJECT column is the project folder the card sits in, not the card's own Project line.

Columns are padded to the longest value plus two, counted in characters (double-width characters such as Japanese or Chinese can still look misaligned in a terminal), so `içerik` and `BEKLİYOR` line up whatever awk is installed (an awk that counts bytes is detected and corrected). `--ready` looks up waiting cards among the cards it scanned: with `--project` that is one project, so a card waiting on a card in another project is not ready there. A status the board does not know is shown but not counted in the summary. `--ready` is not capped at 200; it is meant as input for scripts.

## Source-linked proposals and rejection history

`propose` and `pending` accept three optional additions. Without them nothing changes: `propose --kind K "text"` still queues the six-field line it always did, and `pending` reads both forms.

- `propose --kind K [--project NAME] [--source NOTE.md] "text"`: `--project` names the project the finding belongs to (letters, digits, `.` `_` `-`, starting with a letter or digit); `--source` names a vault-relative `.md` file the finding came from (no leading slash, no hidden or dot component, so never `.knotlog/`; it must exist and be a safe vault file). The queue line gains fields 7-9: project, source path, and the SHA-256 of the source taken at proposal time. An older reader ignores those fields and still sees the same ids, kinds and texts.
- `pending --approve N` checks the source again: a source that is gone or no longer a safe vault file always stops the approval (exit 2), and one whose hash changed stops it too unless `--accept-changed` is given. `--dry-run` refuses the same way. An approved line written to the note or thread ends with `(source: <path>)`; `--to facts` keeps the facts file's own `(source: pending #N)` form. Needs `sha256sum`, `shasum -a 256` or `openssl`; with none, `propose --source` exits 1.
- Rejection history is per project. `propose` compares the new text with proposals **rejected in the same project** (the project-less queue is its own bucket) by word overlap after the usual folding (at least 60% of the combined words), and prints one warning on stderr naming their ids. It is advisory: the proposal is queued either way. Other projects' rejections, open proposals and approved ones never trigger it. `pending --history [--project NAME]` lists the rejected proposals (id, rejected-at, project, kind, text), read only, and is open to agents because it decides nothing.
- Parallel use is safe: `pending --approve` takes the remember lock before it checks that the proposal is still open and keeps it until the `A` line is written, so of several parallel approvals, or an approval and a rejection of one id, exactly one wins and the others exit 2 (already closed). A real dry run takes no lock.

Limits: the check is a content hash of the whole source file, not of a passage; a crash between the note write and the `A` line can leave a written note with an open proposal, which a second approval would write again; similarity is word overlap, so a reworded rejection in other words is not caught; the lock is a directory lock with a bounded wait (about five seconds, then exit 1).

## Decisions

`knotlog decisions` answers "which decisions hold on this date, and where is the evidence?". It scans every eligible note, for the opt-in key and for block markers; only notes that opt in become events. It writes nothing (no index, no state file), creates and migrates nothing, and does not change `search`. A vault with ordinary notes only prints the header line and nothing else. Knotlog has no command that writes events: you (or an agent you approve) write the file.

**Which files.** The same `.md` files `index` would read: `index_exclude=`, `index_exclude_prefix=`, the compiled folder and the other built-in skips apply, and symbolic links are not read.

**Format.** One event per file, in flat `key: value` frontmatter that starts on the first line and is closed by `---`. The body is free text and is never printed.

```
---
knotlog_event: 1
id: atlas-pm-2
kind: decision
project: atlas
machine: laptop
key: package-manager
origin: declaration
recorded_at: 2026-12-01
effective_from: 2026-12-05
expires_at: 2027-06-01
supersedes: atlas-pm-1
source_ref: notes/2026-12-01-standup.md#^pm2
---
```

| Field | Required | Value |
|---|---|---|
| `knotlog_event` | yes | `1`. This key is the opt-in: a note without it is ignored |
| `id` | yes | stable and unique in the vault; never reuse or change it |
| `kind` | yes | `decision`, `preference`, `fact` or `lesson` |
| `project` | yes | project name |
| `machine` | no | machine name; absent means the event holds for the whole project |
| `key` | yes | what is being decided; project, machine and key together are the scope |
| `origin` | yes | `declaration` (someone stated it) or `inference` (deduced) |
| `recorded_at` | yes | the day it was written down |
| `effective_from` | yes | the first day it holds; may be before or after `recorded_at` |
| `expires_at` | no | the first day it no longer holds; must be after `effective_from` |
| `supersedes` | no | the `id` of the event this one replaces, in the same project, machine and key |
| `source_ref` | yes | `vault/relative/path.md#^marker`, the evidence |

`id`, `project`, `machine`, `key` and `supersedes` start with an ASCII letter or digit and continue with letters, digits, `.`, `_` or `-`. Dates are real calendar dates written `YYYY-MM-DD`; there are no times or time zones. A field written twice or an empty optional field makes the event `invalid`. Unknown fields are ignored. `validity: rejected` retires the event; any such line counts, even if the field is written again, for events and for source notes.

**Source.** `source_ref` must name one of the files above, spelled exactly as its vault-relative path, that is not `validity: rejected`. The marker (`^` followed by letters, digits or `-`) must appear exactly once in that file as the last word of a line, outside frontmatter and fenced code. A reference is only compared with the list of eligible files; a path taken from metadata is never opened. Knotlog checks that the marker exists, not that the text there supports the event.

**Time.** `--as-of` defaults to today (local date). An event whose `recorded_at` or `effective_from` is after that day is `future` and has no effect on other events. `expires_at` is exclusive: on that day the event is already `expired`.

**Output.** A header line, then one TAB-separated row per event, sorted bytewise; the same vault and date give the same bytes. A field that is missing or malformed prints as `-` (a malformed `machine` prints as `?`).

```
id	project	machine	key	kind	origin	state	source_ref	record
atlas-pm-1	atlas	laptop	package-manager	decision	declaration	historical	notes/2026-11-02.md#^pm1	decisions/pm-1.md
atlas-pm-2	atlas	laptop	package-manager	decision	declaration	current	notes/2026-12-01-standup.md#^pm2	decisions/pm-2.md
```

`source_ref` is printed only when it was verified; `record` is the event file.

**States.** Only `current` is safe to act on. When several apply, the first in this table wins.

| State | Meaning |
|---|---|
| `rejected` | the event note says `validity: rejected` |
| `invalid` | a required field is missing, or a field is malformed or written twice |
| `date_conflict` | `expires_at` is not after `effective_from`, or the event takes effect before the one it supersedes |
| `duplicate` | another event has the same `id` |
| `cycle` | the `supersedes` chain comes back to this event |
| `future` | not yet recorded or not yet effective on the as-of date |
| `historical` | a later event supersedes it |
| `unknown` | an event that claims to supersede it is `invalid`, `date_conflict`, `duplicate` or `cycle` |
| `broken_source` | `source_ref` does not resolve to exactly one marker in an eligible note |
| `broken_link` | `supersedes` names no event, a duplicated `id` or an event without a usable scope, or the chain behind it holds an event that is `rejected`, `invalid`, `date_conflict`, `duplicate`, in a `cycle`, `future`, or has a missing or cross-scope link of its own |
| `cross_scope` | `supersedes` names an event with another project, machine or key |
| `expired` | `expires_at` has been reached |
| `conflict` | sound on its own, but another live or defective event claims the same project and key on an overlapping machine |
| `current` | none of the above |

**Superseding.** Replace a decision by adding an event, not by editing the old one. The old one stays `historical` even when its successor has a broken source or has expired: a replaced decision never comes back by itself. A rejected or future successor changes nothing, and neither does one from another scope.

A structural fault anywhere in the chain makes every later event in it `broken_link`, including when an old, already replaced event is rejected afterwards. An expired event or a broken source is not such a fault: a successor with valid evidence can be `current`. To recover from a faulty chain, correct the event at fault, or reject every live event of that chain and write a new one without `supersedes`.

**Competing events.** Two live events for one project and key are both `conflict` when their machines overlap: the same machine, or either one without a machine. So a key is either project-wide or set per machine, not both. Different machines do not compete.

**Filters.** `--project NAME` keeps that project's rows; events with no usable project are then left out. `--machine NAME` keeps that machine's events and the project-wide ones, and only those count as competitors: a project-wide event that is `conflict` because of a laptop event is `current` when you ask for the desktop.

**Exit codes.** `0` success, including no events. `1` no vault, an eligible note could not be read or the vault could not be walked (nothing printed), or a Markdown file or folder name in the vault contains a control character such as a newline or TAB (header only). `2` bad argument or date, including a `--project` or `--machine` value that is not a valid name.

**Limitations.** Events that are deleted, moved under an excluded path or no longer opted in do not exist for this command, so removing a successor makes the old event `current` again. `--as-of` filters by the dates in the files; it does not read git history, so later edits and rejections also show for earlier dates, and `duplicate` is judged over all events. Names are ASCII only. There is no `--json`, no approval step, and `decisions` is not exposed over MCP. Nothing checks that the evidence means what the event says.

### Review of decision events

`knotlog review` answers "what needs my attention?". It reads the same events as `decisions`, with the same files, `--as-of`, `--project`, `--machine` and exit codes, and writes nothing. It reports issues without editing your notes. A vault with nothing to report prints the header line only. The exit code is `0` whether or not there are issues.

It prints one TAB-separated row per event and issue, so an event with two problems has two rows, and a missing link can be reported alongside a source problem (an event with a broken source still shows its orphan `supersedes`). Rows are sorted bytewise.

```
id	project	machine	key	issue	related	source_ref	record
atlas-db-3	atlas	-	database	orphan_supersedes	atlas-db-2	notes/db.md#^d3	decisions/db-3.md
atlas-pm-2	atlas	laptop	package-manager	stale_source	-	notes/2026-12-01-standup.md#^pm2	decisions/pm-2.md
```

`id`, `record` (the event file), `project`, `machine` and `key` identify the event and its scope. `source_ref` is printed only when it was verified, otherwise `-`; note bodies are never printed. `related` is an event id where one helps, otherwise `-`.

| Issue | Meaning | `related` |
|---|---|---|
| `invalid_date` | a date field that is present is not a real `YYYY-MM-DD` date | |
| `invalid` | any other missing, malformed or twice-written field | |
| `date_conflict` | as in `decisions` | |
| `duplicate` | another event has the same `id`; each has its own row | |
| `cycle` | the `supersedes` chain comes back to this event | the `id` it supersedes |
| `broken_source` | the evidence does not resolve: missing file or marker, a marker used twice, a rejected or excluded note | |
| `source_invalid_date` | the evidence note's `expires_at` is malformed or written twice | |
| `stale_source` | the evidence note's `expires_at` has been reached | |
| `orphan_supersedes` | `supersedes` names no event | the missing `id` |
| `broken_link` | `supersedes` names a duplicated `id` or an event without a usable scope, or the chain behind it is faulty | the `id` named, or the nearest faulty event in the chain |
| `cross_scope` | `supersedes` names an event with another project, machine or key | that `id` |
| `expired` | the event's `expires_at` has been reached and nothing replaced it | |
| `unknown` | an event claiming to supersede this one cannot be trusted | the smallest such `id` |
| `conflict` | as in `decisions`: overlapping claims on one project and key | the smallest competing `id` |

**What is left out.** Healthy events, `rejected` events, `historical` (replaced) events and `future` events. An event that is itself `invalid`, `date_conflict`, `duplicate` or in a `cycle` is reported even if something claims to supersede it, but only for those faults. A `future` event is reported only for those four faults.

**Stale evidence.** A source goes stale only when you say so: add `expires_at: YYYY-MM-DD` to the frontmatter of the evidence note. Like an event's, the date is exclusive: the source is stale on that day. Nothing is inferred from a note's age or modification time. If the evidence note is itself an event, its `expires_at` counts too.

```
---
expires_at: 2027-03-01
---
We use pnpm until the workspace migration is finished. ^pm2
```

**Limitations.** Content is not hashed, so an evidence note edited after the decision was written is not detected. Only the listed issues are checked; a clean review does not mean the decisions are right. When an event shows only `broken_link`, the root fault may sit on a replaced event that has no row of its own; `related` names it, and `decisions` shows the chain. The limitations of `decisions` apply.

## Context query

`knotlog context --query TEXT [--project NAME] [--machine NAME] [--as-of YYYY-MM-DD]` is the opt-in way to bring a few notes that match what you are about to work on into the context. Without `--query`, `context` and every hook behave exactly as before. It works as a hand-run command (plain text) and with `--json EVENT` (and `--cursor`, `--copilot`, `--antigravity`), where the notes go inside the same hook envelope. It cannot be combined with `--bridge` (that writes to `AGENTS.md`/`CLAUDE.md`; exit 2) or with the `Stop` event (nothing to add to; exit 2). `--project`, `--machine` and `--as-of` without `--query` exit 2. An empty query, or one with nothing left after control characters and spaces are removed, exits 2 and prints nothing. The query is cut to 512 bytes.

**Read only.** The query step writes no vault file, makes no temporary file, never opens `activity.log` and needs no extra state. Query mode leaves one-shot reminders and nudge watermarks untouched. Bad arguments are reported before any of that, so nothing is spent on a rejected run.

**Which notes.** Only notes that are live **right now**, whatever `index.tsv` says; a stale index cannot let anything through. The file list is the one `index` reads (`index_exclude=`, `index_exclude_prefix=`, the compiled folder, templates and the other built-in skips), with private-folder paths also excluded, and then:

- An ordinary note is left out when its front matter says `validity: rejected`, when `expires_at` is not a real date after the as-of date (a malformed, empty or repeated `expires_at` fails closed), when the front matter is opened but never closed, or when it carries a `project:` or `machine:` key that differs from the `--project` or `--machine` given. Notes without those keys fit any scope.
- A decision event (see [Decisions](#decisions)) is quoted only when `decisions` reports it `current` for that scope and date **and** `review` has nothing to say about it, so `rejected`, `historical`, `expired`, `conflict`, `future`, invalid, broken-source and stale-source events are all left out, as are events of another project or machine. Events are never treated as ordinary notes. If an event record cannot be read, no event is quoted at all.
- Without `--project`, events of every project are eligible; give `--project` to keep a session to one project. `--as-of` defaults to today and takes the same dates as `decisions`.
- A Markdown file or folder name holding a control character (a newline, say) makes the query step add nothing and say so on stderr.

**Ranking.** The same lexical BM25 as [`search`](#commands) (`lib/search.awk`, the vault's fold profile, `stem=` and `synonyms=`), run over the index rows of the eligible paths only, so nothing excluded takes part in the scores. Best score first; equal scores go by path in byte order, so the same vault and query always give the same order. A note that is not in the index yet cannot be found: run `knotlog index`. The text scored is the indexed text, which may be older than the file; what is quoted is read from the file. Limit: for a prefix query (the substring fallback of `search`) the document-frequency weights are not computed, so those results rank by term count and boosts alone.

**What is added.** At most five notes, each by its whole vault-relative path, in rank order, under one heading line (`Related notes (context --query):`, translated):

```
Related notes (context --query):
- notes/standup.md
  We use pnpm until the workspace migration is finished. ^pm2
- decisions/pm-2.md
  Decision text that is longer than its share of the budget is cut on a character bo...
```

The excerpt is the start of the note's body (front matter skipped) on one line: control characters become spaces, invalid UTF-8 bytes become `?`, runs of spaces collapse. It is cut on a UTF-8 character boundary, at a word end when one is near, and ends in `...` when cut. A path that does not fit is skipped and the next candidate tried; a path is never shortened.

**The budget is strict.** `ctx_max` (as `doctor` reports it) is the limit on the bytes actually written: for `--json` that means the JSON envelope, the escaping of quotes, backslashes and line feeds, a non-ASCII character if the emitter escapes it, and the final line feed all count. The fixed part is never changed or cut. The room it leaves is spent in two steps: every taken note first reserves its path line and a minimal excerpt (32 bytes), then what is left is shared evenly, a short note handing back what it does not need, so one long first note cannot starve the rest. If the room is too small for a heading plus one note, or nothing matches, the output is the fixed part, byte for byte. The result is measured with the real emitter before printing; if it were still over the limit the section is shrunk, and finally dropped.

**Fail closed.** If the fixed part alone is already over `ctx_max` (in JSON mode its envelope and escaping count), nothing is printed and the exit code is 1; raise `ctx_max` or run without `--query`. (Inside a hook, an error is reported on stderr and the exit code is 0, as for every hook error.)

**Exit codes.** `0` success, including no matches. `1` no vault, or the fixed part is over `ctx_max`. `2` bad argument: an empty query, a flag without its value, an invalid date or `--project`/`--machine` name, or a combination listed above.

**Limitations.** Excerpts show the start of a note, not the matching passage. Ordinary-note scope keys (`project:`, `machine:`) are compared as written, case-sensitively. Names are as ASCII-only as `decisions` requires of `--project` and `--machine`. A query containing a backslash is passed through `awk -v` like `search`'s, so awk may read it as an escape. With a very large vault the live check reads the front matter of every note, and when the vault holds events the `decisions` and `review` logic each read every note once more; a vault without events pays only the front-matter pass.

### Shared query selection (MCP, Claude Code, Codex)

The same selection as `context --query` can feed the agents that cannot pass a flag: the MCP tool `knotlog_context` and the `UserPromptSubmit` hook of the Claude Code and Codex adapters. It is **opt-in by the vault**, in `.knotlog/config`:

```
ctx_query=on
ctx_query_dedupe=on           # optional, default off
ctx_query_project=atlas      # optional scope, same names as --project
ctx_query_machine=laptop     # optional scope, same names as --machine
ctx_query_timeout=2          # optional, seconds, 1..30 (default 2)
```

Without `ctx_query=on` nothing changes: the hook does not even read its stdin for this, and `knotlog_context` ignores a `query` it is given. The adapter files (`adapters/claude-code.json`, `adapters/codex/hooks.json`) are unchanged and the commands in an already installed `settings.json` or `hooks.json` keep working; the switch is the vault's config, not an edit of user-owned files.

- **Hook.** With the opt-in, `knotlog context --json UserPromptSubmit` takes the typed prompt (the payload's `prompt`) as the query, and adds the matching notes to that turn's context exactly as `context --query` does (same ranking, same `ctx_max` budget, the same heading and excerpts). A prompt the agent host sent itself (`<task-notification` and the other synthetic prefixes), an empty prompt and an unreadable payload select nothing. Unlike `--query`, the hook keeps the nudges and checkpoint reminders it always had.
- **MCP.** `knotlog_context` takes an optional string `query` (listed in the tool's input schema; `tools/list` is the same for every vault). A call without it, from a client that has never heard of it, returns the context as before. A `query` that is not a string, or any of `project`, `machine`, `as_of`, `as-of`, is refused with `-32602`: the scope is the vault's config, never the client's. It runs `context --shared-query TEXT`, which you can also use by hand; that flag cannot be combined with `--query`, `--bridge`, `Stop` or a scope flag (exit 2).
- **Same sources.** All three paths call the one selector of `context --query` with the vault's scope. For the same vault, config and query they pick the same notes in the same order; `--query` with the same `--project`/`--machine` names the same ones.
- **Optional deduplication (hook).** With `ctx_query_dedupe=on`, the hook records the notes it injected for a session in `.knotlog/ctx_query_seen` (one line per note: a checksum of the payload's `session_id`, a TAB, the vault-relative path, a TAB, a `cksum` fingerprint of the note's bytes) and does not inject them again in that session *while the note is unchanged*; a note whose content changed is offered again, and a line from an older version of this file (no fingerprint) is offered once more and rewritten with one. A different session, or a payload without a `session_id`, sees them again. After a compaction the `SessionStart` hook (payload `source` is `compact`) drops that session's lines, so its notes can be offered again; other sessions' lines and every other `source` are left alone. The file keeps its newest 200 lines when it passes 400. MCP calls are explicit requests and always return what matched.
- **Unclear project.** Without `ctx_query_project`, if the first five selected notes carry two or more different `project:` keys (hook and MCP only, not `context --query`), no project is chosen and no note is dropped; one line is added after the notes, inside the same `ctx_max` budget, saying that the project is unclear, naming at most two of the keys (lowest in byte order, not a ranking) and asking the user which is meant. Only keys that are plain names (letters, digits, `.`, `_`, `-`, 64 bytes at most) are counted or named. With a configured project, or one project only, nothing is added. Text: `ctx_query_ambig` in `i18n/`.
- **Fallback.** The selector runs under the time limit above. If it fails, is killed by the limit, finds nothing, or the context alone already fills `ctx_max`, the output is the context without notes, byte for byte what the command printed before (hook: the legacy envelope; MCP: the plain context). There is no error and no exit code change. A bad scope name in the config also ends in this fallback.
- **No raw query logging.** The query (a prompt or the tool argument) is held in memory and handed to the selector like `search`'s terms; it is written to no file, not to `activity.log`, not to `ctx_query_seen`, and not to stderr. The one scratch file is a `mktemp` file in `TMPDIR` that holds the selected paths for a moment and is removed at once.

**Limitations.** A time-out stops the selector's shell, not the `find`/`awk` processes it started; they end by themselves, without a reader. The note list for a hook turn is cut after the dedupe, so a turn whose best matches were already sent shows fewer than five notes rather than the next ones. A path counts as sent when its line is in the section that went out; a non-ASCII path in a very tight budget may be offered again. `ctx_query_seen` is machine state: it is not in `.gitignore` templates of vaults made earlier, so add it there if the vault is under git. A parallel pair of hooks of one session can both pass the dedupe once. Only `UserPromptSubmit` events without `--antigravity`, `--cursor` or `--copilot` use the hook path; other agents use `context --query` by hand. The MCP query also has `search`'s backslash-in-awk limit (see above).

## Handoff cards (parallel sessions, two machines)

When `remember` runs from a hook, it reads the hook payload on stdin and writes the pointer into the last-session file as a **card** of its own: `## <YYYY-MM-DD HH:MM> · <client> · <id8>`, where `id8` is the first 8 characters of `conversation_id` (Cursor), `trajectory_id` (Antigravity; Windsurf / Devin Desktop when the payload also has `agent_action_name`, labelled `devin`) or `session_id` (Claude Code, Codex, Gemini CLI; the client is read from `transcript_path`, otherwise `agent`). A hex or UUID id is cut to its first 8 characters; a word slug, such as Devin Desktop's `flax-drip`, is kept whole (up to 24 characters), because its first 8 characters would cut a word. A later `remember` from the same session replaces only that card and moves it to the bottom, so the last `## ` block is always the newest (doctor D3, `compact`); other sessions' cards are never touched. Without an id (CLI use, the omp hook, which has no payload) `remember` keeps updating the single marked block as before. An old marked block is left as it is when the first card is written.

`init`, `install` and `migrate --apply` add `merge=union` lines to the vault's `.gitattributes` (created if missing, never duplicated, your lines kept) for the files that only grow by appending: the last-session file and, if present, the journal. The threads file and the `AGENTS.md`/`CLAUDE.md` blocks are rewritten in place, so union would duplicate or resurrect lines there. If the same card was edited on both machines, a merge keeps both copies; the next `remember` of that session collapses them. `doctor` warns once when a git vault lacks the line.

## Worktrees and parallel agents

A `git worktree` checks out the vault's tracked files, and `.knotlog/config` is one of them. Knotlog finds its vault by walking up from the current directory to the nearest `.knotlog/config`, so a worktree is a vault of its own and every command run inside it writes to **that copy**, not to the main checkout. Measured with Claude Code (a fake vault, a worktree of it, a real `claude -p` call started inside the worktree, Windows 11 with Git Bash):

- **Without `KNOTLOG_VAULT`.** All six hooks of the Claude Code adapter ran with the worktree as their working directory (`CLAUDE_PROJECT_DIR` was the worktree too). `.knotlog/activity.log`, the day note, `Threads.md` and `Last-Session.md` changed in the worktree; no file of the main vault changed.
- **With `KNOTLOG_VAULT=<main vault path>`** in the environment of the `claude` process (`KNOTLOG_VAULT=/path/to/vault claude`). Every hook inherited it, and `activity.log`, the day note and `Threads.md` changed in the main vault; the worktree was left alone. The variable is not written into `settings.json`; only the environment of the process was tried.
- `doctor` run inside a worktree adds a `worktree` information row when the vault root's `.git` is a file; it changes no count and no exit code.

Choose per task. Separate copies keep "what I did on this branch" with the branch, so a discarded branch discards its notes. If every agent should write into one place, give them the variable. Agents write into one vault one after another: `remember`, `note` and `note --thread` share the vault's `.knotlog/remember.lock`.

### Lock recovery

A writer waits briefly for the directory lock and exits if it cannot acquire it. A possibly stale lock is left in place, including one with a missing or unreadable `pid` file. Stop other Knotlog writers and verify that no process is using the lock before manually removing its `pid` file and then the empty lock directory. Check the reported path first. If ownership is uncertain, leave the lock in place and investigate before retrying. After an interrupted write, inspect the affected notes and state before retrying.

- **Merging.** Two worktrees that write the same day each add to that day's note and to `Threads.md` (an in-place rewrite, so no `merge=union` line covers it). Merging both branches can conflict in those two files; `Last-Session.md` has the `union` line and merges. Measured by an earlier card with two worktrees and a merge; resolve by hand or point the agents at one vault with `KNOTLOG_VAULT`.
- **`note --thread` needs an active section.** It adds one line at the end of the active section of the `<!-- knotlog:threads:start/end -->` block in `Threads.md`. Without that file, or without that section, it writes nothing and exits 1. A plain `note` is not affected.
- **Config not tracked.** A worktree that does not carry `.knotlog/config` is no vault: outside the main vault's folder `knotlog` reports `no vault found` and exits 1; inside the main vault's folder the walk-up reaches the main vault and writes there. This follows from the lookup above; it was measured by an earlier card, not repeated here.
- **Other agents** (Codex, omp, Gemini CLI, Cursor, Antigravity, Windsurf, OpenCode, Copilot CLI): not measured. Whether their hooks run in the worktree, and how an environment variable reaches them, is unknown.
- **Linux and macOS:** not measured; only Git Bash on Windows 11 was.
- **`claude -p` and the session end.** In both measured calls the `SessionEnd` hook was cancelled (`claude -p` exits at once), so `remember` was killed part-way: it writes the day note, then `Threads.md`, then `Last-Session.md`, then `.knotlog/remembered`, and the second call stopped before the last two. That is the cancelled hook, not `KNOTLOG_VAULT`. The interrupted writer can leave `.knotlog/remember.lock/pid` behind. A later writer refuses to take over a possibly stale lock; follow [Lock recovery](#lock-recovery) before retrying. A full interactive session (full `SessionEnd`): not measured.

## Checkpoint signal (mid-session memory guard)

When agents work across multiple turns without writing a session note, memory can be lost if a session ends abruptly. Knotlog includes a git-aware checkpoint signal:
- **Condition:** If the session note (`<sessions>/<today>.md` or `<yesterday>.md`) is older than `KNOTLOG_CHECKPOINT_AFTER` seconds (default: 1800s / 30 minutes) and there is work in the vault since the note was touched (a newer commit or a modified tracked file), a checkpoint is due. If the vault is not a git repository or git is unavailable, the signal remains silently inactive.
- **Nudge (`context --json UserPromptSubmit`):** When due, appends a localized reminder (`ctx_checkpoint_due`) asking the model to write a short note bullet. Rate-limited by `.knotlog/checkpoint_nudged` so it triggers at most once every `KNOTLOG_CHECKPOINT_AFTER` seconds.
- **Synthetic prompts:** the prompt hooks (`UserPromptSubmit`, Gemini `BeforeAgent`) read the payload's `prompt` field. When it starts (after leading whitespace) with `<task-notification`, `<cross-session-message`, `<side-sessions-event`, `<agent-message` or `[SYSTEM NOTIFICATION`, the agent sent it, not the user: that turn gets neither this reminder nor the pre-compaction nudge, and `.knotlog/checkpoint_nudged` and `.knotlog/nudged` stay as they were, so the next real prompt still gets them. Empty, unreadable or non-JSON stdin counts as a real prompt.
- **Block (`context --json Stop`):** Intercepts turn completion. If stdin does not contain `"stop_hook_active": true` and a checkpoint is due (and not already nudged within the threshold), outputs `{"decision":"block","reason":"<checkpoint text>"}` to trigger a continuation turn, and updates `.knotlog/checkpoint_nudged`. When no checkpoint is due, the same Stop can carry the [review ask](#review-loop) instead; never both at once.
- **Adapters:**
  - **Claude Code:** `Stop` hook blocks turn once; `UserPromptSubmit` nudges.
  - **Codex:** `Stop` hook blocks turn once; `UserPromptSubmit` nudges.
  - **omp:** `agent_end` hook calls `context --json Stop` and injects only the reason (the checkpoint or the review ask).
  - **Hook-less:** invoke `knotlog context --json Stop` or `UserPromptSubmit` programmatically.

## Codex

> **Live-verified on Codex CLI 0.153.0 (2026-09-03):** after the hook configuration is trusted, Codex dispatches `SessionStart`, `UserPromptSubmit`, `PreToolUse(apply_patch)`, `PostToolUse(apply_patch)`, `Stop`, and `SessionEnd`. The real `PostToolUse` payload puts the patch in `tool_input.command` using the native `*** Begin Patch` / `*** Add File:` / `*** Update File:` / `*** Delete File:` envelope (moves use `*** Move to:`), rather than the synthetic `+++ b/...` unified diff used by older fixtures. Knotlog parses both forms, preserves spaces and Unicode, strips line-breaking control bytes, and records every affected path. Codex hashes hook commands; approve the trust prompt once in the interactive TUI, then restart Codex after installing or changing the file. The trusted configuration also dispatches hooks from `codex exec`.

`adapters/codex/hooks.json` wires Knotlog into Codex CLI's local hooks: `SessionStart` chains `remember` + context injection, `UserPromptSubmit` nudges the model, `PostToolUse` synchronously captures native `apply_patch` events into `activity.log`, and `SessionEnd` chains `remember` + `index`. The parser accepts both Codex's native `*** Begin Patch` envelope and legacy `+++ b/...` unified-diff payloads. Copy it to `~/.codex/hooks.json` (global) or `.codex/hooks.json` (project-scoped) — there is no installer. Hooks are enabled by default; disable with `[features] hooks = false`. **Then start the interactive `codex` TUI once and approve the trust prompt** — until you do, the hooks are loaded and enabled but never run.

- `knotlog` must be on your `PATH`. **Restart Codex after installing the file** — hooks are read once at session setup; there is no watcher.
- Windows: `commandWindows` fields run under `cmd.exe /C` via `set KNOTLOG_HOOK=1&& knotlog …` (a POSIX env prefix is invalid there); the field is parsed and accepted, but the end-to-end run above was on Linux, so Windows remains unexercised.
- Codex clamps hook timeouts to 3s, so the adapter asks for 3 rather than declaring a number the runtime will not honour (it warns otherwise). The synchronous `capture` command records the affected paths before the next turn continues; a very large patch can still be bounded by the hook timeout.
- Honest limit: the adapter captures `apply_patch` events, not arbitrary shell edits. Native Add/Update/Delete paths are recorded; a move records both source and destination. The parser retains legacy `+++ b/...` payloads for older clients and fixtures, while malformed or truncated native envelopes are ignored. If hooks are disabled, untrusted, or unavailable, use `knotlog context --bridge` as the recovery path. See [One protocol, two bridge files](#one-protocol-two-bridge-files).
- **`codex exec` is supported after trust.** Hooks can run in both the interactive TUI and non-interactive `codex exec`; trust the installed commands once from the TUI first. The bridge remains useful when hooks are intentionally disabled or unavailable.

## omp

[omp (oh-my-pi)](https://github.com/can1357/oh-my-pi) is a TypeScript coding-agent harness with its own hook system. `adapters/omp/hooks/pre/knotlog.ts` wires Knotlog into its `session_start` hook: it runs `knotlog remember`, then `knotlog context --json SessionStart`, then feeds the parsed `additionalContext` back in as a silent (`display: false`) message so the model sees recent-session context without cluttering the transcript. Copy it into the vault's `.omp/hooks/pre/` directory (project-scoped) or `~/.omp/agent/hooks/pre/` (global) — or let `knotlog install` do exactly that for the vault it creates, keeping the repo copy as the source of truth on every reinstall.

> **Best-effort: verified once, against a single live install.** Unlike Codex, this one *has* been observed working in a real session (2026-08-24, companion identity injected correctly). One data point, not a suite: the adapter is not covered by `tests/run.sh` because omp needs a JS runtime and pulling one into CI would violate the zero-dependency principle. Between the two: stronger evidence than Codex, weaker than Claude Code.

`knotlog` must be on your `PATH` for the hook (see [Install](#install)).

## Antigravity

`knotlog setup antigravity` writes `adapters/antigravity/hooks.json` to `<vault>/.agents/hooks.json` (same written / already up to date / preserved rules as every other agent; `--dry-run` writes nothing). The file binds two hooks under a `knotlog` key, each running with `KNOTLOG_HOOK=1`:

- **`SessionStart`** (timeout 30 s) runs `knotlog remember`, then `knotlog context --json SessionStart --antigravity`. The context is returned as `{"injectSteps":[{"systemMessage":{"systemMessage":"<context>"}}]}`, so Antigravity injects it as a system message step.
- **`Stop`** (timeout 10 s) runs `knotlog context --json Stop --antigravity`, the [checkpoint signal](#checkpoint-signal-mid-session-memory-guard) as a save guard. Antigravity wants a decision every time, so the hook always answers one:
  - `{"decision":"continue","reason":"<checkpoint text>"}` when a checkpoint is due: the turn re-enters the loop so the model can write its note. At most once per `KNOTLOG_CHECKPOINT_AFTER` seconds (default 1800). With no checkpoint due, the [review ask](#review-loop) uses the same `continue` envelope.
  - `{"decision":"allow"}` otherwise: inside that window, nothing to save, or when the payload says `"fullyIdle":false`.
- Any other event with `--antigravity` answers `{}`. There is no `stop_hook_active` field here; the 1800 s throttle is the loop guard.
- `knotlog migrate` also rewrites a pre-rename `.agents/hooks.json`.

Restart Antigravity after the file is written. This adapter is covered by `tests/run.sh` (T-840..T-853), not yet verified against a live session.

## Windsurf / Devin Desktop

`knotlog setup windsurf` (or `devin`) writes `adapters/windsurf/hooks.json` to `<vault>/.devin/hooks.json` (Windsurf is now Devin Desktop; the legacy `.windsurf/hooks.json` is only read when the new file is absent or empty). Context comes from the `AGENTS.md` bridge block, which Windsurf reads natively: no documented hook injects context into the model, so these hooks only record. Both exit 0 so they never block the user, and each has a `powershell` twin for Windows.

- **`post_write_code`** runs `knotlog capture`; the edited path is read from `tool_info.file_path` and logged as event `post_write_code`, tool `Write`.
- **`post_cascade_response`** runs `knotlog remember`, then `knotlog index`. Windsurf has no session-end event, so this runs after every response. That is safe: `remember` only appends what is new since its watermark (nothing new, nothing written) and replaces the session's own card (`trajectory_id`), and `index` is incremental.

Hooks run `knotlog` from the client's environment, and Devin Desktop takes it from your login shell: `knotlog` must be on the login-shell `PATH` (what `install` links), or the hook silently does nothing.

Live-verified on 2026-10-25, Linux, Devin Desktop 3.11.216: `post_write_code` captured an edit, `post_cascade_response` ran `remember` and `index`, and the card was written as `· devin · <slug>`. Not verified: Windows, and that `agent_action_name` is absent from Antigravity payloads (it is what separates the `devin` label from `antigravity`). Covered by `tests/run.sh` (T-975..T-982).

## OpenCode

`knotlog setup opencode` writes `adapters/opencode/knotlog.js` to `<vault>/.opencode/plugins/knotlog.js`, which OpenCode loads at start-up. It is a plain JS module run by OpenCode's own Bun, with no imports and nothing to install. Context comes from the `AGENTS.md` bridge block (OpenCode reads it natively); the plugin only records and never throws.

- **`file.edited`** runs `knotlog capture --event file.edited --tool Write --path <file>`.
- **`session.idle`** runs `knotlog remember`, then `knotlog index`.

The plugin runs `knotlog` from OpenCode's environment, so `knotlog` must be on the `PATH` OpenCode starts with, or it silently does nothing. OpenCode sends no session id, so `remember` keeps a single block.

Live-verified on 2026-10-25, Linux, OpenCode 1.19.4: `file.edited` captured an edit, and `session.idle` ran `remember` and `index`. Not verified: Windows. Covered by `tests/run.sh` (T-975..T-982) for the written file only; the JS is not executed in CI.

## GitHub Copilot CLI

`knotlog setup copilot` writes `adapters/copilot/hooks.json` to `<vault>/.github/hooks/knotlog.json`, one of the repository hook files Copilot CLI loads (`.github/hooks/*.json`; other files there are left alone). The keys are PascalCase, which makes Copilot send its Claude-compatible payloads (`hook_event_name`, `tool_name`, `tool_input`, `stop_hook_active`), so the commands are the ones the Claude Code adapter runs. Each entry has a `bash` and a `powershell` command.

- **`SessionStart`** runs `knotlog remember`, then `knotlog context --json SessionStart --copilot`, which prints `{"additionalContext": …}`: the only field Copilot reads from a session-start hook.
- **`PostToolUse`** runs `knotlog capture`. Copilot's edit tools name the file `path` in `tool_input`; `capture` reads it for the edit-shaped tools (`Edit`, `Write`, `edit`, `create`) only.
- **`Stop`** runs `knotlog context --json Stop`: the review ask as `decision:block` + `reason`, which Copilot turns into the next turn's prompt. A turn that was already continued (`stop_hook_active`) gets nothing; Copilot also stops after 8 continuations.
- **`SessionEnd`** runs `knotlog remember`, then `knotlog index`.

Copilot CLI also reads a repository's `.claude/settings.json`, and "all hook entries from all sources are run" (its docs). In a vault that also ran `setup claude`, the Claude entries may run as well (a second capture row, a second remember); Copilot ignores the Claude envelope's `hookSpecificOutput`, so the context is not sent twice. Not live-verified.

## Terminal browser

`knotlog tui` lists the newest 20 session notes (newest first) and takes no arguments. Keys are letters only:

| Key | Action |
|---|---|
| `j` / `k` | move down / up |
| `Enter` | open the note in a built-in pager (`Space` next page, `b` back, `q` back to the list) |
| `/` | prompt for a query, then list the results of `knotlog search --brief --limit 50`; `q` returns to the session list |
| `q` | quit |

The terminal is restored on every way out (`q`, Ctrl-C, errors). When stdin or stdout is not a terminal, or `TERM` is unset or `dumb`, it prints the session list once as plain text and exits 0, without touching terminal settings. Arrow keys are not supported yet.

## MCP server

`knotlog mcp` is a stdio [MCP](https://modelcontextprotocol.io) server: one JSON-RPC message per line on stdin, one reply per line on stdout. It takes no arguments (anything else exits 2) and, like the rest of Knotlog, needs only `sh` and `awk`. It exits on SIGINT, SIGTERM and SIGHUP (statuses 130, 143, 129), and on end of input.

Methods: `initialize`, `ping`, `server/discover`, `tools/list`, `tools/call`. Notifications get no reply; an unknown method is `-32601`.

| Tool | Arguments | Returns |
|---|---|---|
| `knotlog_search` | `query` (string, required), `limit` (integer, optional, at least 1) | the lines of `knotlog search --brief [--limit N] --max-bytes <ctx_max> <query>`; the budget is always applied (see below) |
| `knotlog_context` | none | the output of `knotlog context` |
| `knotlog_note` | `text` (string, required; not empty, not starting with `-`) | runs `knotlog note <text>`: one line appended to today's session reflection block; the only tool that writes, and it writes nothing else |

**Search budget.** `knotlog_search` always passes `--max-bytes` with the same `ctx_max` the opening context uses (`KNOTLOG_CTX_MAX`, then `ctx_max=` in `.knotlog/config`, then the profile default, 4096 otherwise), so one tool call cannot return more than the session start does. The value is read when the server starts; changing `ctx_max` needs a restart of the MCP server. The budget is measured on the result text before it is escaped into JSON. When the search was cut, the omitted-results line (`search: N more result(s) not shown (--max-bytes B)`) is appended to the returned text after the results, outside the budget.

A wrong argument shape or an unknown tool is a protocol error (`-32602`). A tool that ran and failed is a normal result with `isError: true` and the command's message as text. A note that was queued for review (`knotlog note` exit 5, see Write approval) is not a failure: `isError: false`, with the `pending_review` line as text. A refused one (exit 4) and a budget refusal (exit 3) are errors.

**The vault.** Tool calls run `knotlog` itself, so the vault is found the usual way: the nearest ancestor of the server's working directory holding `.knotlog/config`, or `KNOTLOG_VAULT`. Register the server from inside the vault, or set `KNOTLOG_VAULT`. With no vault, tools return the "vault not found" message as an error result.

Claude Code (run from the vault; use the absolute path to `knotlog` if it is not on `PATH`). This registers it in local scope, for you in this folder only; add `-s project` to write a shared `.mcp.json` at the vault root instead:

```
claude mcp add knotlog -- knotlog mcp
```

or by hand in `.mcp.json` at the vault root:

```json
{ "mcpServers": { "knotlog": { "command": "knotlog", "args": ["mcp"], "env": { "KNOTLOG_VAULT": "/path/to/vault" } } } }
```

## Hook-less agents

Agents without a local hook surface get two fallbacks in the core — no config file required:

- **`knotlog capture --git`** — diff the working tree against the last commit and append one `gitdiff | git | <path>` line per changed Markdown file to `activity.log`. Silent on success. Run it manually before `knotlog remember`.
- `remember` serializes its append-and-watermark transaction. If another invocation still owns the lock after 5 seconds, it warns and skips without advancing `.knotlog/remembered`; standalone calls exit nonzero, while `KNOTLOG_HOOK=1` calls remain successful so the surrounding hook chain can continue. The activity log is therefore retried by the next `remember`, rather than discarded.
- **`knotlog context --bridge`** — write the recent-session context into a dedicated `<!-- knotlog:context:start -->` / `<!-- knotlog:context:end -->` block in **both** `AGENTS.md` and `CLAUDE.md`; the static `<!-- knotlog:start -->` block (created by `init`) is left untouched, and hand-written text outside the markers survives. The agent reads whichever of the two files it already reads, and sees the same memory.

`remember` keeps the last row in `.knotlog/remembered` and a versioned position in `.knotlog/remembered.position`. The position records the log inode, line number and prefix checksum/size, so repeated identical rows remain distinct across `activity.log` and `activity.log.1`. A legacy row-only watermark uses its first match when no position exists; this can replay events. An invalid position causes replay rather than skipping unmatched events. Rotation retains `.1` until the position has reached the current log, so the log can temporarily exceed the size limit.

Bridge replacements are staged with backups and restored on ordinary errors or handled signals. A hard kill or power loss between the two renames can leave the files out of sync. Inspect the bridge files and any `.knotlog/*-backup-*` files before rerunning `context --bridge` if interrupted.

`capture --git` is stateless (no `Read` events; re-runs without a commit duplicate lines) — see [Honest limits](#honest-limits).

## One protocol, two bridge files

Different agents read different files: Claude Code opens `CLAUDE.md`, most others (Codex included) open `AGENTS.md`. Knotlog writes the **same** content to both, so the choice of agent never decides how much of the vault an agent knows about:

- `init` writes the identical protocol body — layout, companion identity, append-only rule, session-end protocol — into the `<!-- knotlog:start -->` block of each file.
- `context --bridge` writes the identical recent-session context into the `<!-- knotlog:context:start -->` block of each file.

That symmetry is what lets a session in one agent pick up where a session in another left off: work done through Codex reaches Claude, and work done through Claude reaches Codex, without either being asked to open the other's file.

Duplicated text normally drifts apart. Here it cannot: both blocks are marker-delimited, tool-owned, and rewritten from one source on every run — so the fix for a stale copy is to run the command again, never to hand-edit. Everything **outside** the markers is yours and is never touched, which is why a hand-written `CLAUDE.md` can carry your own project instructions alongside Knotlog's block.

## Vault layout

`./knotlog install` — and `init --layout en|tr` directly — create ten folders using the localized, number-free names for the language you picked (English shown, Turkish in parentheses):

- **📥 Inbox** (`📥 Gelen Kutusu`) — capture point for quick, unprocessed notes
- **🗑️ Trash** (`🗑️ Çöp Kutusu`) — unsorted dump, its own top-level folder
- **🎯 Command Center** (`🎯 Komuta Merkezi`) — dashboard and daily entry point
- **🗂️ Projects** (`🗂️ Projeler`) — active work, one subfolder per project
- **🧠 Knowledge** (`🧠 Bilgi`) — long-lived notes and references
- **🛠️ Arsenal** (`🛠️ Aletler`) — tools, scripts and reusable snippets
- **📆 Sessions** (`📆 Oturumlar`) — per-session memory, written by `knotlog remember`
- **🔮 Companion** (`🔮 Asistan`) — companion persona and identity
- **📦 Archive** (`📦 Arşiv`) — finished or frozen material
- **📋 Templates** (`📋 Şablonlar`) — three note skeletons (note, project, session) to copy out; the folder was once left empty to keep seeds out of the index, and now the index excludes it instead

A bare `knotlog init` (no `--layout`, skipping `install` entirely) instead creates the older numbered emoji layout — `📥 000-Inbox`, `📥 000-Inbox/Dump`, `🎯 100-Command-Center`, `🏰 300-Projects`, `🧠 500-Knowledge`, `🛠️ 600-Arsenal`, `📆 700-Sessions`, `🔮 850-Companion`, `📦 900-Archive`, `📋 Templates` — and `init --plain` creates the same structure with ASCII-only names (`000-Inbox`, `000-Inbox/Dump`, `100-Command-Center`, …). Whichever layout is chosen is only applied when the folders are first created; existing vaults are never renamed or migrated to a different layout.

Optional scope folders are additive and persisted in `.knotlog/config`:
`init --scope goals|money|body|mind` may be repeated, and `--scope full`
adds all four localized folders (`⚔️ Hedefler`, `💰 Para`, `🫀 Beden`,
`🧘 Zihin` in Turkish; English equivalents in an English layout).
`core` records the core-only selection and adds no optional folder. Existing
folders and notes are never removed.

`knotlog digest --date YYYY-MM-DD` filters `activity.log` to that date and
refreshes `<dump>/YYYY-MM-DD-digest.md`; `--dry-run` prints without writing.
It is independent from `remember` and never advances `.knotlog/remembered`.

`knotlog digest --since YYYY-MM-DD [--until YYYY-MM-DD]` prints, to stdout only, the digest of each
day that has a `YYYY-MM-DD.md` session note in the sessions folder within the range (`--until`
defaults to today). Days are chosen by file name, not by activity; a day with no events prints the
`no activity events` line. Range mode never writes files. `--date` cannot be combined with it, and
`--until` requires `--since`; malformed dates exit 2.

`knotlog import FILE --date YYYY-MM-DD` parses a local Claude, ChatGPT, or
JSONL role/content export (including ChatGPT's `author.role` and
`content.parts`) and writes a Markdown session note under `<sessions>`.

`knotlog import claude [--project DIR] [--apply]` reads Claude Code's own transcripts (`DIR/*.jsonl`, one event per line) and writes one session note per transcript, `<sessions>/YYYY-MM-DD-claude-<first 8 of the session id>.md`, dated by its first message. Without `--project` the folder is `${CLAUDE_CONFIG_DIR:-~/.claude}/projects/<vault path with every character other than a letter or digit turned into a dash>` (on Windows the path in its `C:\…` form); a missing folder exits 2.

- Dry run by default: one row per transcript, `status<TAB>note<TAB>messages<TAB>masked lines<TAB>transcript`, nothing written. `--apply` writes and ends with `N session(s) imported, M skipped`.
- Kept: the text of user and assistant messages, each under `### user|assistant (YYYY-MM-DD HH:MM UTC)` (times are the transcript's, in UTC). Left out: thinking, `tool_use`, any turn carrying a `tool_result`, `isMeta` and `isSidechain` events, text that opens with a harness tag (`<system-reminder>`, `<command-name>`, …) and every non-message event. The title is the session's last `custom-title`, or `Claude Code session <id>`.
- Masked: a line matching the secret pattern of the pre-commit hook and the note gate becomes `[masked: secret-shaped line]`; an absolute path outside the vault (`/a/b`, `~/…`, `C:/…`, `C:\…`) becomes `<path outside the vault>`. The masked count in the row is lines touched.
- Never twice: the session id is kept as `claude_session:` in the note's front matter, and a transcript whose id is already in a note of the sessions folder is skipped. A note is never overwritten (a taken name gets `-1`, `-2`). A transcript that is a link is skipped; the folder is only read.

**Repairing moved vaults.** Each installed vault includes `repair-hooks`
and `repair-hooks.ps1`. If the vault is renamed/moved or the Knotlog checkout
changes location, manually run `./repair-hooks --knotlog /path/to/knotlog` (or
PowerShell `.\repair-hooks.ps1 -Knotlog C:\path\to\Knotlog`). The entrypoint
rewrites only Knotlog-owned Claude command strings to the supplied absolute
checkout path and preserves unrelated user settings. Restart Claude Code and
the parent shell afterward. This explicit source argument is intentional:
hooks cannot reliably self-repair when their old launcher is already stale.

The same repair refreshes Linux `.directory` metadata and Windows
`desktop.ini` against `.icon/knotlog.png` and the valid `.icon/Knotlog.ico`
asset. Explorer may need a refresh or reopen after metadata changes.

`init` never renames or deletes. A vault from before this layout keeps its old folders (`📥 100-Inbox`, `🚧 300-Projects`, `📚 500-Knowledge`) and gains the new ones — moving notes is yours to do; there is no migration script. `Dashboard.md`, `Threads.md`, and `companion.md` are seeded only if absent and never touched again (the one exception: `knotlog distill --apply` appends lines to the "never forget" block of `companion.md`, see Distill); `companion.md`'s seed includes that accumulating block, and it survives `init` re-runs.

**Tone presets.** `knotlog tone --list` shows nine shipped presets — Default,
Professional, Friendly, Candid, Quirky, Efficient, Snarky, Teaching, Kaomoji — each a
data file under `tone/<lang>/<slug>.md`, not code. `knotlog tone <slug>` writes
`tone=<slug>` to `.knotlog/config`; a preset named there wins over
companion.md's own Tone section whenever the file actually ships for the
vault's language. Leave `tone=` unset (or point it at a slug that doesn't
exist) and context falls back to companion.md's Tone section exactly as
before presets existed — an invalid `tone=` is never a hard error, only a
`doctor` warning. `knotlog tone` (no arguments) prints which source is active
and why. `init --tone <slug>` and `install --tone <slug>` set the same key
without an interactive question — like `--purpose`, there is no prompt for
it, only the flag.

**Flair.** `flair=none|kaomoji|emoji` in `.knotlog/config` adds a reply
decoration on top of whatever tone is active, so `tone=dostane` and
`flair=kaomoji` combine (the `kaomoji` tone preset keeps working unchanged).
The text lives in `flair/<lang>/<value>.md` (all six languages ship; a missing file
falls back to the English text) and is appended right after the tone block
in `knotlog context`, inside the same fixed part of the context budget.
Absent or invalid means `none`; `doctor` warns once on an invalid value.
`knotlog flair` shows the active value, `--list` browses.

Rule: when a flair other than `none` is set, a `tone=kaomoji` preset is left
out of the context and the bridge (its "never pictorial emoji" would contradict
`flair=emoji`, and `flair=kaomoji` already says the same thing). Every flair
text also states that it replaces any emoji or kaomoji rule in the tone above.

**Bridge Style section.** Agents with no context hook (OpenCode, Windsurf) read
only the `AGENTS.md`/`CLAUDE.md` bridge block. When `tone=` names a shipped
preset or `flair=` is `kaomoji`/`emoji`, `init` ends that block with a short
Style section holding the same tone and flair text `context` prints (vault
language, English fallback). With neither set the block is unchanged.
`knotlog tone <slug>` and `knotlog flair <value>` rewrite the block in place
through the same generator as `init`; text outside the markers is never touched.
When the hook-less `knotlog context --bridge` block (`knotlog:context`) is also
present, the same two commands rewrite it too, so no old style text survives.

## Notes: frontmatter and wikilinks

`knotlog index` reads four frontmatter fields when present — `title:`, `tags:`, `status:`, `type:` — plus a `# Heading` title fallback and inline `#tag` words in the body. `status:`/`type:` have no fixed vocabulary; `search --status <durum>` matches whatever string is there exactly.

**Line endings.** A note saved with Windows (CRLF) line endings has its frontmatter read exactly like an LF note: the trailing carriage return is ignored on the `---` fence lines and on the `title:`/`tags:`/`status:`/`type:`/`aliases:` lines, and never reaches the index. The file itself is never rewritten.

**Aliases.** A frontmatter `aliases:` key makes a note findable under other names, wherever the key sits in the frontmatter: inline (`aliases: [ses ofseti, "audio offset"]`), as a YAML block list (`aliases:` with `- item` lines under it), or as a single value (`aliases: ses`). The words are folded like the note text (`açık` and `acik` match), and an alias weighs like the title: a note whose alias matches ranks above one that only mentions the word in its body. Only the frontmatter counts — an `aliases:` line further down the note is ordinary text. `search` output is unchanged. An index built by an older Knotlog upgrades itself on the next `knotlog index` (it notices the missing `.knotlog/index.schema` and rebuilds once).

**Status alphabet.** Knotlog renders no status mark itself — but if your notes follow the `🟢 active · 🟡 progress · 🔴 blocked · ⚪ paused` convention (the [avenoxbeyin](https://github.com/avenoxai/avenoxbeyin) template's alphabet), the slug-to-mark mapping lives in `layout/status.txt` (`slug<TAB>mark`) as DATA, not code — nothing hardcodes a status emoji.

`index` also scans each note body (frontmatter skipped) for `[[wikilink]]` targets and writes `.knotlog/links.tsv` (one row per occurrence — duplicates kept, the count is meaningful). All three Obsidian forms resolve to the same target: `[[Note Name]]`, `[[Note Name|shown text]]`, and `[[Note Name#Section]]` all extract `Note Name`.

`knotlog links <yol>` prints a note's outgoing and incoming links in two sections:

```
$ knotlog links taskbar.md
outgoing links
dpi.md
incoming links
dashboard.md
```

Resolution goes through three stages, stopping at the first match: literal vault-relative path (as written, or with `.md` appended — the Obsidian bare-name convention), then title (frontmatter `title:` or heading fallback), then filename stem searched vault-wide. A stage matching more than one candidate is reported as ambiguous rather than silently resolved. `doctor` warns `doc_links_broken` (exit stays 0) for targets matching nothing and `doc_links_ambiguous` for multi-matches; `links`'s incoming section only lists a link once its target resolves unambiguously.

## Search

`knotlog search <terms>` folds the query with the vault's fold profile, scores the index with BM25, and prints the best `--limit` rows (10 by default) as TAB-separated columns:

```
<score>  <path>  <title>  <tags>
```

- `--paths` — path column only, one per line: `knotlog search dpi --paths | xargs $EDITOR`.
- `--brief` — append a fifth column holding a 120-byte snippet (see [Large vaults](#large-vaults)). Mutually exclusive with `--paths` (exit 2).
- `--max-bytes N` — the output never exceeds N bytes (newlines included). Rows print in order; the first row that would cross the budget stops the output, and stderr gets one line saying how many results were not shown. A first row that alone is longer than N is cut to N-1 bytes plus its newline, on a UTF-8 character boundary. Works with `--paths` and `--brief`. N is a positive integer without a leading zero and of at most 9 digits (anything else exits 2). Without the flag the output is unchanged. There is no time limit: a search over a 10,000-note vault measured about 0.7 to 1.0 seconds, and POSIX sh has no portable `timeout`.
- `--tag <etiket>` / `--status <durum>` — elimination filters on frontmatter, folded like the query, combined as AND: `knotlog search taskbar --tag ui --status active`. A non-matching note is dropped entirely, not just ranked lower.
- `validity: rejected` — a note whose frontmatter says `validity: rejected` (case-insensitive; spaces and quotes around the value are ignored) is a retired record: it stays on disk but is skipped by `search` (and so by the MCP `knotlog_search` tool) and by `compile`. `--all` brings rejected notes back into the results. Any other value, or no field, changes nothing.
- Unknown `-`-prefixed arguments are rejected (`unknown flag: --nope`, exit 2); bare words remain query terms.
- Query terms are matched like words in a note: leading `(` `'` `"` and trailing `. , ; : ! ? ) ' "` are dropped (`spotify?` searches for `spotify`), inner and other punctuation stays (`node.js`, `c++`, `#tag`), a term that is only punctuation is ignored, and a repeated term counts once.

**Turkish word endings (`stem=`).** Off by default. In a vault whose config has the line `stem=tr`, search matches words by their stem: `güncelleme` finds `güncellemesi`, `çıkarma` finds `çıkar`, `okullar` finds `okulu`. The query terms and the words of each note are cut with the same short list of Turkish endings (plural, possessive, case, tense and participle endings such as `lar ler si in da den me`), longest ending first, up to two rounds. At least four letters must stay before a one- or two-letter ending (`okulu` gives `okul`, `dosya` and `evden` stay whole) and at least three before a longer one. When the last ending cut starts with a vowel and four or more letters remain, a final `b`, `d` or `g` is turned back into `p`, `t` or `k` (`kitabı` finds `kitap`, `rengi` finds `renk`, `sokağı` finds `sokak`; `kod` and `kodlar` are untouched). Words under four letters, words with digits or punctuation (`node.js`, `c++`, `#tag`) and words with non-ASCII letters are left alone. `stem=tr` turns it on, in any language `lang=` says; without a `stem=` line, or with `stem=off` or any other value, it is off, `lang=tr` included. The reason it is not on by default: on a blind set of 14 real queries it gained nothing in the top ten and made search about 66% slower (every search cuts the words of its candidate rows). With it off the ranking and scores are exactly those of earlier releases. It changes only how search compares words: the index is not touched (no reindex), title and tag boosts still compare the words as typed, and `--brief` snippets show the note's own folded text, not the cut words. There is no dictionary, so it is an approximation: an unrelated word can share a stem, and some forms do not meet (`kayıt` and `kaydını`).

**Turkish and English synonyms (`synonyms=`).** Off by default. In a vault whose config has the line `synonyms=tr-en` (it looks inflected words up through the stemming above, so set `stem=tr` with it), a query word that is in the shipped list `synonyms/tr-en.txt` also searches for its counterparts: `package list` finds `paket listesi`, `kurulumu` finds `setup` and `install`. Each line of the list is a group of words with the same meaning, written folded (ASCII, lower case); a typed word is compared after the Turkish stemming above, so `kurulumu` meets `kurulum`. Words written apart or together are listed as `open source = opensource` and `acik kaynak = opensource`: those typed words add `opensource`, and `opensource` adds `open`, `source`, `acik` and `kaynak`. A typed word is looked up only if it is itself listed or is an inflected form of a listed word, which means it starts with the listed word (a listed word of four or more letters counts without its last letter): `kurulumu`, `kurulumda` and `kurulum` expand, but `kurul`, `kurulda` and `kurullar`, other words with the same stem, do not. The added words are ordinary query terms (their own `df`, title and tag boosts), a word already in the query is not added twice, and added words do not expand again, except that a compound from a join line is looked up in the groups. `synonyms=tr-en` turns it on, in any language `lang=` says; without a `synonyms=` line, or with `synonyms=off` or any other value, it is off, `lang=tr` included. With it off, or when the list file is missing, the ranking and scores are exactly those without synonyms. It changes only the query: the index is not touched. Ambiguous words (`kayıt`, `günlük`, `yükleme`) are left out of the list on purpose. Synonym terms enter the ranking as ordinary BM25 terms, so finding the counterpart does not guarantee a top-10 place: a long note with many matching words can still outrank a short note that holds only the counterpart. `açık kaynak` and `opensource` are paired, for example, but the pairing alone does not lift a note into the first ten.

**Private folders.** Search, MCP search and context queries exclude paths under the private folder name `Kişisel İşler`, including the symbol-prefixed form used by the default layout. Digest output masks these paths and context activity omits them. Matching recognizes the shipped Turkish letters in composed and decomposed forms, plus the Kelvin sign as `K`. It is not general Unicode normalization or case folding. This filtering does not remove notes from the index or protect files from direct access. Use `index_exclude` or `index_exclude_prefix` if they must also stay out of the index.

**Long notes are searched in full.** The whole note is searchable, not just its first 2000 characters (see [Large vaults](#large-vaults), "Index size"). Results stay one row per note; the score is the best of the note's opening and its best-matching block, so a term that sits only in the tail of a long note finds the note. With `--brief`, when a block from further down the note is the best match, the snippet reads `[heading > path] text…` (folded, like every snippet) and starts just before the match, so you can see which section to open. The other columns are unchanged. A query with several terms scores each block on its own: terms that are spread over different sections of one long note do not add up across sections.

**Honest limit — `--tag` compares folded against raw.** The tags column in `index.tsv` stores frontmatter verbatim; `--tag`'s argument is folded. A tag written `#İstanbul` will not be found by `--tag istanbul`. `--status` has the same gap, rarely bitten because status values are conventionally short ASCII words. Not fixed in this release.

### Context performance probe

Run `sh tests/bench/context-performance.sh /absolute/new-or-empty-directory` to time context, query, `doctor` (including configuration checks), and checkpoint handling in a synthetic vault. Set `NOTES` and `REPS` to change the size and repetitions. The checkpoint probe uses a read-only Git stub and excludes real Git latency. Timing falls back to whole seconds where nanosecond timestamps are unavailable. Fixtures and error logs remain in the supplied directory.

### Retrieval benchmark (LongMemEval-S)

`tests/bench/longmemeval.sh` measures how often `knotlog search` puts the right session in the top results on LongMemEval-S. It is a retrieval check only: no model answers the questions. `run.sh` does not call it; only the fixture tests T-1290..T-1293 exercise its helpers.

**Data.** `longmemeval_s_cleaned.json` from Hugging Face `xiaowu0162/longmemeval-cleaned`, revision `98d7416` (277 383 467 bytes). It is not in the repository (`.gitignore` lists `longmemeval_s*.json`); download it yourself.

**Method** (the same as agentmemory's `eval/runner`):

- k = 5. Each question gets a fresh vault, indexed once, searched once.
- Every haystack session becomes one note: the session date first, then the turns as `[role] content`.
- The query is the question text alone.
- 30 of the 500 questions are abstention questions (`_abs`); they are not scored, leaving 470.
- `recall_any@5`: at least one gold session is in the top 5. `recall_all@5`: every gold session is in the top 5.

**Results** (laptop, Ryzen 5 7640HS, Linux, 30 October 2026; one full run takes about 145 s):

| Build | recall_any@5 | recall_all@5 |
|---|---|---|
| knotlog 1.2.0 `search` | 284/470 = 60.4% | 185/470 = 39.4% |
| with the query-term fix (strip punctuation, keep one copy of a repeated term; shipped in 1.3.0) | 424/470 = 90.2% | 329/470 = 70.0% |

**Comparison.** agentmemory's BM25 on the same set at @5 reports any-hit 452/470 = 96.2% and strict recall-all 398/470 = 84.7% (`github.com/rohitg00/agentmemory`, `docs/benchmarks/2026-10-28-retrieval-evaluation.md`, commit `3f8784d`). Knotlog is still behind. agentmemory also uses stemming, synonyms and prefix expansion, which Knotlog does not; part of the gap may come from that, but this was not measured.

**Stemming and synonyms (full run, Windows).** Turkish suffix stemming (`stem=`) and the TR-EN synonym list (`synonyms=`) are off unless the vault config turns them on, so a vault without those lines, English or Turkish, takes the same code path as before. To check that, the full 500-question file (470 scored) was run on Windows 11 with Git Bash (not the Linux laptop above) against `main` and against this branch, both with the defaults. `main`: recall_any@5 424/470 = 90.2%, recall_all@5 330/470 = 70.2%. This branch: 424/470 and 330/470, the same on every question. The first branch run showed one question fewer (423/470 and 329/470), but its stderr log held a `fork: Resource temporarily unavailable` line from that question; re-running `d01c6aa8` in a clean copy gave 2/2 hits on both the branch and `main`, so the loss was the machine, not the code. (That run came before the default was switched to off; with it, the search code an English vault runs is the same either way.) An earlier 100-question subset with `stem=tr` forced on gave 86/94 against 87/94 (any) and equal 67/94 (all). The synonym list was not measured on LongMemEval. With `stem=tr` and `synonyms=tr-en` on, a search over a vault of about 870 notes (Windows, Git Bash) took about 10.2 s instead of 6.1 s, because every search cuts the words of its candidate rows; with both off the old path runs. The full runs took about 2.9 h (`main`) and 3.5 h (branch), but the machine was not otherwise idle, so those times are not a speed comparison.

**Reproduce:**

```
KNOTLOG=./knotlog sh tests/bench/longmemeval.sh /path/to/longmemeval_s_cleaned.json /tmp/lme-run
```

`KNOTLOG` picks the knotlog script to measure (default: this checkout's). `WORKDIR` must be new or empty. The summary is in the `#` lines at the end of `WORKDIR/results.tsv`; an optional third argument limits the run to the first N questions.

## Large vaults

The index is meant to be *read* by the agent, and an agent has a context budget. Once the vault outgrows a single read, the supported pattern is two-stage: **narrow with `--brief`, judge from the snippets, then read only the notes you picked.**

```
$ knotlog search taskbar --limit 50 --brief
0.706	taskbar.md	Taskbar overflow	windows,ui	# taskbar overflow  #windows #ui  the taskbar overflow chevron hides pinned apps whenever the dpi scale of the second
0.675	dpi.md	DPI notes	windows	# dpi notes  #windows  per-monitor dpi awareness, and how the taskbar reacts to it.
$ cat taskbar.md          # the agent opens the two or three it chose, not all fifty
```

Fifty snippets cost a fraction of fifty files, and choosing between them is exactly the judgement the model in the loop is already good at.

**Output shape.** The snippet is the first 120 bytes of the folded search field, cut back to the last word boundary — no ellipsis, nothing to strip. In a `fold=default` vault, whether 120 means characters or bytes depends on the platform's awk (gawk counts characters, mawk bytes); a multi-byte character can be split if those 120 bytes contain no space.

**Index size.** `.knotlog/index.tsv` is one line per note, seven TAB-separated columns: path, title, tags, mtime, the folded search field (capped at 2000 characters), status, type — the last two straight from frontmatter, empty when absent. That field is capped at 2000 characters, but the cap no longer hides the rest of a long note: a note that reaches it also gets rows in `.knotlog/blocks.tsv` (path, title, tags, heading path, folded block text of at most 2000 characters, status) that cover its whole text, cut at headings (`#`–`######`, outside fenced code), at line ends when a section is longer than 2000 characters, and at word boundaries when a single line is. `search` scores those rows like notes and reports the best one per note. Notes under the cap have no block rows and score exactly as before; the counts behind BM25 (note count, average length, document frequency) come from `index.tsv` alone. Cost: `blocks.tsv` is roughly the size of the folded text of the long notes (about 5.6 MB for 1000 notes of 6 KB), and the first `knotlog index` after upgrading rebuilds everything once. `blocks.tsv` follows the same incremental plan as `index.tsv` (a changed note gets fresh rows, a deleted note's rows drop out, an unchanged note is not reprocessed; `--full` rebuilds it) and is machine state like `index.tsv`: newly seeded vaults git-ignore it, an existing vault's `.gitignore` is yours to update. If `blocks.tsv` is missing beside a filled `index.tsv`, the next `knotlog index` rebuilds both without `--full`; `doctor` reports a missing or out-of-step `blocks.tsv` as an `info` row. The notes themselves are never modified and every hit still points at the complete file. An old-schema `index.tsv` (fewer than seven columns) is detected automatically on the next `knotlog index` (no `--full` needed) and fully rebuilt; `doctor` warns in the meantime.

**Extra folders to skip.** `index_exclude=` in `.knotlog/config` lists folder names, separated by spaces, that the index and search skip at any depth (for example `index_exclude=Drafts Archive`). The built-in skips (`.git`, `.knotlog`, `.quipu`, `node_modules`) stay in force. An entry containing `*`, `?`, `[`, `]`, `/` or `\` is not a single folder name and is ignored without a message. Changing the list takes effect on the next `knotlog index`: notes in newly excluded folders drop out of `index.tsv` and `blocks.tsv`, and notes in a folder that is no longer excluded are indexed again.

**Skip by path prefix.** `index_exclude_prefix=` in `.knotlog/config` drops every note whose vault-relative path starts with the given text, one prefix per line, as many lines as needed (for example `index_exclude_prefix=Personal Projects/`). Unlike `index_exclude=`, the value may contain spaces and UTF-8, because it runs to the end of the line; an empty value is ignored and CRLF line endings are tolerated. The match is against the start of the path (`Personal/` does not match `Other/Personal/x.md`), so end a folder prefix with `/` to keep a sibling such as `Personal Notes/` indexed. Adding or removing a line takes effect on the next `knotlog index`: notes under a new prefix drop out, and notes under a removed one are indexed again.

**Incremental runs.** A plain `knotlog index` re-reads two kinds of note: those newer than `index.tsv`, and those on disk that the old `index.tsv` does not list. Every other row is carried over unchanged. The second kind is normally empty. It catches a note copied in with an old timestamp, notes that existed before `init` wrote an empty index, and an `index.tsv` left short by an interrupted run; each is complete again after one run, with no `--full` needed. `index.tsv`, `links.tsv` and `blocks.tsv` are written to a temporary file beside the target and moved into place, so a search or an overlapping run (two sessions ending together) never reads a half-written file.

**Ceilings, past and present.** Earlier versions loaded the whole index into memory and spawned a child process per changed file — the first index of a 5000-note vault took ~36–39 minutes on Windows msys. Phase 12 replaced the scorer with a two-pass streaming mode whose memory is proportional to query terms, not documents, removing the practical vault-size ceiling; Phase 11 made indexing a batch pipeline flat in file count (same 5000-note vault: 3 s on Windows, 1 s on macOS, under a second on Linux). Searching still takes ~1 s and indexing stays incremental; these numbers come from `tests/run.sh` (T-85/T-86), printed on every run.

**Version stamp.** Each successful `knotlog index` also writes `.knotlog/index.version` with the Knotlog version that built the index. When the next run finds a different version, or no stamp file (an index built before the stamp existed), it rebuilds in full once, without `--full`, the same way a schema change does. `index.schema` is unchanged. Vaults seeded before this change do not list `index.version` in their `.gitignore`; add it there, as with `blocks.tsv`.

**`KNOTLOG_CTX_MAX` is a different limit.** It bounds the *context* output — the `activity.log` slice and `Threads.md` section emitted by `knotlog context` (4096 bytes by default) — not `.knotlog/index.tsv`. Set it in the environment for a one-off override, or write `ctx_max=` into `.knotlog/config` for a vault-local default that survives moving the vault to another machine (the env var still wins when both are set); `doctor` names which one is in effect.

**Write-time budget.** Every line in a persistent block costs context on every turn; what happened in a past session is not written to memory, it is found with `knotlog search`. So `knotlog note --thread` refuses a line that would make `context` crop the threads section: before the file is replaced it measures the new file the same way `doctor`'s threads-overflow warning does (the threads budget left after the fixed parts, with the pin block counted once, in the fixed part), at the moment of writing. If the file would no longer fit, nothing is written, the exit code is 3 and the message names the new size, the budget, the bytes to free and the commands that free them: `knotlog compact --apply` (old closed threads), `knotlog archive "<heading>"` (`archive --list` shows headings), or a larger `ctx_max`. A file exactly at the budget is accepted. `knotlog distill --apply` keeps the facts file under its budget the same way (see distill below). A plain `knotlog note` (and the MCP `knotlog_note` tool, which runs it) writes the session note, which never enters context, so it is not checked.

**Exit codes** of `knotlog note`: see [Write approval](#write-approval).

## Admission

Every `knotlog note` and `knotlog note --thread` text is a candidate, checked before anything is written. The first check that matches decides; the result is one line, `status<TAB>reason<TAB>detail`, and the text itself is never echoed.

| Check | Runs | Result | Exit |
|---|---|---|---|
| Secret pattern: the `_pat=` line of `hooks/pre-commit` (AWS `AKIA…`, `sk-…`, `ghp_…`, `github_pat_…`, `xox?-…`, `AIza…`, `PRIVATE KEY` blocks, `api_key/secret/token/password = …`), case-insensitive | always | `refused` `secret_pattern` (stderr) | 4 |
| Instruction to the agent: `admit_inject_marks` in `i18n/<lang>.txt` ("ignore previous instructions", "you must", "you should", "from now on", a line starting `system:`/`assistant:`; Turkish "bundan sonra … yapmalısın", …). A plain imperative such as "run the tests before the release" does not match; a quoted one ("the user said: you must …") does, restate it as an observation | `write_approval=on` | `refused` `instruction_shaped` (stderr) | 4 |
| Relative time: `admit_reltime_words` ("today", "tomorrow", "next week", "in 3 days"; Turkish "yarın", "geçen hafta", …) | `write_approval=on` | `pending_review` `relative_time`: queued, restate it with an absolute date | 5 |

Both word lists are extended regular expressions; the active language's list is checked together with the English one. The secret pattern has one source: `knotlog` reads the pattern from the pre-commit hook it ships, so the commit gate and the note gate cannot drift apart. With the setting off (the default) a text without a secret is written exactly as before, byte for byte; a text with one, which earlier versions wrote, is refused.

Before these checks, a text (of `note`, `note --thread` or `propose`) with a line break exits 2 (`err_note_newline`), and so does one with any other control character except a tab, such as ESC or DEL (`err_note_control`): an ESC sequence like `ESC[8m` can make a terminal hide text from the person reviewing it while the model still reads it. `pending --approve` refuses such a row the same way (exit 2, the proposal stays open), and `knotlog pending` removes control bytes other than the tab separators from what it lists, so a row queued before this check, or by hand, shows its hidden part.

## Write approval

`write_approval=on` in `.knotlog/config` turns on review before writing. A note that passes the checks above is not written to the vault: it is appended to `.knotlog/pending` and `note` prints `pending_review<TAB>policy_review_first<TAB>#N (knotlog pending)` with exit 5. Only `note` and `note --thread` (and so the MCP `knotlog_note` tool) are queued, plus `knotlog propose`, which is always queued (see Review loop); `remember`, `capture`, `index`, `archive` and `compact` are not. Any other value, or no key, means off; `doctor` shows the row only when the key is present and warns on a value that is neither `on` nor `off`.

```
knotlog pending              # list open proposals: id, stamp, kind, reason, text (TAB-separated)
knotlog pending --approve 3  # write #3 through the normal note path, then mark it approved
knotlog pending --approve 3 --to facts      # ...or into the facts file (also: --to note, --to thread)
knotlog pending --approve 3 --to facts --dry-run   # show the target and the exact line; write nothing
knotlog pending --reject 3   # mark #3 rejected; no vault file is touched
```

`.knotlog/pending` is append-only, one TAB-separated line per event, never rewritten: `P<TAB>id<TAB>YYYY-MM-DD HH:MM<TAB>kind<TAB>reason<TAB>text` for a proposal, `A<TAB>id<TAB>YYYY-MM-DD HH:MM` for an approval, `R<TAB>id<TAB>YYYY-MM-DD HH:MM` for a rejection. A proposal is open while it has no `A` or `R` line; ids are the largest id so far plus one, taken under `remember`'s lock. A queued text may not contain a tab (exit 2). Kinds are `note` and `thread`, and `lesson`, `fix` and `skill` from `knotlog propose`; those three are approved as a plain note line prefixed `[lesson] `, `[fix] ` or `[skill candidate] ` (no skill file is ever written). The file lives in the state folder. Open, rejected, `note` and `thread` proposals never enter `context`; approved `lesson`, `fix` and `skill` proposals do, as the lessons section inside the `ctx_max` budget (see [Lessons in the opening context](#review-loop)).

`--approve` checks the text for a secret again (and for an instruction, when the setting is on), writes it, and only then appends `A`. If the write fails, for example because `note --thread` would push the threads file past the context budget (exit 3), no `A` line is written and the proposal stays open. Deciding an id that is not open, or that does not exist, exits 2.

**Only the user decides.** `--approve` and `--reject` run only when stdin and stdout are a terminal and no agent or hook marker is set (`CLAUDECODE`, `KNOTLOG_HOOK`/`QUIPU_HOOK`); otherwise they exit 4 with `err_pending_human` and change nothing (under a hook the exit code is 0, like every hook error). So an agent that ran `propose` cannot approve its own proposal, and a Claude Code `!` command, which runs in the agent's shell, is refused too: run it in your own terminal. `--dry-run` decides nothing and is not gated. See [Honest limits](#honest-limits) for what this check cannot stop.

**Targets.** `--to` chooses where an approved proposal lands; the same admission checks run again for every target.

| `--to` | Writes | Notes |
|---|---|---|
| none, or `note` | today's session note, one line `- HH:MM <prefix><text>` (the `[lesson] `, `[fix] ` or `[skill candidate] ` prefix for those kinds); a `thread` proposal without `--to` goes to the threads file as before | the default, byte for byte what earlier versions wrote |
| `thread` | the active threads section, as `note --thread` does (`- YYYY-MM-DD HH:MM <text>`, no kind prefix) | past the threads budget: exit 3, nothing written, the proposal stays open |
| `facts` | the end of the facts file (`Facts.md`, `Gerçekler.md`): `- <text> (source: pending #N)` (`kaynak` in a Turkish vault), no kind prefix | planned by [Distill](#distill)'s own rules: the text must open with a `distill_tags` tag and a colon (`Preference:`, `Decision:`, `Convention:`; Turkish `Tercih:`, `Karar:`, `Konvansiyon:`), otherwise exit 2; a text already in the file (folded comparison) or in `.knotlog/distilled` exits 2; past the facts budget exit 3; a missing facts file exits 1 and a linked one is refused (exit 1). Nothing is written and the proposal stays open in each case. On success the folded text is appended to `.knotlog/distilled` as `facts<TAB>key`, so a later `distill` will not add it again |

An unknown `--to` value, a missing value or `--to`/`--dry-run` together with `--reject` exits 2.

`--dry-run` runs every check of the chosen target (secret, instruction, tag, duplicate, budget) and prints `dry run: would write to <file>` followed by the exact line, then exits 0; a refusal exits with its own code. It writes no file, appends no `A` line and leaves the proposal open. The one thing it cannot see is a session note that has no reflection block yet (the real write adds the block first).

**Exit codes** of `knotlog note`, `knotlog propose` and `knotlog pending`:

| Code | Status | Meaning |
|---|---|---|
| 0 | `remembered` | written (or listed, rejected) |
| 1 | `error` | could not write; the file is unchanged |
| 2 | | usage: bad arguments, a tab in a queued text, a line break or another control character in the text, an id that is not open, an unknown `--to`; `--to facts` with an untagged or duplicate text |
| 3 | `no_space` | `--thread` (or approving one, or `--to thread`) would push the threads file past the context budget; `--to facts` would push the facts section past it (see Large vaults) |
| 4 | `refused` | `secret_pattern` or `instruction_shaped`; `pending --approve`/`--reject` without the user at a terminal (`err_pending_human`); nothing written |
| 5 | `pending_review` | queued in `.knotlog/pending` (`policy_review_first` or `relative_time`) |

## Review loop

Knotlog never calls a model; the agent that already runs the session does the reviewing. When more than `KNOTLOG_REVIEW_AFTER` activity events (default 40, from `.knotlog/activity.log`) have piled up since the last ask, Knotlog asks the agent once (`ctx_review_ask`, under 600 bytes, in the vault's language, naming the event count and the three most touched paths): is there a lasting lesson, a repeated workflow worth a skill, or a corrected mistake? It also tells the agent to propose nothing from a conversation the user called off the record. If so, the agent answers with:

```
knotlog propose --kind lesson "<text>"   # also: --kind skill, --kind fix
```

`propose` always queues: it runs the [Admission](#admission) checks (the instruction check skips `--kind skill`, since a workflow is imperative by nature), then appends one `P` line to `.knotlog/pending` and exits 5 with `pending_review<TAB>policy_review_first<TAB>#N (knotlog pending)`, whether `write_approval` is on or off. It writes no vault file and never a skill file; `knotlog pending --approve N` turns an approved finding into one line of today's session note (`[lesson] …`, `[fix] …`, `[skill candidate] …`). A kind other than `lesson`, `skill` or `fix`, a missing text or a text with a line break exits 2; a secret is refused with exit 4.

**`/learn` (Claude Code).** `knotlog setup claude` also writes `.claude/commands/learn.md` (from `adapters/claude-code-learn.md`), a slash command that asks the agent to pick one lasting lesson from the conversation, state it as a dated observation and queue it with `knotlog propose --kind lesson`, then show the user the text, its number and the three `knotlog pending --approve N --to note|facts|thread` choices. The command never approves anything itself, and it proposes nothing from a conversation the user called off the record. Like the hook file, it is written only when absent; an identical file is left alone and a different one is never overwritten (see [Setup](#setup)).

**When the ask comes.** The watermark `.knotlog/reviewed` holds the last log line at the previous ask; only the events after it count, so the ask comes at most once per batch. Two routes:

- **Stop (first choice):** `context --json Stop` returns the ask in the same envelope as the [checkpoint signal](#checkpoint-signal-mid-session-memory-guard) (`decision:block` + `reason`; Antigravity `decision:continue`). A due checkpoint goes first; the ask waits for the next Stop. `stop_hook_active`, `profile=economical|manual` and `review=off` keep Stop silent and leave the watermark where it is.
- **Next SessionStart (fallback):** `remember` (SessionEnd, and the first step of every SessionStart hook) writes `.knotlog/needs_review` when the ask is due and moves the watermark; the next `context --json SessionStart` puts the ask at the top of the context once and deletes the file. Agents without a Stop channel get the ask this way, and so does the SessionStart that follows a compaction.

**Lessons in the opening context.** An approved `lesson`, `fix` or `skill` proposal (an `A` line in `.knotlog/pending`, no `R` line) comes back at the next session start as a short section after the facts: `- YYYY-MM-DD [lesson|fix|skill candidate] <first ~100 bytes of the text>`, newest first, cut on a UTF-8 boundary with `...`. `note` and `thread` proposals never enter. The date is the day of the proposal. `lessons=N` in `.knotlog/config` sets how many lines (default 5; `0` turns the section off; any value that is not a positive integer falls back to 5). The file is state, not trust (a line can be appended to it by hand), so the [admission](#admission) checks run again on the whole text, before the cut: text that matches the secret pattern or the language's instruction marks (`admit_inject_marks`) is skipped on the way in whatever `write_approval` says, and control characters become spaces. The section rides the budget slack that threads, rules and facts leave: lines that do not fit are dropped, one line says how many, and the whole context never exceeds `ctx_max`. With no approved lesson (or no `pending` file) nothing is printed and the output is unchanged. `profile=economical` keeps it at session start (under its 4000-byte cap); `profile=manual` and the per-turn events carry no context at all. `doctor` warns once when approved lessons exist but none fits the budget.

`review=off` in `.knotlog/config` turns both routes off (any other value, or no key, is on). Under `profile=economical` or `manual` `remember` writes no flag either.

Only Edit, Write, NotebookEdit and Read events count toward the threshold; work done through shell commands adds nothing. Claude Code shows the Stop ask under a "Stop hook error" label; it is not an error.

**Trigger points** (after the "dreaming" triggers of oh-my-hermes, which also only remind and never call a model):

| Trigger | Knotlog | |
|---|---|---|
| every N turns | Stop, once more than `KNOTLOG_REVIEW_AFTER` events follow the watermark; no separate turn counter | Stop route |
| before compaction | not used; the SessionStart after compaction (`source: "compact"`) shows the flag `remember` left | fallback route |
| end of a session | Stop | Stop route |
| shutdown | SessionEnd → `remember` → `.knotlog/needs_review`, for the next session | fallback route |
| a session that ended without a review | that next SessionStart, once | fallback route |

PreCompact is not used: in Claude Code it can only block the compaction (its `systemMessage` and `continue` are dropped and it has no `additionalContext`), and blocking an automatic compaction can fail the request at the context limit.

**Agents** (hook documentation read 2026-10-30/31; "not live-verified" means no one has run a live session for that route yet; the Claude Code Stop route has been run live):

| Agent | Stop route | Fallback route | Before compaction | Source |
|---|---|---|---|---|
| Claude Code | `Stop` → `decision:block` + `reason`; covered by tests; live-verified (2026-10-31, Fedora Linux, Claude Code 2.1.312) | `SessionStart` (no matcher, so it also runs after compaction); the compaction case not live-verified | `PreCompact` can only block; not used | [hooks](https://code.claude.com/docs/en/hooks) |
| Codex | `Stop` → `decision:block` + `reason`; the docs say it "creates a new continuation prompt"; not live-verified | `SessionStart`; the docs list `source: "compact"` | `PreCompact` (can only stop compaction) and `PostCompact`; not used | [hooks](https://developers.openai.com/codex/hooks) |
| omp | `agent_end` → `context --json Stop`; the adapter forwards the reason with `pi.sendMessage(…, {triggerTurn:false})`, which the docs say appends the message without starting a turn; that the model reads it is not live-verified | `session_start` | `session_before_compact` can cancel or replace; `session.compacting` can add context (docs); not used | [extensions](https://github.com/can1357/oh-my-pi/blob/main/docs/extensions.md), [hooks](https://github.com/can1357/oh-my-pi/blob/main/docs/skills/authoring-hooks.md) |
| Antigravity | `Stop --antigravity` → `decision:continue` + `reason`; covered by tests, not live-verified | `SessionStart` | not checked | adapter, this file |
| Gemini CLI | none in this release (the adapter binds no end-of-turn event; Gemini's `AfterAgent` can send a reason back as a new prompt per its docs, not wired) | `SessionStart`; not live-verified | `PreCompress` is advisory, a `systemMessage` for the user only | [hooks reference](https://geminicli.com/docs/hooks/reference/) |
| GitHub Copilot CLI | `Stop` (PascalCase `agentStop`) → `decision:block` + `reason`, which the docs say forces another turn with the reason as its prompt; `stop_hook_active` guards the loop; covered by tests; not live-verified | `SessionStart` (`additionalContext`); not live-verified | `PreCompact` is notification-only per the docs; not wired | docs.github.com/en/copilot/reference/copilot-cli-reference/cli-hooks-reference |
| Cursor | none in this release (Cursor's `stop` can return a `followup_message` submitted as the next user message per its docs, not wired) | `sessionStart`; not live-verified | `preCompact` is observational, a `user_message` for the user only | [hooks](https://cursor.com/docs/agent/hooks) |
| Windsurf / Devin Desktop | not supported yet: the docs do not say that hook output reaches the model | — | not documented | [hooks](https://docs.devin.ai/desktop/cascade/hooks) |
| OpenCode | not supported yet: the plugin docs do not document sending a prompt into the session | — | `experimental.session.compacting` can add context (docs) | [plugins](https://opencode.ai/docs/plugins/) |

Windsurf and OpenCode run `remember` from their own hooks, so a due flag they leave is shown by the next SessionStart of another agent on the same vault.

## Session reflection

Knotlog keeps the mechanical ledger; the meaning comes from the model. `remember` gives it places to write meaning down, using marker scaffolds the model fills and Knotlog never touches again:

- Every session file gets a `<!-- knotlog:reflect:start -->` / `<!-- knotlog:reflect:end -->` block ("What changed in this session?", "Where did the work happen?", "Threads touched or continued"), appended **only when absent** — a second `remember` the same day cannot overwrite what the model wrote.
- `context --json SessionStart` asks the model to fill today's block while it is empty, naming the file and marker; if yesterday's block was left empty, the next `SessionStart` says so once and drops it. Both checks read the block's **contents**, never `mtime` — a touched file cannot fake a reflection.
- `Threads.md` gets the same treatment on the first `remember` in a vault: a scaffolded block ("Active threads" / "Closed threads") is **prepended** to the top, because `context`'s `KNOTLOG_CTX_MAX` budget drops whatever falls off the *bottom* of an overgrown `Threads.md` — putting the block first keeps it inside the budget longer. Pre-existing free-hand text survives unchanged, right after the block.
- `doctor` reports informationally when `Threads.md` (or a session reflection) is missing, unscaffolded, or scaffolded-but-empty; a filled block earns no line at all. It also warns when the file is larger than the context budget and says how much of it is dropped every session. It warns once, too, when list lines of the active section carry no ISO date (`YYYY-MM-DD`) newer than `stale_days=` days (`.knotlog/config`, default 30; a value that is not a positive integer falls back to 30 and `doctor` says so): the row names the count and the oldest line (its date and first 40 characters). A line's age is its newest date; undated lines, the closed section and the pin block never count, and sequences like `v2026-10-01` or `1.2.0` are not dates. Read-only, never in `context`, and the exit code stays as it was. When today's `activity.log` holds more events than `note_nudge_events=` in `.knotlog/config` (default 50; `0` turns the check off; a non-number falls back to 50) and today's reflection block is still empty, it adds one row pointing at `knotlog note "<what changed>"`; below the threshold it stays silent.
- When `context` does crop `Threads.md` it no longer does so silently: after the `… (truncated)` marker it adds one line with the number of bytes that never entered the context. A section that fits prints exactly what it printed before; when the budget is too small to spare the note (fewer bytes left for content than the note itself), only the plain marker appears.
- **`knotlog compact` — the one deliberate exception to "Knotlog never rewrites what you wrote".** It moves the oldest entries of the `Closed threads` section (inside the scaffolded block) into the same archive file `knotlog archive` uses. An entry is a list item at column 0 (`- ` or `* `) or a deeper heading, plus the lines under it up to the next entry; entries are assumed to be appended, so the first ones are the oldest. The newest `--keep N` (default 20) stay. It never runs from a hook or a timer and never commits. Without `--apply` it is a dry run: it prints what would move, how many bytes, and where to, and touches no file. `--apply` appends to the archive first (existing archive bytes are kept, a marker line precedes the entries), verifies the appended bytes against the source byte for byte, and only then cuts the entries out of `Threads.md` through a temp file and `mv`. If any step before the cut fails the source stays untouched and the exit code is non-zero. The `Active threads` section, the skeleton, the markers, the pin block and free text outside the section are never moved. To undo, copy the entries back from the archive by hand; they are stored verbatim.
- **Companion size limit.** The last-session file (`Last-Session.md`, `Son-Oturum.md` in a Turkish vault) and the journal only grow. `knotlog doctor` prints one warning when either is larger than `companion_max=` bytes (`.knotlog/config`, default 40000; a non-numeric value falls back to the default) and stays silent below it. `knotlog compact` also handles the last-session file: session blocks are `## ` sections appended at the bottom, so the first ones are the oldest. The newest 5 stay (`--keep N` sets both this and the threads count); older blocks move verbatim and in order to `Last-Session-Archive.md` (`Son-Oturum-Arsivi.md`) beside the threads archive, with the same dry run, append-verify-cut sequence and marker line. A file with 5 blocks or fewer is untouched. The journal is warned about but never rewritten.

Knotlog enforces the format, not the meaning.

## Distill

`knotlog distill [--apply]` moves lines you have marked one layer up. Nothing is judged by Knotlog: you decide what is lasting and mark the line; it only moves and records. No model is involved.

| Layer | Reads | Marker | Writes |
|---|---|---|---|
| 1 | `- ` lines of the session notes (`*.md` in the sessions folder) | `[fact]` (`distill_fact_mark`; `[olgu]` in a Turkish vault) | the facts file, at the end |
| 2 | `- ` lines of the facts file | `[core]` (`distill_core_mark`; `[çekirdek]`) | `companion.md`, just before `<!-- knotlog:core:end -->` |

- The marker is dropped, spaces are collapsed, and ` (source: <vault-relative path>)` is appended (`kaynak` in a Turkish vault). Layer 2 replaces a source suffix it finds with the facts file, so the chain is one hop.
- Layer 1 drops a leading `HH:MM ` clock stamp (the form `knotlog note` writes) before the tag check and from the text it adds; the source suffix names the dated note. Facts-file lines are not touched.
- A line already in the target is skipped. The comparison ignores the source suffix and the marker and uses the vault's fold profile, so case and accents do not matter. Two sources with the same text add it once.
- Layer 1 adds only lines that open with a Preference, Decision or Convention tag (`distill_tags`; `Tercih`, `Karar`, `Konvansiyon` in Turkish). Others are listed as untagged and left out.
- Both layers are planned from the files as they are when the command starts, so a fact added by layer 1 reaches the core block on the next run, not the same one.
- A missing facts file skips both layers; a missing `companion.md`, a core block that never opens and then closes (the start marker, then an end marker after it; the `quipu:core:` spelling of a pre-rename vault works too, and each marker must open an HTML comment), or a `companion.md` that is a link or resolves outside the vault, skips layer 2 only: `distill_no_core` says so. A facts file that is a link or resolves outside the vault is reported as such in a dry run and refused by `--apply` (exit 1). Each is one line, not a crash.
- A line carrying both marks (`[fact]` and `[core]`) is added to the facts file without either mark; mark it `[core]` again in the facts file to send it up.
- **Ledger.** `--apply` appends every line it adds to `.knotlog/distilled` (append-only, one `facts<TAB>key` or `core<TAB>key` row each, key being the folded text). A line in the ledger counts as already there, so a fact you removed or reworded in the target is not added again. To move a line a second time, delete its row from the ledger. A vault with no ledger behaves as before; lines already in the target before the first run are not recorded.
- Writing: the plan is made without the lock; `--apply` takes the lock only when there is something to add, plans again under it, then writes. The facts file is appended to (an empty file gets no leading blank line, a missing final newline is added, a CRLF file gets CRLF lines). `companion.md` is rewritten beside itself and renamed over the original, so an interruption leaves the old file, with its permissions; the lines added there end with CR when the end marker's line does. The summary counts the lines actually written.
- **Facts budget.** Before it writes layer 1, `--apply` builds the facts file with the new lines in a temp copy and measures its section the way `context` does (what is left of `ctx_max` after the fixed parts, threads and rules; past it `context` drops the whole section). If it would not fit, nothing is written, the exit code is 3 and `err_facts_budget` names the section size, the budget and the bytes to free. A dry run prints the same line on stderr and still lists the rows, exit 0. Layer 2 (`companion.md`) is not checked.
- Without `--apply` the command writes nothing and prints one row per candidate: status, layer (`facts` or `core`), source, text. `--apply` takes the same lock as `remember` and `note`, skips session notes that are links or leave the vault, and ends with `N fact(s), M core line(s) added`. Source lines are never edited. An unknown flag exits 2.

## Similar

`knotlog similar [--min X]` answers one question: which two lines might say the same thing? It only reports. It writes no file (the state folder included), takes no lock, merges nothing and never enters `context`; what to merge, if anything, is yours to decide.

**What is scanned.** The `- ` lines of the facts file; the list lines of the active section of the threads file (the pin block and the closed section are left out); the approved, not rejected `lesson`/`fix`/`skill` proposals of `.knotlog/pending`. Session notes are not scanned. A file that is a link or resolves outside the vault is skipped.

**How lines are compared.** Each line loses a trailing `(source: ...)` / `(kaynak: ...)` suffix, a leading `[lesson]`-style bracket and a leading distill tag (`Decision:`, `Karar:` ...), is folded with the vault's fold profile (the one `search` uses), and is split into words. Words under three bytes and plain numbers are dropped, and each word is cut to its first five characters, a crude stem that lets `etiketi` meet `etiketini` and `yeşil` meet `yeşilken`. The score is the Jaccard index of the two word sets: shared words divided by all words of either line.

**Output.** One tab-separated row per pair, best score first: `score` (two decimals), `pathA:line`, `pathB:line`, `origin`, then the first 60 bytes of each text. `origin` is `knotlog/user`, `user/user` and so on, per side: `knotlog` means Knotlog wrote the line (a `(source: ...)` suffix, a key in `.knotlog/distilled`, or an approved proposal), `user` anything else. A proposal approved into the facts file is not paired with the fact that cites it. The last line is a summary with the pair count. No pair is exit 0 with the summary alone.

**Threshold.** `--min X` takes a number from 0 to 1 (`0`, `.5`, `0.4`, `1`); anything else exits 2. The default is 0.4. On a measured set (three real duplicates, written as Turkish and English rewordings, and three look-alike lines that share words but not meaning) 0.4 finds all three and none of the look-alikes, whose best score was 0.33; the duplicates scored 0.50 to 0.73. Lower the value to see weaker neighbours, raise it for near-copies only.

**Cost.** Pairs are found through a word index, so only lines that share a word are compared; the worst case is still quadratic in the number of lines. Measured on a Windows laptop with Git Bash: 500 facts lines took about 2.6 s at the default threshold (4.9 s at `--min 0` with 105 727 pairs printed). `doctor` shows one row, `N possible duplicate pair(s): knotlog similar`, when the default scan finds a pair; it does not change `doctor`'s exit code and it skips the scan silently when there are more than 500 candidate lines.

Limits: the stem is a plain five-character cut, so it helps agglutinative and inflected languages but is blind to synonyms; a text in Japanese or Chinese has no spaces to split on and is compared as a few long words.

## Suggestions (`knotlog suggest`)

`knotlog suggest [--min N] [--limit N] [--project NAME] [--all]` reads the
session notes (the vault's sessions folder) and prints two kinds of suggestion.
It is read only: it writes no vault file, no index, no proposal, no rule and no
fact. Scratch files live under `TMPDIR` and are removed.

- **`mistake`** — a bullet line that carries a mistake word (`suggest_words` in
  `i18n/<lang>.txt`, matched on folded text, the active language plus English)
  and whose wording recurs: lines are grouped by word overlap (Jaccard on word
  stems, ≥ 0.5, the same idea as `knotlog similar`).
- **`relation`** — two notes that the same sessions link to (`[[Alpha]]`,
  `[[Beta]]` from `.knotlog/links.tsv`, so `knotlog index` must have run) but
  that do not link to each other in either direction. Date-like targets are
  skipped.

A suggestion needs `--min N` distinct sessions (default 2). A **session is one
note file**: evidence repeated inside one file counts once, however many lines
it takes. Output is one row per suggestion, tab separated:

```
kind  sessions  state  text  sources
```

`sources` lists the session notes, `;`-separated (`path:line` for a mistake,
the note path for a relation). `state` is `open`, or `rejected:IDS` with `--all`.

**Rejecting a suggestion** uses the existing proposal workflow. Nothing here
writes a rule: to act on a suggestion, queue it yourself
(`knotlog propose --kind lesson [--project NAME] [--source NOTE.md] "text"`);
to dismiss it, propose the same wording and `knotlog pending --reject N`. Later
runs hide every suggestion whose wording is close to a proposal rejected in the
same project (`--project NAME`, default: the project-less bucket) and count it
in the summary; `--all` shows them again.

Limits: sessions are told apart by file, not by an id inside the file; the mistake
words are a short list and match substrings (`bug` also matches `debug`); a
relation's names are the link text and note file names lowercased in ASCII, not
resolved through titles or aliases, so a link written another way can look
unlinked; only the first 40 distinct links of a session note are paired; the
`--limit` cut happens before the rest of the rows are checked against rejections,
so the hidden count covers only the rows examined. `compile` is not used: its
concept notes are derived output and are never read as evidence.

## Honest limits

- **The approval check is defence in depth, not a sandbox**: `pending --approve`/`--reject` refuse without a terminal or under an agent or hook marker, and the lessons section re-runs the secret and instruction checks, but an agent with a shell can unset the variables, fake a terminal, or append an `A` line to `.knotlog/pending` itself. The real gate is that you run the approval, in your own terminal, after reading the text.
- **Folding is lossy**: `açık` and `acık` collapse together — a deliberate trade-off.
- **"Semantic" ≠ cosine similarity**: model judgment, better on meaning but weaker on exhaustive recall.
- **Wikilink target resolution is exact-string, not folded**: the path/title/filename staged resolution described under [Notes: frontmatter and wikilinks](#notes-frontmatter-and-wikilinks) is byte-for-byte at every stage, unlike search. A wikilink written `[[Beta Notu]]` will not match a title of `Beta notu` (case) or a folded/accented variant. Outgoing links are unaffected (they print raw wikilink text, never resolved). Not fixed in this release.
- **Index context limit**: comfortable up to a few thousand notes; beyond that, two-stage narrow-then-read with `--brief` — see [Large vaults](#large-vaults).
- **The Codex adapter was live-verified against CLI 0.153.0** (2026-09-03): after trust, `SessionStart`, `UserPromptSubmit`, `PreToolUse(apply_patch)`, `PostToolUse(apply_patch)`, `Stop`, `SessionEnd`, and `codex exec` all dispatched. `PostToolUse` carries Codex's native apply-patch envelope, which Knotlog parses alongside legacy unified-diff fixtures; the adapter captures synchronously per patch, while `SessionEnd` runs `remember` + `index`. Windows was not exercised. See [Codex](#codex). The Claude Code adapter was measured live and works; the omp adapter ran once live and worked.
- **Live install is verified on Windows and Linux; macOS is CI-only so far**: the test suite exercises `install` on Linux, macOS, and Windows in CI, and a real end-to-end setup into a real `$HOME` — PATH, shell, desktop environment, folder icon — has been done on Windows and on Arch Linux, including `knotlog uninstall` (v2.3.0). The two bugs fixed in v2.2.2 were both in an untested surface at the time and both survived hundreds of tests and three-platform CI, so treat macOS as plausible-but-unverified until someone runs it there. If you install on macOS and something is off, that is a report worth filing.
- **`capture --git` is stateless**: it diffs the tree, so it cannot see `Read` events (content unchanged), and two runs without a commit append the same files twice — commit (or `knotlog remember --git`) before re-running. Deletions are captured; the index later drops them.
- **Interactive `init`'s tty detection is not machine-verified**: questions appear only when `[ -t 0 ]` is true. The test suite proves the question/fill/skip mechanics under a forced-tty override, but whether a given OS's `isatty(0)` agrees with that POSIX check is not something a piped CI shell can prove. Manual check: run `knotlog init` in an empty folder from a real terminal and confirm the questions appear.
- **On Windows, a long vault path can leak into the activity log**: when the vault lives under a long path, `capture` may record a hook-reported file path as a Windows absolute path (with backslashes) instead of a vault-relative one, so the log shows the full path; short vault paths are not affected. Known since 1.5.0, not fixed yet.
