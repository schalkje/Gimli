#!/usr/bin/env sh
# Test that the repository is a well-formed Claude Code plugin.
#
#   sh scripts/tests/plugin_test.sh
#   PLUGIN_TEST_NO_CLAUDE=1 sh scripts/tests/plugin_test.sh   # skip `claude plugin validate`
#
# (STAGES also holds retro: its short form /retro is checked like the stages'.)
# Covers INSTALL-1.1 to INSTALL-1.5, INSTALL-4.1 and INSTALL-4.2 in
# docs/specs/installation/spec.md; the cases and fixtures are listed in
# docs/changes/183-gimli-plugin/test-design.md (section "plugin_test.sh").
# check_step_rule reads the text of two documents and covers no scenario.
# One checker function per scenario takes a root folder and prints its own
# ok/FAIL lines. The checkers run first on the repository root, whose lines
# are printed as they are (the evidence), then on fixture roots built in a
# temporary directory, which print one verdict line per case: the lines of a
# fixture that is meant to fail go to a file, never to standard output.
# `claude plugin validate .` runs only on the real root and only when
# `claude` is on PATH. Prints a summary; exits 1 if any check fails. Uses no
# network, no gh and no jq.
# trace: reads documents

set -u

HERE=$(dirname "$0")
ROOT=$(cd "$HERE/../.." && pwd)

STAGES='refine plan build test evidence assess review merge retro'
KINDS='design docs implement review spec test-design test-e2e test-unit'

PASS=0
FAIL=0

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
trap 'exit 1' INT TERM
mkdir -p "$T/fx" "$T/bin"

CR=$(printf '\r')
TAB=$(printf '\t')
NL='
'

# The helpers below start as few processes as they can: on Windows each start
# takes long enough that a pipe per question made this file take minutes (#287).

# ---------------------------------------------------------------- awk programs

# Short skill names and gimli-<kind> agent names (INSTALL-1.4).
cat > "$T/names.awk" <<'EOF'
function hit(what) { printf "FAIL INSTALL-1.4: %s:%d: %s\n", FILENAME, FNR, what }
BEGIN { ns = split(stages, S, " "); nk = split(kinds, K, " ") }
FNR == 1 { inv = 0 }
{
  line = $0; sub(/\r$/, "", line)
  spec = (FILENAME ~ /^docs\/specs\//)
  if (spec) {
    if (line ~ /^\*\*Verified by:\*\*/) inv = 1
    else if (inv && (line ~ /^[ \t]*$/ || line ~ /^#/ || line ~ /^ ? ? ?(```|~~~)/)) inv = 0
    if (inv) next
  }
  L = length(line)
  for (i = 1; i <= L; i++) {
    c = substr(line, i, 1)
    if (c == "/") {
      if (i == 1 || index(" \t`([\"'*|,", substr(line, i - 1, 1)) > 0) {
        for (s = 1; s <= ns; s++) {
          w = S[s]
          if (substr(line, i + 1, length(w)) == w) {
            nx = substr(line, i + 1 + length(w), 1)
            if (nx == "" || index(" \t`.,;:!?)]\"'*", nx) > 0) hit("short skill name /" w)
          }
        }
      }
    } else if (c == "g" && substr(line, i, 6) == "gimli-") {
      pv = (i == 1) ? "" : substr(line, i - 1, 1)
      if (pv == "" || pv !~ "[A-Za-z0-9_-]") {
        for (k = 1; k <= nk; k++) {
          w = K[k]
          if (substr(line, i + 6, length(w)) == w) {
            nx = substr(line, i + 6 + length(w), 1)
            if (nx == "" || nx !~ "[A-Za-z0-9_-]") hit("old agent name gimli-" w)
          }
        }
      }
    }
  }
}
EOF

# Paths relative to the working directory (INSTALL-1.3), with fences marked
# target exempt.
cat > "$T/relative.awk" <<'EOF'
function hit(what) { printf "FAIL INSTALL-1.3: %s:%d: %s\n", FILENAME, FNR, what }
BEGIN { PRE = "${CLAUDE_PLUGIN_ROOT}/"; PL = length(PRE) }
FNR == 1 { infence = 0 }
{
  line = $0; sub(/\r$/, "", line)
  s = line; sub(/^ ? ? ?/, "", s)
  c = substr(s, 1, 1); isf = 0; n = 0; rest = ""
  if (c == "`" || c == "~") {
    while (substr(s, n + 1, 1) == c) n++
    if (n >= 3) { rest = substr(s, n + 1); isf = 1 }
  }
  skip = 0
  if (infence) {
    skip = tgt
    if (isf && c == fc && n >= fn && rest ~ /^[ \t]*$/) infence = 0
  } else if (isf && !(c == "`" && index(rest, "`") > 0)) {
    infence = 1; fc = c; fn = n; tgt = 0
    m = split(rest, W, /[ \t]+/)
    for (j = 1; j <= m; j++) if (W[j] == "target") tgt = 1
    skip = tgt
  }
  if (skip) next
  L = length(line)
  for (p = 1; p <= 2; p++) {
    pre = (p == 1) ? "scripts/" : "docs/"
    suf = (p == 1) ? ".sh" : ".md"
    off = 1
    while ((k = index(substr(line, off), pre)) > 0) {
      i = off + k - 1; off = i + 1
      pv = (i == 1) ? "" : substr(line, i - 1, 1)
      if (pv != "" && pv ~ "[A-Za-z0-9_-]") continue
      j = i + length(pre); r = ""
      while (j <= L && substr(line, j, 1) ~ "[A-Za-z0-9._-]") { r = r substr(line, j, 1); j++ }
      if (substr(line, j, 1) == "/") continue
      if (substr(r, length(r), 1) == ".") r = substr(r, 1, length(r) - 1)
      if (length(r) <= length(suf) || substr(r, length(r) - length(suf) + 1) != suf) continue
      if (i > PL && substr(line, i - PL, PL) == PRE) continue
      hit("path relative to the working directory: " pre r)
    }
  }
}
EOF

# Citations of ${CLAUDE_PLUGIN_ROOT}/<path> (INSTALL-1.2): prints line|path.
cat > "$T/cited.awk" <<'EOF'
BEGIN { PRE = "${CLAUDE_PLUGIN_ROOT}/" }
{
  line = $0; sub(/\r$/, "", line); L = length(line); off = 1
  while ((k = index(substr(line, off), PRE)) > 0) {
    i = off + k - 1; off = i + 1
    j = i + length(PRE); r = ""
    while (j <= L && substr(line, j, 1) ~ "[A-Za-z0-9._/-]") { r = r substr(line, j, 1); j++ }
    if (substr(r, length(r), 1) == ".") r = substr(r, 1, length(r) - 1)
    printf "%s|%d|%s\n", FILENAME, FNR, r
  }
}
EOF

# Entries of the "plugins" array of a flat JSON line: one line per entry,
# with objects nested in the entry removed.
cat > "$T/entries.awk" <<'EOF'
{
  s = $0; d = 0; b = 0; cur = ""
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1)
    if (c == "[") b++
    else if (c == "]") b--
    if (c == "{") { d++; if (d == 2) cur = ""; continue }
    if (c == "}") { if (d == 2 && b > 0) print cur; d--; continue }
    if (d == 2) cur = cur c
  }
}
EOF

# Action pins (INSTALL-4.2). Files are given relative to the checked root.
cat > "$T/pins.awk" <<'EOF'
BEGIN { na = 0 }
{
  line = $0; sub(/\r$/, "", line)
  if (line !~ /^[ \t-]*uses:[ \t]*/) next
  v = line; sub(/^[ \t-]*uses:[ \t]*/, "", v)
  if (v ~ /^["']/) v = substr(v, 2)
  if (substr(v, 1, 2) == "./" || substr(v, 1, 9) == "docker://") next
  at = index(v, "@"); if (at == 0) next
  act = substr(v, 1, at - 1); ref = substr(v, at + 1)
  e = length(ref) + 1
  for (q = 1; q <= length(ref); q++) if (index("\"' #\t", substr(ref, q, 1)) > 0) { e = q; break }
  ref = substr(ref, 1, e - 1)
  w = (FILENAME ~ /^templates\//) ? "t" : "g"
  if (!(act in seen)) { seen[act] = 1; acts[++na] = act }
  has[act, w] = 1
  ent[act] = ent[act] " " ref " (" FILENAME ":" FNR ")"
  refs[act, ++nr[act]] = ref
}
END {
  if (nt == 0) { print "FAIL INSTALL-4.2: templates/workflows/ holds no workflow"; exit }
  common = 0; names = ""; bad = 0
  for (x = 1; x <= na; x++) {
    a = acts[x]
    if (!((a, "t") in has) || !((a, "g") in has)) continue
    common++
    sha = 1; same = 1
    for (y = 1; y <= nr[a]; y++) {
      r = refs[a, y]
      if (length(r) != 40 || r !~ /^[0-9a-f]+$/) sha = 0
      if (r != refs[a, 1]) same = 0
    }
    if (!sha) { printf "FAIL INSTALL-4.2: %s is not pinned to a commit SHA:%s\n", a, ent[a]; bad++ }
    else if (!same) { printf "FAIL INSTALL-4.2: %s has different pins:%s\n", a, ent[a]; bad++ }
    else names = names " " a
  }
  if (common == 0) { print "FAIL INSTALL-4.2: no action is used in both templates/workflows/ and .github/workflows/"; exit }
  if (bad == 0) printf "ok INSTALL-4.2: the pins match for%s\n", names
}
EOF

# ---------------------------------------------------------------- helpers

# list_files <root> <path>...: regular files under the paths, relative to
# root, in byte order. Paths that do not exist are skipped.
list_files() {
  _lr=$1
  shift
  (
    cd "$_lr" || exit 0
    for _lp in "$@"; do
      [ -e "$_lp" ] && find "$_lp" -type f
    done | LC_ALL=C sort
  )
}

# text_files <root> <list file>: the files of the list that are text, one
# per line, in the list's order (a binary file, one with a NUL byte, is left out; so is an empty
# one, which has nothing to read).
text_files() {
  [ -s "$2" ] || return 0
  tr '\n' '\0' < "$2" | (cd "$1" && xargs -0 grep -I -l -e '' -- 2>/dev/null)
}

# pass: standard input to standard output, a final line break added when it
# lacks one. Not for a file with a NUL byte.
pass() {
  while IFS= read -r _l || [ -n "$_l" ]; do printf '%s\n' "$_l"; done
}

# tally <file>: sets N_OK and N_FAIL, its lines starting "ok " and "FAIL ",
# FAILS, the FAIL lines, and HAS_CR, yes when a line holds a carriage return.
tally() {
  N_OK=0
  N_FAIL=0
  FAILS=
  HAS_CR=no
  while IFS= read -r _l || [ -n "$_l" ]; do
    case "$_l" in
      ('ok '*) N_OK=$((N_OK + 1)) ;;
      ('FAIL '*) N_FAIL=$((N_FAIL + 1)); FAILS=$FAILS$_l$NL ;;
    esac
    case "$_l" in (*"$CR"*) HAS_CR=yes ;; esac
  done < "$1"
}

# finish <outfile>: prints the file, returns 0 only when it holds no FAIL.
finish() {
  pass < "$1"
  tally "$1"
  [ "$N_FAIL" -eq 0 ]
}

# jflat <file>: the JSON file as one line.
jflat() {
  tr -d '\r\n' < "$1"
}

# jtop <flat json> <key>...: one line per key, its top-level string field, or
# an empty line; nested objects are removed first.
jtop() {
  printf '%s\n' "$1" | awk -v keys="$(shift; echo "$*")" '
    {
      sub(/^[ \t]*\{/, "")
      sub(/\}[ \t]*$/, "")
      while (gsub(/\{[^{}]*\}/, "")) {}
      n = split(keys, K, " ")
      for (i = 1; i <= n; i++) {
        s = $0; v = ""
        # the last one counts, as in a greedy match
        while (match(s, "\"" K[i] "\"[ \t]*:[ \t]*\"[^\"]*\"")) {
          v = substr(s, RSTART, RLENGTH - 1)
          s = substr(s, RSTART + RLENGTH)
          sub(/^"[^"]*"[ \t]*:[ \t]*"/, "", v)
        }
        print v
      }
    }'
}

# jfield <object text> <key>: sets FIELD to the string field, or to nothing.
# The last "<key>" with a string after its colon counts; the same text as a
# value is passed over.
jfield() {
  FIELD=
  _jl=$1
  while :; do
    case "$_jl" in (*"\"$2\""*) ;; (*) return 0 ;; esac
    _jr=${_jl##*"\"$2\""}
    _jl=${_jl%"\"$2\"$_jr"}
    _jr=${_jr#"${_jr%%[! $TAB]*}"}
    case "$_jr" in (:*) _jr=${_jr#:} ;; (*) continue ;; esac
    _jr=${_jr#"${_jr%%[! $TAB]*}"}
    case "$_jr" in ('"'*'"'*) _jr=${_jr#?}; FIELD=${_jr%%'"'*}; return 0 ;; esac
  done
}

# ---------------------------------------------------------------- checkers

# check_manifest <root>: INSTALL-1.1.
check_manifest() {
  _root=$1
  _o="$T/chk.manifest"
  : > "$_o"
  _mk=.claude-plugin/marketplace.json
  _pj=.claude-plugin/plugin.json
  _mok=0
  if [ ! -f "$_root/$_mk" ]; then
    echo "FAIL INSTALL-1.1: $_mk is missing" >> "$_o"
  else
    _flat=$(jflat "$_root/$_mk")
    printf '%s\n' "$_flat" | awk -f "$T/entries.awk" > "$T/chk.entries"
    _seen=""
    while IFS= read -r _e; do
      [ -n "$_e" ] || continue
      jfield "$_e" name
      if [ "$FIELD" = gimli ]; then
        jfield "$_e" source
        if [ "$FIELD" = "./" ]; then
          _mok=1
        else
          _seen="$_seen source \"$FIELD\""
        fi
      fi
    done < "$T/chk.entries"
    if [ "$_mok" -eq 1 ]; then
      echo "ok INSTALL-1.1: $_mk lists gimli with source ./" >> "$_o"
    else
      echo "FAIL INSTALL-1.1: $_mk has no entry named gimli with source \"./\"${_seen:+ (found:$_seen)}" >> "$_o"
    fi
  fi
  if [ ! -f "$_root/$_pj" ]; then
    echo "FAIL INSTALL-1.1: $_pj is missing" >> "$_o"
  else
    _flat=$(jflat "$_root/$_pj")
    {
      IFS= read -r _n
      IFS= read -r _v
    } <<FIELDS
$(jtop "$_flat" name version)
FIELDS
    _pbad=0
    if [ "$_n" != gimli ]; then
      echo "FAIL INSTALL-1.1: $_pj names \"$_n\", not gimli" >> "$_o"
      _pbad=1
    fi
    if [ -z "$_v" ]; then
      echo "FAIL INSTALL-1.1: $_pj has no version" >> "$_o"
      _pbad=1
    elif ! printf '%s\n' "$_v" | grep -q -E '^[0-9]+\.[0-9]+\.[0-9]+$'; then
      echo "FAIL INSTALL-1.1: $_pj version \"$_v\" is not <n>.<n>.<n>" >> "$_o"
      _pbad=1
    fi
    [ "$_pbad" -eq 0 ] && echo "ok INSTALL-1.1: $_pj names gimli, version $_v" >> "$_o"
  fi
  finish "$_o"
}

# check_validate <root>: INSTALL-1.1, `claude plugin validate .`.
check_validate() {
  _root=$1
  if [ -n "${PLUGIN_TEST_NO_CLAUDE:-}" ] || ! command -v claude > /dev/null 2>&1; then
    echo "skip INSTALL-1.1: claude plugin validate: claude is not on PATH"
    return 0
  fi
  (cd "$_root" && claude plugin validate . < /dev/null) > "$T/validate.out" 2>&1
  _vs=$?
  if [ "$_vs" -eq 0 ]; then
    echo "ok INSTALL-1.1: claude plugin validate . passes"
    return 0
  fi
  echo "FAIL INSTALL-1.1: claude plugin validate . exited with status $_vs"
  return 1
}

# check_cited <root>: INSTALL-1.2.
check_cited() {
  _root=$1
  _o="$T/chk.cited"
  : > "$_o"
  _count=0
  list_files "$_root" skills agents > "$T/chk.files"
  text_files "$_root" "$T/chk.files" > "$T/chk.text"
  if [ -s "$T/chk.text" ]; then
    (cd "$_root" && tr '\n' '\0' < "$T/chk.text" | xargs -0 awk -f "$T/cited.awk") > "$T/chk.cites"
  else
    : > "$T/chk.cites"
  fi
  while IFS='|' read -r _rel _ln _path; do
    [ -n "$_ln" ] || continue
    _count=$((_count + 1))
    if [ -z "$_path" ]; then
      printf 'FAIL INSTALL-1.2: %s:%s: %s\n' "$_rel" "$_ln" '${CLAUDE_PLUGIN_ROOT}/ is followed by no path' >> "$_o"
    elif [ ! -e "$_root/$_path" ]; then
      printf 'FAIL INSTALL-1.2: %s:%s: %s does not exist\n' "$_rel" "$_ln" "\${CLAUDE_PLUGIN_ROOT}/$_path" >> "$_o"
    fi
  done < "$T/chk.cites"
  if [ "$_count" -eq 0 ]; then
    printf 'FAIL INSTALL-1.2: no %s path in skills/ or agents/\n' '${CLAUDE_PLUGIN_ROOT}' >> "$_o"
  elif ! grep -q '^FAIL ' "$_o"; then
    echo "ok INSTALL-1.2: all $_count cited paths exist" >> "$_o"
  fi
  finish "$_o"
}

# check_relative <root>: INSTALL-1.3.
check_relative() {
  _root=$1
  _o="$T/chk.relative"
  : > "$_o"
  list_files "$_root" skills agents > "$T/chk.files"
  text_files "$_root" "$T/chk.files" > "$T/chk.text"
  if [ -s "$T/chk.text" ]; then
    (cd "$_root" && tr '\n' '\0' < "$T/chk.text" | xargs -0 awk -f "$T/relative.awk") >> "$_o"
  fi
  grep -q '^FAIL ' "$_o" || echo "ok INSTALL-1.3: no path in skills/ or agents/ is relative to the working directory" >> "$_o"
  finish "$_o"
}

# list_diff <name> <expected list> <actual list> <label>: appends a FAIL line
# to $_o when the sorted lists differ, else an ok line.
list_guard() {
  _gx=$(printf '%s\n' $2 | LC_ALL=C sort)
  _ga=$(printf '%s\n' $3 | LC_ALL=C sort)
  if [ "$_gx" = "$_ga" ]; then
    echo "ok INSTALL-1.4: the $1 list matches $4" >> "$_o"
    return 0
  fi
  _extra=""
  _miss=""
  for _w in $3; do
    case " $2 " in (*" $_w "*) ;; (*) _extra="$_extra $_w" ;; esac
  done
  for _w in $2; do
    case " $3 " in (*" $_w "*) ;; (*) _miss="$_miss $_w" ;; esac
  done
  echo "FAIL INSTALL-1.4: the $1 list differs from $4: extra:${_extra:- none}; missing:${_miss:- none}" >> "$_o"
}

# guard_applies <expected list> <actual list>: a list guard runs on the real
# root always, and on a fixture root only when the folder holds at least one
# name of the expected list (a fixture of other checks may hold odd folders).
guard_applies() {
  [ "$_root" = "$ROOT" ] && return 0
  for _w in $2; do
    case " $1 " in (*" $_w "*) return 0 ;; esac
  done
  return 1
}

# check_names <root>: INSTALL-1.4.
check_names() {
  _root=$1
  _o="$T/chk.names"
  : > "$_o"
  list_files "$_root" skills agents README.md CLAUDE.md docs .github |
    grep -v -e '^docs/changes/' -e '^docs/adr/' > "$T/chk.files"
  text_files "$_root" "$T/chk.files" > "$T/chk.text"
  if [ -s "$T/chk.text" ]; then
    (cd "$_root" && tr '\n' '\0' < "$T/chk.text" |
      xargs -0 awk -v stages="$STAGES" -v kinds="$KINDS" -f "$T/names.awk") >> "$_o"
  fi
  grep -q '^FAIL ' "$_o" || echo "ok INSTALL-1.4: no short skill name or gimli-<kind> agent name in scope" >> "$_o"
  # The guards keep the fixed lists true. They run when the folder exists,
  # and on the real root even when it does not.
  if [ -d "$_root/skills" ]; then
    _have=""
    for _d in "$_root"/skills/*/; do
      [ -d "$_d" ] || continue
      _b=${_d%/}
      _b=${_b##*/}
      case "$_b" in (_shared|setup) continue ;; esac
      _have="$_have $_b"
    done
    guard_applies "$STAGES" "$_have" && list_guard stage "$STAGES" "$_have" skills/
  elif [ "$_root" = "$ROOT" ]; then
    echo "FAIL INSTALL-1.4: skills/ is missing, so the stage list cannot be checked" >> "$_o"
  fi
  if [ -d "$_root/agents" ]; then
    _have=""
    for _f in "$_root"/agents/*.md; do
      [ -f "$_f" ] || continue
      _b=${_f##*/}
      _have="$_have ${_b%.md}"
    done
    guard_applies "$KINDS" "$_have" && list_guard kind "$KINDS" "$_have" agents/
  elif [ "$_root" = "$ROOT" ]; then
    echo "FAIL INSTALL-1.4: agents/ is missing, so the kind list cannot be checked" >> "$_o"
  fi
  finish "$_o"
}

# check_dotclaude <root>: INSTALL-1.5.
check_dotclaude() {
  _root=$1
  _o="$T/chk.dotclaude"
  : > "$_o"
  list_files "$_root" .claude/skills .claude/agents > "$T/chk.files"
  while IFS= read -r _rel; do
    [ -n "$_rel" ] || continue
    echo "FAIL INSTALL-1.5: $_rel is left in .claude" >> "$_o"
  done < "$T/chk.files"
  grep -q '^FAIL ' "$_o" || echo "ok INSTALL-1.5: no file under .claude/skills or .claude/agents" >> "$_o"
  finish "$_o"
}

# check_block <root>: INSTALL-4.1.
check_block() {
  _root=$1
  _o="$T/chk.block"
  : > "$_o"
  _tpl=templates/CLAUDE.gimli.md
  _bm='<!-- gimli:begin -->'
  _em='<!-- gimli:end -->'
  if [ ! -f "$_root/$_tpl" ]; then
    echo "FAIL INSTALL-4.1: $_tpl is missing" >> "$_o"
  elif [ ! -f "$_root/CLAUDE.md" ]; then
    echo "FAIL INSTALL-4.1: CLAUDE.md is missing" >> "$_o"
  else
    tr -d '\r' < "$_root/CLAUDE.md" > "$T/chk.claude"
    _nb=$(grep -c -x -F -- "$_bm" "$T/chk.claude")
    _ne=$(grep -c -x -F -- "$_em" "$T/chk.claude")
    if [ "$_nb" -eq 0 ]; then
      echo "FAIL INSTALL-4.1: CLAUDE.md has no begin marker $_bm" >> "$_o"
    elif [ "$_ne" -eq 0 ]; then
      echo "FAIL INSTALL-4.1: CLAUDE.md has no end marker $_em" >> "$_o"
    elif [ "$_nb" -gt 1 ] || [ "$_ne" -gt 1 ]; then
      echo "FAIL INSTALL-4.1: CLAUDE.md has a doubled marker ($_nb begin, $_ne end)" >> "$_o"
    else
      _lb=$(grep -n -x -F -- "$_bm" "$T/chk.claude" | cut -d: -f1)
      _le=$(grep -n -x -F -- "$_em" "$T/chk.claude" | cut -d: -f1)
      if [ "$_lb" -gt "$_le" ]; then
        echo "FAIL INSTALL-4.1: CLAUDE.md has the end marker before the begin marker" >> "$_o"
      else
        awk -v b="$_lb" -v e="$_le" 'NR > b && NR < e { print }' "$T/chk.claude" > "$T/chk.blk"
        tr -d '\r' < "$_root/$_tpl" | awk '{ print }' > "$T/chk.tpl"
        if cmp -s "$T/chk.blk" "$T/chk.tpl"; then
          echo "ok INSTALL-4.1: the block in CLAUDE.md equals $_tpl" >> "$_o"
        else
          _first=$(awk '
            FILENAME == ARGV[1] { a[FNR] = $0; na = FNR; next }
            { b[FNR] = $0; nb = FNR }
            END {
              m = (na > nb) ? na : nb
              for (i = 1; i <= m; i++) {
                if (i > na || i > nb || a[i] != b[i]) {
                  printf "line %d of the block is \"%s\", the template has \"%s\"", i, (i > na ? "(none)" : a[i]), (i > nb ? "(none)" : b[i])
                  exit
                }
              }
            }' "$T/chk.blk" "$T/chk.tpl")
          echo "FAIL INSTALL-4.1: CLAUDE.md differs from $_tpl: $_first" >> "$_o"
        fi
      fi
    fi
  fi
  finish "$_o"
}

# check_pins <root>: INSTALL-4.2.
check_pins() {
  _root=$1
  _o="$T/chk.pins"
  _files=""
  _nt=0
  for _f in "$_root"/templates/workflows/*.yml "$_root"/templates/workflows/*.yaml \
            "$_root"/.github/workflows/*.yml "$_root"/.github/workflows/*.yaml; do
    [ -f "$_f" ] || continue
    _files="$_files ${_f#"$_root"/}"
    case "$_f" in (*/templates/workflows/*) _nt=$((_nt + 1)) ;; esac
  done
  # shellcheck disable=SC2086
  (cd "$_root" && awk -v nt="$_nt" -f "$T/pins.awk" $_files /dev/null) > "$_o"
  finish "$_o"
}

# says <root> <file> <text>: one line for a text of a document outside skills/,
# where the text checks of skills_test.sh do not look. Line breaks do not count.
says() {
  if [ -f "$1/$2" ] && tr -s '\r\n\t ' '    ' < "$1/$2" | grep -q -F -- "$3"; then
    echo "ok text rule-in-its-step: $2 says \"$3\""
  else
    echo "FAIL text rule-in-its-step: $2 does not say \"$3\""
  fi
}

# check_step_rule <root>: the principle that an action stands in its step, and
# the rule in CLAUDE.md that makes the AI review check it.
check_step_rule() {
  _o="$T/chk.step"
  {
    says "$1" docs/architecture/README.md 'An action a run must take at a certain moment stands in that step, as a numbered step of its own when it is easily skipped.'
    says "$1" docs/architecture/README.md 'The shared preamble may explain it, but is not the only place that asks for it.'
    says "$1" CLAUDE.md 'A change to a file under `skills/` follows the principle "A skill asks for an action in the step where it is taken"'
    says "$1" CLAUDE.md 'A review of such a change checks it against that principle'
  } > "$_o"
  finish "$_o"
}

# ---------------------------------------------------------------- test machinery

# verdict <id> <label> <status>
verdict() {
  if [ "$3" -eq 0 ]; then
    PASS=$((PASS + 1))
    echo "ok $1: $2"
  else
    FAIL=$((FAIL + 1))
    echo "FAIL $1: $2"
  fi
}

# t <id> <case> <description> <checker> <root> <want status> <want FAIL lines> [loc|text]...
# Runs the checker on a fixture root with its lines captured; the verdict
# holds when the status and the number of FAIL lines are as wanted, every
# loc|text pair is found on one FAIL line, no line holds a carriage return,
# and a passing run printed at least one ok line.
t() {
  _id=$1
  _cl=$2
  _desc=$3
  _ck=$4
  _rt=$5
  _ws=$6
  _wf=$7
  shift 7
  "$_ck" "$_rt" > "$T/t.out" 2>&1
  _st=$?
  _good=0
  [ "$_st" -eq "$_ws" ] || _good=1
  tally "$T/t.out"
  [ "$N_FAIL" -eq "$_wf" ] || _good=1
  if [ "$_ws" -eq 0 ]; then
    [ "$N_OK" -gt 0 ] || _good=1
  fi
  for _a in "$@"; do
    _loc=${_a%%|*}
    _txt=${_a#*|}
    _hit=no
    while IFS= read -r _l; do
      case "$_l" in
        (*"$_loc"*) case "$_l" in (*"$_txt"*) [ -z "$_l" ] || _hit=yes ;; esac ;;
      esac
    done <<FAILS
$FAILS
FAILS
    [ "$_hit" = yes ] || _good=1
  done
  [ "$HAS_CR" = no ] || _good=1
  verdict "$_id" "$_cl, $_desc" "$_good"
}

# real <checker>: runs a checker on the repository root, printing its lines
# as they are (the evidence), and counts them.
real() {
  "$1" "$ROOT" > "$T/real.out"
  _rs=$?
  cat "$T/real.out"
  PASS=$((PASS + $(grep -c '^ok ' "$T/real.out")))
  _nf=$(grep -c '^FAIL ' "$T/real.out")
  FAIL=$((FAIL + _nf))
  if [ "$_rs" -ne 0 ] && [ "$_nf" -eq 0 ]; then
    FAIL=$((FAIL + 1))
    echo "FAIL $1: returned status $_rs with no FAIL line"
  fi
}

# fx <name>: a fresh, empty fixture root; sets R to its path.
fx() {
  [ ! -e "$T/fx/$1" ] || rm -rf "${T:?}/fx/$1"
  mkdir "$T/fx/$1"
  R=$T/fx/$1
}

# put <root> <relpath>: reads standard input into the file, byte for byte.
put() {
  case "$2" in (*/*) [ -d "$1/${2%/*}" ] || mkdir -p "$1/${2%/*}" ;; esac
  cat > "$1/$2"
}

# puts <root> <relpath> <line>...: writes the lines to the file, starting no
# process but the one that makes a new folder.
puts() {
  _pf=$1/$2
  [ -d "${_pf%/*}" ] || mkdir -p "${_pf%/*}"
  shift 2
  lines "$@" > "$_pf"
}

to_crlf() {
  awk '{ printf "%s\r\n", $0 }'
}

# lines <text>...: one argument per line.
lines() {
  for _l in "$@"; do printf '%s\n' "$_l"; done
}

# ---------------------------------------------------------------- the real root

real check_manifest
check_validate "$ROOT" > "$T/validate.line"
cat "$T/validate.line"
PASS=$((PASS + $(grep -c '^ok ' "$T/validate.line")))
FAIL=$((FAIL + $(grep -c '^FAIL ' "$T/validate.line")))
real check_cited
real check_relative
real check_names
real check_dotclaude
real check_block
real check_pins
real check_step_rule

# ---------------------------------------------------------------- INSTALL-1.1

PJ_GOOD='{"name": "gimli", "version": "0.1.0", "author": {"name": "schalkje"}}'
mk_good() {
  # a marketplace with code-review and then gimli, over several lines
  lines '{' \
    '  "name": "gimli-marketplace",' \
    '  "owner": {"name": "schalkje"},' \
    '  "plugins": [' \
    '    {"name": "code-review", "source": "./vendor/claude-plugins/code-review"},' \
    '    {' \
    '      "name": "gimli",' \
    '      "source": "./",' \
    '      "description": "Gimli"' \
    '    }' \
    '  ]' \
    '}'
}
mk_src() { # <source value>
  printf '{"name":"m","plugins":[{"name":"gimli","source":"%s"}]}\n' "$1"
}
M=.claude-plugin/marketplace.json
P=.claude-plugin/plugin.json

fx m1b; mk_good | put "$R" $M; printf '%s\n' "$PJ_GOOD" | put "$R" $P
t INSTALL-1.1 b "multi-line marketplace and plugin.json pass" check_manifest "$R" 0 0

fx m1c
printf '%s\n' '{"plugins":[{"source":"./","name":"gimli"},{"name":"code-review","source":"./x"}]}' | put "$R" $M
printf '%s\n' "$PJ_GOOD" | put "$R" $P
t INSTALL-1.1 c "gimli entry on one line, source first, listed first, passes" check_manifest "$R" 0 0

fx m1d
printf '%s\n' '{"name":"gimli","plugins":[{"name":"code-review","source":"./x"}]}' | put "$R" $M
printf '%s\n' "$PJ_GOOD" | put "$R" $P
t INSTALL-1.1 d "the marketplace's own name is not an entry" check_manifest "$R" 1 1 "marketplace.json|no entry named gimli"

_ee=0
for _s in ./vendor/x . "./ "; do
  fx m1e; mk_src "$_s" | put "$R" $M; printf '%s\n' "$PJ_GOOD" | put "$R" $P
  "check_manifest" "$R" > "$T/t.out" 2>&1; _st=$?
  [ "$_st" -eq 1 ] && [ "$(grep -c '^FAIL ' "$T/t.out")" -eq 1 ] && grep -q 'source "./"' "$T/t.out" || _ee=1
done
verdict INSTALL-1.1 "e, a source other than exactly ./ is rejected" "$_ee"

fx m1f; mk_good | put "$R" $M
printf '%s\n' '{"author": {"name": "schalkje"}, "name": "gimli", "version": "0.1.0"}' | put "$R" $P
t INSTALL-1.1 f "the top-level name is read, not the author's" check_manifest "$R" 0 0

fx m1g; mk_good | put "$R" $M
printf '%s\n' '{"author": {"name": "gimli"}, "name": "gimli-x", "version": "0.1.0"}' | put "$R" $P
t INSTALL-1.1 g "a plugin named gimli-x is rejected, the author's name does not count" check_manifest "$R" 1 1 "plugin.json|gimli-x"

_h=0
for _v in '"version": "v0.1.0"' '"version": "0.1"' '"version": "0.1.0-rc.1"' '"x": 1'; do
  fx m1h; mk_good | put "$R" $M
  printf '{"name": "gimli", %s}\n' "$_v" | put "$R" $P
  check_manifest "$R" > "$T/t.out" 2>&1; _st=$?
  [ "$_st" -eq 1 ] && [ "$(grep -c '^FAIL ' "$T/t.out")" -eq 1 ] && grep -q 'plugin.json' "$T/t.out" || _h=1
done
verdict INSTALL-1.1 "h, a version that is not <n>.<n>.<n>, or none, is rejected" "$_h"

fx m1i; mk_good | put "$R" $M
t INSTALL-1.1 i "no plugin.json" check_manifest "$R" 1 1 "|.claude-plugin/plugin.json"

fx m1j; mk_good | to_crlf | put "$R" $M; printf '%s\n' "$PJ_GOOD" | to_crlf | put "$R" $P
t INSTALL-1.1 j "CRLF line endings" check_manifest "$R" 0 0

# l: no claude -> skip line; m: a claude that fails is reported.
(PLUGIN_TEST_NO_CLAUDE=1; export PLUGIN_TEST_NO_CLAUDE; check_validate "$ROOT") > "$T/t.out" 2>&1
[ "$(cat "$T/t.out")" = "skip INSTALL-1.1: claude plugin validate: claude is not on PATH" ]
verdict INSTALL-1.1 "l, the validate step is skipped without claude" $?

printf '#!/bin/sh\nexit 3\n' > "$T/bin/claude"
chmod +x "$T/bin/claude"
(PATH="$T/bin:$PATH"; unset PLUGIN_TEST_NO_CLAUDE; check_validate "$ROOT") > "$T/t.out" 2>&1
_st=$?
[ "$_st" -ne 0 ] && grep -q '^FAIL INSTALL-1.1:.*status 3' "$T/t.out"
verdict INSTALL-1.1 "m, a failing validate is reported" $?
rm -f "$T/bin/claude"

# ---------------------------------------------------------------- INSTALL-1.2

stage_fixture() { # <root>: scripts/stage.sh and docs/lifecycle.md
  puts "$1" scripts/stage.sh
  puts "$1" docs/lifecycle.md
}

fx c2b; stage_fixture "$R"
puts "$R" skills/demo/SKILL.md 'Use `${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh` to move.'
puts "$R" agents/demo.md 'Read ${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md first.'
t INSTALL-1.2 b "existing cited paths pass" check_cited "$R" 0 0

fx c2c; stage_fixture "$R"
puts "$R" skills/demo/SKILL.md 'one' 'two' 'three' 'Run ${CLAUDE_PLUGIN_ROOT}/scripts/nope.sh now.'
t INSTALL-1.2 c "a missing cited path is found with its line" check_cited "$R" 1 1 "skills/demo/SKILL.md:4|scripts/nope.sh"

fx c2d; stage_fixture "$R"
puts "$R" agents/demo.md 'one' 'Both ${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh and ${CLAUDE_PLUGIN_ROOT}/docs/nope.md.'
t INSTALL-1.2 d "only the missing one of two citations is found" check_cited "$R" 1 1 "agents/demo.md:2|docs/nope.md"

fx c2e; stage_fixture "$R"
puts "$R" skills/demo/SKILL.md 'see ${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md.'
t INSTALL-1.2 e "the sentence's final dot is not part of the path" check_cited "$R" 0 0

fx c2f; stage_fixture "$R"; mkdir -p "$R/docs/changes"
puts "$R" skills/demo/SKILL.md '${CLAUDE_PLUGIN_ROOT}/scripts/' '${CLAUDE_PLUGIN_ROOT}/docs/changes/<n>-<slug>/'
t INSTALL-1.2 f "a folder counts and the path stops at <" check_cited "$R" 0 0

fx c2g; stage_fixture "$R"
puts "$R" skills/demo/SKILL.md 'A ${CLAUDE_PLUGIN_ROOT}/ then a space.' 'B ${CLAUDE_PLUGIN_ROOT}/<path>'
t INSTALL-1.2 g "an empty path is a finding each time" check_cited "$R" 1 2 "SKILL.md:1|" "SKILL.md:2|"

fx c2h; stage_fixture "$R"
puts "$R" skills/_shared/preamble.md 'Intro' '```sh' 'sh ${CLAUDE_PLUGIN_ROOT}/scripts/missing.sh' '```'
t INSTALL-1.2 h "a citation in a fence of _shared is checked" check_cited "$R" 1 1 "skills/_shared/preamble.md:3|scripts/missing.sh"

fx c2i; stage_fixture "$R"
lines 'one' 'two' 'three' 'Run ${CLAUDE_PLUGIN_ROOT}/scripts/nope.sh now.' | to_crlf | put "$R" skills/demo/SKILL.md
t INSTALL-1.2 i "CRLF: the same finding, no carriage return" check_cited "$R" 1 1 "skills/demo/SKILL.md:4|scripts/nope.sh"

fx c2j; stage_fixture "$R"
puts "$R" skills/demo/SKILL.md 'No citation here.'
t INSTALL-1.2 j "no citation at all is a failure" check_cited "$R" 1 1 "|no \${CLAUDE_PLUGIN_ROOT} path in skills/ or agents/"

# ---------------------------------------------------------------- INSTALL-1.3

fx r3b
puts "$R" skills/demo/SKILL.md 'sh "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" <n> build' 'See ${CLAUDE_PLUGIN_ROOT}/docs/lifecycle.md'
t INSTALL-1.3 b "paths through CLAUDE_PLUGIN_ROOT pass" check_relative "$R" 0 0

mk_c3() {
  lines 'a' 'b' 'c' 'd' 'Run `scripts/stage.sh <n> build`.' 'Read docs/lifecycle.md.'
}
fx r3c; mk_c3 | put "$R" skills/demo/SKILL.md
t INSTALL-1.3 c "bare script and doc paths are found" check_relative "$R" 1 2 "SKILL.md:5|scripts/stage.sh" "SKILL.md:6|docs/lifecycle.md"

fx r3d
puts "$R" skills/demo/SKILL.md 'Use ${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh and scripts/risk.sh together.'
t INSTALL-1.3 d "the rule is per occurrence" check_relative "$R" 1 1 "SKILL.md:1|scripts/risk.sh"

fx r3e
puts "$R" skills/demo/SKILL.md './scripts/x.sh' '<wt>/scripts/x.sh' '$CLAUDE_PLUGIN_ROOT/scripts/x.sh' '"${CLAUDE_PLUGIN_ROOT}"/scripts/x.sh'
t INSTALL-1.3 e "four ways to get the prefix wrong" check_relative "$R" 1 4 "SKILL.md:1|" "SKILL.md:2|" "SKILL.md:3|" "SKILL.md:4|"

fx r3f
puts "$R" skills/demo/SKILL.md 'docs/changes/<n>-<slug>/tasks.md' 'scripts/tests/x_test.sh' 'docs/specs/a/spec.md' 'myscripts/x.sh' 'gimli-docs/x.md' 'docs/<name>.md'
t INSTALL-1.3 f "none of these is an occurrence" check_relative "$R" 0 0

fx r3g
puts "$R" agents/demo.md '---' 'name: demo' 'description: Helps with scripts/risk.sh' '---'
t INSTALL-1.3 g "frontmatter counts" check_relative "$R" 1 1 "agents/demo.md:3|scripts/risk.sh"

fx r3h
puts "$R" skills/demo/SKILL.md 'x' '```sh target' 'sh scripts/trace.sh' '```' 'y'
t INSTALL-1.3 h "a fence marked target is exempt" check_relative "$R" 0 0

fx r3i
puts "$R" skills/demo/SKILL.md 'x' '```sh' 'sh scripts/trace.sh' '```' 'y'
t INSTALL-1.3 i "an unmarked fence is checked" check_relative "$R" 1 1 "SKILL.md:3|scripts/trace.sh"

fx r3j
puts "$R" skills/demo/SKILL.md '````target' '```' 'scripts/x.sh' '````' 'y'
t INSTALL-1.3 j "a shorter fence line does not close a four-backtick fence" check_relative "$R" 0 0

fx r3k; mk_c3 | to_crlf | put "$R" skills/demo/SKILL.md
t INSTALL-1.3 k "CRLF: the same two findings" check_relative "$R" 1 2 "SKILL.md:5|scripts/stage.sh" "SKILL.md:6|docs/lifecycle.md"

# ---------------------------------------------------------------- INSTALL-1.4

fx n4b
puts "$R" README.md '`/refine`' '/plan 12' 'by /build.' '(/test)' '**/evidence**' '/assess:' '/review,' 'ends in /merge'
t INSTALL-1.4 b "eight ways to write a short skill name" check_names "$R" 1 8 \
  "README.md:1|/refine" "README.md:2|/plan" "README.md:3|/build" "README.md:4|/test" \
  "README.md:5|/evidence" "README.md:6|/assess" "README.md:7|/review" "README.md:8|/merge"

fx n4c
puts "$R" CLAUDE.md '/gimli:plan' '/code-review' '/code-review:code-review' 'skills/plan/SKILL.md' '../review/SKILL.md' \
  'docs/plan.md' 'scripts/tests' '/tests' '/test-design' '/reviewer' '/<stage>' '/Plan' \
  'https://github.com/o/r/pull/1/merge'
t INSTALL-1.4 c "names that are not short skill names pass" check_names "$R" 0 0

fx n4d; puts "$R" docs/x.md '/plan /build'
t INSTALL-1.4 d "two names on a line are two findings" check_names "$R" 1 2 "docs/x.md:1|/plan" "docs/x.md:1|/build"

fx n4e
puts "$R" docs/architecture/agents.md 'gimli-implement' 'gimli-test-design' '.claude/agents/gimli-docs.md'
t INSTALL-1.4 e "old agent names are found" check_names "$R" 1 3 "agents.md:1|gimli-implement" "agents.md:2|gimli-test-design" "agents.md:3|gimli-docs"

fx n4f
puts "$R" docs/x.md 'gimli:implement' 'gimli-<kind>' 'gimli-*' 'gimli-plugin' '183-gimli-plugin' 'gimli-logo.png' 'gimli-implementer'
t INSTALL-1.4 f "names that are not agent names pass" check_names "$R" 0 0

fx n4g
puts "$R" docs/changes/9-x/design.md '/plan' 'gimli-implement'
puts "$R" docs/adr/0001-x.md '/plan' 'gimli-implement'
t INSTALL-1.4 g "docs/changes and docs/adr are out of scope" check_names "$R" 0 0

fx n4h
puts "$R" docs/specs/a/spec.md '# A' '' '**Verified by:** `x_test.sh`, /build' 'and gimli-implement' '' 'text'
t INSTALL-1.4 h "a Verified by paragraph under docs/specs is exempt" check_names "$R" 0 0

fx n4i
puts "$R" docs/specs/a/spec.md '- THEN run /build' '' '**Verified by:** x' 'y' '' '/merge'
t INSTALL-1.4 i "only the Verified by paragraph is exempt" check_names "$R" 1 2 "spec.md:1|/build" "spec.md:6|/merge"

fx n4j
puts "$R" .github/workflows/x.yml 'run /merge'
puts "$R" skills/_shared/preamble.md 'see /plan'
puts "$R" agents/demo.md '---' 'description: Called by /build' '---'
puts "$R" docs/a/b/c.md '```' '/test' '```'
t INSTALL-1.4 j "workflows, _shared, frontmatter and fences are all scanned" check_names "$R" 1 4 \
  ".github/workflows/x.yml:1|/merge" "skills/_shared/preamble.md:1|/plan" "agents/demo.md:2|/build" "docs/a/b/c.md:2|/test"

fx n4k
for _f in scripts/README.md templates/CLAUDE.gimli.md vendor/x.md; do lines '/plan' 'gimli-docs' | put "$R" $_f; done
t INSTALL-1.4 k "scripts, templates and vendor are out of scope" check_names "$R" 0 0

fx n4l
printf '/plan \000 binary\n' | put "$R" docs/img.png
lines 'x' '`/plan`' | to_crlf | put "$R" README.md
t INSTALL-1.4 l "a binary file is not read; CRLF leaves no carriage return" check_names "$R" 1 1 "README.md:2|/plan"

fx n4m
puts "$R" README.md 'a' 'b' 'Run `/plan 12` next.'
t INSTALL-1.4 m "trial break: a short skill name in README.md is found" check_names "$R" 1 1 "README.md:3|/plan"

fx n4n
for _s in $STAGES _shared setup extra; do puts "$R" skills/$_s/SKILL.md; done
for _k in $KINDS extra; do puts "$R" agents/$_k.md; done
t INSTALL-1.4 n "both list guards name the extra entry" check_names "$R" 1 2 "skills/|extra" "agents/|extra"

# ---------------------------------------------------------------- INSTALL-1.5

fx d5b; puts "$R" README.md
t INSTALL-1.5 b "no .claude at all" check_dotclaude "$R" 0 0

fx d5c
mkdir -p "$R/.claude/skills" "$R/.claude/agents"
puts "$R" .claude/settings.json
puts "$R" .claude/worktrees/x/.claude/skills/plan/SKILL.md
t INSTALL-1.5 c "empty folders, settings and a worktree's skills are not findings" check_dotclaude "$R" 0 0

fx d5d; puts "$R" .claude/skills/plan/SKILL.md
t INSTALL-1.5 d "a skill left behind is found" check_dotclaude "$R" 1 1 ".claude/skills/plan/SKILL.md|"

fx d5e; puts "$R" .claude/agents/gimli-implement.md; puts "$R" .claude/agents/.gitkeep
t INSTALL-1.5 e "any file under .claude/agents counts" check_dotclaude "$R" 1 2 ".claude/agents/gimli-implement.md|" ".claude/agents/.gitkeep|"

# ---------------------------------------------------------------- INSTALL-4.1

BM='<!-- gimli:begin -->'
EM='<!-- gimli:end -->'
tpl() { puts "$1" templates/CLAUDE.gimli.md '## Rules' 'Follow them.'; }

fx b4b; tpl "$R"
puts "$R" CLAUDE.md '# P' "$BM" '## Rules' 'Follow them.' "$EM" 'More.'
t INSTALL-4.1 b "a block equal to the template passes" check_block "$R" 0 0

fx b4c1; tpl "$R"
lines '# P' "$BM" '## Rules' 'Follow them.' "$EM" 'More.' | to_crlf | put "$R" CLAUDE.md
t INSTALL-4.1 c "CRLF in CLAUDE.md passes" check_block "$R" 0 0
fx b4c2; printf '## Rules\nFollow them.' | put "$R" templates/CLAUDE.gimli.md
puts "$R" CLAUDE.md '# P' "$BM" '## Rules' 'Follow them.' "$EM" 'More.'
t INSTALL-4.1 c "a template without a final newline passes" check_block "$R" 0 0

fx b4d; tpl "$R"
puts "$R" CLAUDE.md '# P' "$BM" '## Rules' 'Follow them!' "$EM"
t INSTALL-4.1 d "a differing line is named" check_block "$R" 1 1 "CLAUDE.md|line 2"

fx b4e; tpl "$R"
puts "$R" CLAUDE.md '# P' "$BM" '' '## Rules' 'Follow them.' "$EM"
t INSTALL-4.1 e "an extra empty line is a difference" check_block "$R" 1 1 "CLAUDE.md|"

_ff=0
fx b4f1; tpl "$R"; puts "$R" CLAUDE.md '# P' 'text'
check_block "$R" > "$T/t.out" 2>&1; [ $? -eq 1 ] && [ "$(grep -c '^FAIL ' "$T/t.out")" -eq 1 ] || _ff=1
fx b4f2; tpl "$R"; puts "$R" CLAUDE.md '# P' "$BM" '## Rules' 'Follow them.'
check_block "$R" > "$T/t.out" 2>&1; [ $? -eq 1 ] && [ "$(grep -c '^FAIL ' "$T/t.out")" -eq 1 ] && grep -q 'end marker' "$T/t.out" || _ff=1
fx b4f3; tpl "$R"; puts "$R" CLAUDE.md "$EM" '## Rules' 'Follow them.' "$BM"
check_block "$R" > "$T/t.out" 2>&1; [ $? -eq 1 ] && [ "$(grep -c '^FAIL ' "$T/t.out")" -eq 1 ] && grep -q 'before' "$T/t.out" || _ff=1
fx b4f4; tpl "$R"; puts "$R" CLAUDE.md "$BM" '## Rules' 'Follow them.' "$EM" "$BM" '## Rules' 'Follow them.' "$EM"
check_block "$R" > "$T/t.out" 2>&1; [ $? -eq 1 ] && [ "$(grep -c '^FAIL ' "$T/t.out")" -eq 1 ] && grep -q 'doubled' "$T/t.out" || _ff=1
fx b4f5; tpl "$R"; puts "$R" CLAUDE.md "$BM " '## Rules' 'Follow them.' "$EM"
check_block "$R" > "$T/t.out" 2>&1; [ $? -eq 1 ] && [ "$(grep -c '^FAIL ' "$T/t.out")" -eq 1 ] || _ff=1
verdict INSTALL-4.1 "f, broken, missing, reversed, doubled and padded markers are each rejected" "$_ff"

fx b4g; puts "$R" CLAUDE.md "$BM" '## Rules' 'Follow them.' "$EM"
t INSTALL-4.1 g "no template" check_block "$R" 1 1 "|templates/CLAUDE.gimli.md"

# ---------------------------------------------------------------- INSTALL-4.2

A=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
B=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
wf() { # <root> <rel> <line>...
  _wr=$1
  _wp=$2
  shift 2
  puts "$_wr" "$_wp" 'jobs:' '  x:' '    steps:' "$@"
}

fx p4b
wf "$R" .github/workflows/ci.yml "      - uses: actions/checkout@$A # v7.0.1"
wf "$R" templates/workflows/ci.yml "      - uses: actions/checkout@$A # v7.0.1"
t INSTALL-4.2 b "equal SHA pins pass" check_pins "$R" 0 0

fx p4c
wf "$R" .github/workflows/ci.yml "      - uses: actions/checkout@$A"
wf "$R" templates/workflows/ci.yml "      - uses: actions/checkout@$B"
t INSTALL-4.2 c "different pins are named with both places" check_pins "$R" 1 1 "actions/checkout|$A" "actions/checkout|$B" "actions/checkout|.github/workflows/ci.yml:4" "actions/checkout|templates/workflows/ci.yml:4"

fx p4d
wf "$R" .github/workflows/ci.yml "      - uses: actions/checkout@$A"
wf "$R" templates/workflows/ci.yaml 'uses: "actions/checkout@'$A'"' "      uses: 'actions/checkout@$A'" "uses: actions/checkout@$A"
t INSTALL-4.2 d "quotes, indentation and the .yaml extension do not matter" check_pins "$R" 0 0

fx p4e
wf "$R" .github/workflows/ci.yml "      - uses: actions/checkout@$A"
wf "$R" templates/workflows/ci.yml "      - uses: actions/checkout@$A" "      - uses: anthropics/claude-code-action@$B"
t INSTALL-4.2 e "an action in one folder only is not compared" check_pins "$R" 0 0

fx p4f
wf "$R" .github/workflows/ci.yml "      - uses: actions/checkout@v4"
wf "$R" templates/workflows/ci.yml "      - uses: actions/checkout@v4"
t INSTALL-4.2 f "a tag is not a commit SHA" check_pins "$R" 1 1 "actions/checkout|SHA"

fx p4g
wf "$R" .github/workflows/ci.yml "      - uses: actions/checkout@$A"
wf "$R" .github/workflows/other.yml "      - uses: actions/checkout@$B"
wf "$R" templates/workflows/ci.yml "      - uses: actions/checkout@$A"
t INSTALL-4.2 g "two refs in .github/workflows are named together" check_pins "$R" 1 1 "actions/checkout|$A" "actions/checkout|$B"

fx p4h
wf "$R" .github/workflows/ci.yml "      - uses: ./local-action" "      - uses: docker://alpine:3" "      - uses: actions/checkout@$A"
wf "$R" templates/workflows/ci.yml "      - uses: ./local-action" "      - uses: docker://alpine:3" "      - uses: actions/checkout@$A"
t INSTALL-4.2 h "local and docker actions are skipped" check_pins "$R" 0 0

fx p4i1
wf "$R" .github/workflows/ci.yml "      - uses: actions/checkout@$A"
wf "$R" templates/workflows/ci.yml "      - uses: actions/checkout@$A"
for _f in .github/workflows/ci.yml templates/workflows/ci.yml; do to_crlf < "$R/$_f" > "$T/crlf.tmp"; cp "$T/crlf.tmp" "$R/$_f"; done
t INSTALL-4.2 i "CRLF files pass" check_pins "$R" 0 0
UP=$(printf '%s' "$A" | tr a-f A-F)
fx p4i2
wf "$R" .github/workflows/ci.yml "      - uses: actions/checkout@$UP"
wf "$R" templates/workflows/ci.yml "      - uses: actions/checkout@$UP"
t INSTALL-4.2 i "an upper-case ref is not a lowercase SHA" check_pins "$R" 1 1 "actions/checkout|SHA"

fx p4j1
wf "$R" .github/workflows/ci.yml "      - uses: actions/checkout@$A"
mkdir -p "$R/templates/workflows"
t INSTALL-4.2 j "no workflow in templates/workflows" check_pins "$R" 1 1 "|templates/workflows/"
fx p4j2
wf "$R" .github/workflows/ci.yml "      - uses: actions/checkout@$A"
wf "$R" templates/workflows/ci.yml "      - uses: anthropics/claude-code-action@$B"
t INSTALL-4.2 j "no action used in both folders" check_pins "$R" 1 1 "|no action is used in both"

# ---------------------------------------------------------------- the step rule

fx s1
t "text rule-in-its-step" a "documents without the rule fail" check_step_rule "$R" 1 4

# ---------------------------------------------------------------- summary

echo "plugin_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
