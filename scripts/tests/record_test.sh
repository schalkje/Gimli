#!/usr/bin/env sh
# Test record.sh, which writes the records of Test, Evidence and Assess from green CI.
#
#   sh scripts/tests/record_test.sh
#
# The script runs in a small repository in a temporary directory, against a stub
# named gh that answers from files recorded there, so no network and no real gh is
# used. The stub does not apply the --jq filters: its files hold what they give.
# The lines name no ID: only SKILL-15.4 is about this script, and that also needs a run
# of the skill. The trigger text is built from parts, so this file never holds it.
# Prints one line per case and a summary; exits 1 if any case fails.

set -u

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SCRIPT=$HERE/../record.sh

TOP=$(mktemp -d) || exit 1
trap 'rm -rf "$TOP"' EXIT
trap 'exit 1' HUP INT TERM
mkdir "$TOP/bin"

GIT_CONFIG_GLOBAL=$TOP/gitconfig
GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
printf '[user]\n\tname = t\n\temail = t@example.invalid\n[init]\n\tdefaultBranch = main\n[core]\n\tautocrlf = false\n' > "$TOP/gitconfig"

# Every write is a line in $STUB/writes. A missing answer is a failed read.
cat > "$TOP/bin/gh" <<'STUB'
#!/bin/sh
case "$1 $2 $3" in
  "pr view 7")
    case "$*" in
      *headRefOid*)
        # The second line, when there is one, is the head from the second read on.
        cat "$STUB/head" | head -n 1
        [ "$(grep -c '' "$STUB/head")" -lt 2 ] || { sed 1d "$STUB/head" > "$STUB/next"; cat "$STUB/next" > "$STUB/head"; } ;;
      *baseRefName*) echo main ;;
      *) cat "$STUB/body"; echo ;;
    esac ;;
  "pr checks 7")
    [ ! -f "$STUB/said" ] || { cat "$STUB/said" >&2; exit 1; }
    cat "$STUB/checks" ;;
  "issue view 5") cat "$STUB/issue" ;;
  "run view 90")
    # log2, when it is there, is the log of the second job.
    case "$*" in *902*) [ ! -f "$STUB/log2" ] || { cat "$STUB/log2"; exit; } ;; esac
    cat "$STUB/log" ;;
  "pr comment 7")
    echo comment >> "$STUB/writes"
    cat "$5" > "$STUB/comment"
    echo https://github.com/o/r/pull/7#issuecomment-1 ;;
  "pr edit 7")
    [ ! -f "$STUB/no-edit" ] || { echo "HTTP 502" >&2; exit 1; }
    echo edit >> "$STUB/writes"
    cat "$5" > "$STUB/body" ;;
  *) echo "gh stub: $*" >&2; exit 97 ;;
esac
STUB
chmod 755 "$TOP/bin/gh"
PATH="$TOP/bin:$PATH"
export PATH

# The repository: a spec with three scenarios, of which the change edits one.
git init -q "$TOP/repo"
cd "$TOP/repo" || exit 1
mkdir -p docs/specs/a
printf '# P\n\n## Testing\n\nText with `code`.\n\n- `sh scripts/trace.sh`: runs all.\n- `npm test | tee log`: the unit tests.\n\n## Other\n\n- `not a test`\n' > CLAUDE.md
printf '# A\n\n#### Scenario CAP-1.1: One\n\ntext\n\n#### Scenario CAP-1.2: Two\n\ntext\n\n#### Scenario CAP-1.3: Three\n\ntext\n' > docs/specs/a/spec.md
echo old > docs/a.md
echo old > docs/b.md
git add -A && git commit -q -m base
git update-ref refs/remotes/origin/main HEAD

# The branch short: a change that edits a document and removes one.
git checkout -q -b short
echo new > docs/a.md
rm docs/b.md
git commit -q -a -m short
SHORT=$(git rev-parse HEAD)
git checkout -q main

# The branch main: the change that edits a scenario.
awk '/CAP-1.2/ { on = 1 } on && /^text$/ { print "other"; on = 0; next } { print }' docs/specs/a/spec.md > "$TOP/new"
cat "$TOP/new" > docs/specs/a/spec.md
git commit -q -a -m change
HEAD=$(git rev-parse HEAD)

LINUX=https://github.com/o/r/actions/runs/90/job/901
WINDOWS=https://github.com/o/r/actions/runs/90/job/902

# start: a green pull request and a whole folder.
start() {
  rm -rf "$T/in" "$STUB"
  mkdir "$T/in" "$STUB"
  : > "$STUB/writes"
  echo "$HEAD" > "$STUB/head"
  printf 'pass\t%s\ttrace (ubuntu-latest)\npass\t%s\ttrace (windows-latest)\nskipping\t%s\textra\nend\n' "$LINUX" "$WINDOWS" "$WINDOWS" > "$STUB/checks"
  printf '### Goal\n\nAs AC9: said\n\n### Acceptance criteria\n\n- [ ] AC1: one\n- [ ] AC2: two\n\n### Expected test evidence\n\nAC3: no\n' > "$STUB/issue"
  {
    log '##[group]Run sh scripts/trace.sh'
    log 'sh scripts/trace.sh; echo only echoed'
    log '##[endgroup]'
    log 'trace.sh: [1/1] a_test.sh finished in 1 s'
    log '12 unit tests passed'
    log 'CAP-1.1 tested a_test.sh'
    log 'CAP-1.2 tested a_test.sh'
    log 'CAP-1.3 not-yet later'
  } > "$STUB/log"
  printf 'sh scripts/trace.sh | trace (ubuntu-latest) | a_test.sh finished\nnpm test | tee log | trace (windows-latest) | unit tests passed\n' > "$T/in/commands"
  printf -- '- AC1: a_test.sh passed\n- AC2: checked by CAP-1.3\n' > "$T/in/criteria.md"
  printf '## Summary\n\n<!-- What. -->\n\n## Linked issue\n\nCloses #5\n\n## Acceptance criteria and evidence\n\n| Criterion | Evidence |\n|---|---|\n| AC1 | |\n\n## Documentation\n\n## Test output\n\n## Known limitations\n\n## Deviations from plan\n\n## Risk assessment\n\n**Tier:** risk:\n' > "$STUB/body"
  echo 'What changed.' > "$T/in/summary.md"
  printf '| Criterion | Evidence |\n|---|---|\n| AC1 | the test |\n| AC2 | the log |\n' > "$T/in/evidence.md"
  echo '- `docs/a.md`: more.' > "$T/in/documentation.md"
  echo 'All green.' > "$T/in/test-output.md"
  echo 'None' > "$T/in/limitations.md"
  echo 'None' > "$T/in/deviations.md"
  echo 'Only text a reader sees.' > "$T/in/risk.md"
}
log() { printf 'trace (ubuntu-latest)\tRun the tests\t2026-12-29T13:01:32.7885008Z %s\n' "$1"; }

run() { OUT=$(sh "$SCRIPT" "$1" 5 7 "$T/in" 2> "$T/err"); RC=$?; }
report() { # <description> <status>
  if [ "$2" -eq 0 ]; then
    echo "ok record: $1"
  else
    echo "FAIL record: $1"
    echo "  status $RC, output: $OUT, error: $(cat "$T/err")"
  fi
}
# refused <command> <status> <words> <description>: the status, the words in the
# last line of the error, which says at status 1 that nothing is written, no output
# and no write.
refused() {
  run "$1"
  _end=""
  [ "$2" -ne 1 ] || _end='; nothing written'
  tail -n 1 "$T/err" > "$T/last"
  [ "$RC" -eq "$2" ] && [ -z "$OUT" ] && [ ! -s "$STUB/writes" ] &&
    grep -qF -- "$3" "$T/last" && grep -q -- "$_end\$" "$T/last"
  report "$1: $4" $?
}
has() { grep -qxF -- "$1" "$STUB/comment"; }

# --- The cases, in groups that run side by side, each in a folder of its own ---

group_test() {
start
run test
[ "$RC" -eq 0 ] && [ "$(cat "$STUB/writes")" = comment ] &&
  [ "$OUT" = "https://github.com/o/r/pull/7#issuecomment-1" ] && [ "$(head -n 1 "$STUB/comment")" = "## Test" ] &&
  has "Tested head: $HEAD"
report "test: one comment, headed and with the tested head" $?
has '- `sh scripts/trace.sh`: passed in CI, job trace (ubuntu-latest), https://github.com/o/r/actions/runs/90' &&
  has '- `npm test | tee log`: passed in CI, job trace (windows-latest), https://github.com/o/r/actions/runs/90'
report "test: a line with the run link per command" $?
has '- trace (ubuntu-latest): pass, https://github.com/o/r/actions/runs/90' &&
  has '- extra: skipped, https://github.com/o/r/actions/runs/90'
report "test: a line with the run link per check" $?
has 'CAP-1.2 tested a_test.sh' && has 'CAP-1.3 not-yet later' && ! grep -q 'CAP-1.1' "$STUB/comment"
report "test: the lines of the scenarios the diff changes and the criteria name, no others" $?
has '- AC1: a_test.sh passed' && has '- AC2: checked by CAP-1.3'
report "test: a line per criterion" $?
grep -qF 'issuecomment-1' "$T/in/test-output.md" && grep -qF 'CAP-1.2 tested' "$T/in/test-output.md"
report "test: the text for the Test output section" $?

start
echo 'Checked by hand: it works.' > "$T/in/notes.md"
echo 'CAP-1.1' > "$T/in/scenarios"
run test
[ "$RC" -eq 0 ] && has 'Checked by hand: it works.' && has 'CAP-1.1 tested a_test.sh'
report "test: notes and more scenarios" $?

start
awk '{ printf "%s\r\n", $0 }' CLAUDE.md > "$T/new"; cat "$T/new" > CLAUDE.md
awk '{ printf "%s\r\n", $0 }' "$T/in/commands" > "$T/new"; cat "$T/new" > "$T/in/commands"
awk '{ printf "%s\r\n", $0 }' "$STUB/checks" > "$T/new"; cat "$T/new" > "$STUB/checks"
run test
[ "$RC" -eq 0 ] && has '- `sh scripts/trace.sh`: passed in CI, job trace (ubuntu-latest), https://github.com/o/r/actions/runs/90'
report "test: files and answers with CRLF" $?
git checkout -q CLAUDE.md

}

# What both commands ask of the pull request and the issue.
group_shared_test() { shared test; }
group_shared_body() { shared body; }
shared() {
  c=$1
  for b in fail pending cancel; do
    start
    sed "s/^pass\(.*windows\)/$b\1/" "$STUB/checks" > "$T/new"; cat "$T/new" > "$STUB/checks"
    refused $c 1 "trace (windows-latest) is $b" "a check that is $b"
  done
  start; grep -v '^pass' "$STUB/checks" > "$T/new"; cat "$T/new" > "$STUB/checks"
  refused $c 1 "no check of #7 passed" "only skipped checks"
  start; echo "no checks reported on the 'x' branch" > "$STUB/said"
  refused $c 1 "has no check" "no check at all"
  start; echo "HTTP 502" > "$STUB/said"
  refused $c 3 "could not read the checks" "a failed read of the checks"
  start; sed '$d' "$STUB/checks" > "$T/new"; cat "$T/new" > "$STUB/checks"
  refused $c 3 "could not read the checks" "an answer about the checks that breaks off"
  start; echo 0000000000000000000000000000000000000000 > "$STUB/head"
  refused $c 1 "the head of #7 is 0000" "another head than the checkout"
  start; echo 0000000000000000000000000000000000000000 >> "$STUB/head"
  refused $c 1 "the head of #7 is 0000" "a head that moves during the run"
  start; rm "$STUB/head"
  refused $c 3 "could not read the head" "a failed read of the head"
  start; rm "$STUB/issue"
  refused $c 3 "could not read issue #5" "a failed read of the issue"
  start; printf '### Goal\n\nx\n' > "$STUB/issue"
  refused $c 1 "no acceptance criteria" "an issue without criteria"
}

group_folder() {
for f in commands criteria.md; do
  start; rm "$T/in/$f"
  refused test 1 "the file $f is missing" "without $f"
done
start; echo '- AC1: only' > "$T/in/criteria.md"
refused test 1 "no line for AC2" "a criterion without a line"
start; sed 1d "$T/in/commands" > "$T/new"; cat "$T/new" > "$T/in/commands"
refused test 1 "differ on: sh scripts/trace.sh" "a listed command without a line"
start; echo 'make x | trace (ubuntu-latest) | done' >> "$T/in/commands"
refused test 1 "differ on: make x" "a command that is not listed"
start; echo 'sh scripts/trace.sh' > "$T/in/commands"
refused test 1 "without a command, a check and a text" "a line without a check"
}

group_log() {
start; sed 's/(ubuntu-latest)/(other)/' "$T/in/commands" > "$T/new"; cat "$T/new" > "$T/in/commands"
refused test 1 "no check named 'trace (other)' passed" "a check that is not there"
start; sed 's/| trace (ubuntu-latest) |/| extra |/' "$T/in/commands" > "$T/new"; cat "$T/new" > "$T/in/commands"
refused test 1 "no check named 'extra' passed" "a check that was skipped"
start; sed 's/a_test.sh finished/only echoed/' "$T/in/commands" > "$T/new"; cat "$T/new" > "$T/in/commands"
refused test 1 "nothing shows that sh scripts/trace.sh ran" "a text that is only in GitHub's echo of the step"
start; rm "$STUB/log"
refused test 3 "could not read the log" "a failed read of the log"
start; printf 'ask %sclaude\n' '@' > "$T/in/notes.md"
refused test 1 "the at-sign" "the trigger text"
printf '# P\n\n### Testing\n\n- `x`\n' > CLAUDE.md
start
refused test 1 "no '## Testing' section" "a project without test commands"
git checkout -q CLAUDE.md

}

# A record that says less than the truth.
group_truth() {
start
git update-ref -d refs/remotes/origin/main
refused test 3 "could not compare with origin/main" "a base that is not there"
git update-ref refs/remotes/origin/main HEAD~1

start
cd docs/specs || exit 1
run test
cd "$T/repo" || exit 1
[ "$RC" -eq 0 ] && has 'CAP-1.2 tested a_test.sh'
report "test: from a subfolder" $?

start
sed 's/| npm test .*//; s/^npm test.*/sh other trace.sh | trace (windows-latest) | unit tests/' "$T/in/commands" > "$T/new"; cat "$T/new" > "$T/in/commands"
sed 's/`npm test | tee log`/`sh other trace.sh`/' CLAUDE.md > "$T/new"; cat "$T/new" > CLAUDE.md
grep -v 'CAP-' "$STUB/log" > "$STUB/log2"
run test
[ "$RC" -eq 0 ] && has 'CAP-1.2 tested a_test.sh' && [ "$(grep -c '^CAP-1.2' "$STUB/comment")" -eq 1 ]
report "test: a second command with trace.sh in it keeps the lines of the first" $?
git checkout -q CLAUDE.md

start
grep -v 'CAP-1.2' "$STUB/log" > "$T/new"; cat "$T/new" > "$STUB/log"
run test
[ "$RC" -eq 0 ] && grep -q '^Touched, but without a line .*: CAP-1.2$' "$STUB/comment" && ! grep -q 'touches no scenario' "$STUB/comment"
report "test: a touched scenario without a line is named" $?

start
log 'CAP-1.2 not-run -' >> "$STUB/log"
run test
[ "$RC" -eq 0 ] && has 'CAP-1.2 tested a_test.sh' && ! grep -q 'not-run' "$STUB/comment"
report "test: a partial run besides a full one adds no line" $?
start
sed 's/CAP-1.2 tested a_test.sh/CAP-1.2 not-run -/' "$STUB/log" > "$T/new"; cat "$T/new" > "$STUB/log"
run test
[ "$RC" -eq 0 ] && has 'CAP-1.2 not-run -' && ! grep -q 'Touched, but' "$STUB/comment"
report "test: a scenario that only a partial run names" $?

start
echo '- AC1: x' > "$T/in/criteria.md"; echo '- AC2: y' >> "$T/in/criteria.md"
git update-ref refs/remotes/origin/main HEAD
run test
[ "$RC" -eq 0 ] && has 'The change touches no scenario.' && ! grep -q 'Touched, but' "$STUB/comment"
report "test: a change that touches no scenario" $?
git update-ref refs/remotes/origin/main HEAD~1

}

group_text() {
start
log "CAP-1.2 tested ask @""claude" >> "$STUB/log"
refused test 1 "the lines of the log, contains the at-sign" "the trigger text in the log"

start
{ log '##[group]Results'; log 'grouped passed'; log '##[endgroup]'; } >> "$STUB/log"
sed 's/a_test.sh finished/grouped passed/' "$T/in/commands" > "$T/new"; cat "$T/new" > "$T/in/commands"
run test
[ "$RC" -eq 0 ]
report "test: a text in a group of the command's own" $?

start
printf '# P\n\n## Testing\n\n```sh\n# install first\n- `no command`\n```\n\n- Runs everything,\n  from the root: `sh scripts/trace.sh`, not `x`.\n- `npm test | tee log`\n\nThen `not one`.\n' > CLAUDE.md
run test
[ "$RC" -eq 0 ]
report "test: a bullet of two lines, after a code block with a comment" $?
git checkout -q CLAUDE.md

# The change is after a code block with a comment, and removes another scenario.
start
printf '# A\n\n#### Scenario CAP-1.1: One\n\n```sh\n# comment\n```\n\nold\n\n#### Scenario CAP-1.2: Two\n\ntext\n' > docs/specs/a/spec.md
git commit -q -a -m fence
git update-ref refs/remotes/origin/main HEAD
printf '# A\n\n#### Scenario CAP-1.1: One\n\n```sh\n# comment\n```\n\nnew\n' > docs/specs/a/spec.md
git commit -q -a -m fence2
git rev-parse HEAD > "$STUB/head"
grep -v 'CAP-1.2' "$STUB/log" > "$T/new"; cat "$T/new" > "$STUB/log"
run test
[ "$RC" -eq 0 ] && has 'CAP-1.1 tested a_test.sh' && grep -q '^Touched, but .*: CAP-1.2$' "$STUB/comment"
report "test: a change after a code block, and a removed scenario" $?
}

group_names() {
start
printf 'pass\t%s\ttest\npass\t%s\ttest\nend\n' "$LINUX" "$WINDOWS" > "$STUB/checks"
log 'only in the second' > "$STUB/log2"
printf 'sh scripts/trace.sh | test | a_test.sh finished\nnpm test | tee log | test | only in the second\n' > "$T/in/commands"
run test
[ "$RC" -eq 0 ] && has 'CAP-1.2 tested a_test.sh'
report "test: two jobs with one name" $?

start
sed 's/trace (ubuntu-latest)/build (src\\\\app)/' "$STUB/checks" > "$T/new"; cat "$T/new" > "$STUB/checks"
sed 's/trace (ubuntu-latest)/build (src\\app)/' "$T/in/commands" > "$T/new"; cat "$T/new" > "$T/in/commands"
run test
[ "$RC" -eq 0 ] && grep -qF -- '- build (src\app): pass' "$STUB/comment"
report "test: a check with a backslash in its name" $?

start
printf '### Acceptance criteria\n\n- [ ] AC1: one, unlike\n  AC9: of issue 3\n- [x] AC2: two, not AC8: that\n' > "$STUB/issue"
run test
[ "$RC" -eq 0 ]
report "test: a criterion that mentions another" $?
}

group_body() {
start
run body
[ "$RC" -eq 0 ] && [ "$(grep -c edit "$STUB/writes")" -eq 6 ] &&
  awk '/^## / { h = $0 } { print h "|" $0 }' "$STUB/body" > "$T/flat" &&
  grep -qxF '## Summary|What changed.' "$T/flat" &&
  grep -qxF '## Acceptance criteria and evidence|| AC2 | the log |' "$T/flat" &&
  grep -qxF '## Documentation|- `docs/a.md`: more.' "$T/flat" &&
  grep -qxF '## Test output|All green.' "$T/flat" &&
  grep -qxF '## Known limitations|None' "$T/flat" &&
  grep -qxF '## Deviations from plan|None' "$T/flat"
report "body: every section from its file" $?
grep -qxF '## Linked issue|Closes #5' "$T/flat" && grep -qxF '## Risk assessment|**Tier:** risk:' "$T/flat"
report "body: the linked issue and the risk assessment stay" $?

}

group_files() {
for f in summary evidence documentation test-output limitations deviations; do
  start; rm "$T/in/$f.md"
  refused body 1 "the file $f.md is missing" "without $f.md"
done
}

group_content() {
start; echo ' ' > "$T/in/limitations.md"
refused body 1 "limitations.md is empty" "an empty file"
start; printf 'x\n\n```text\ny\n' > "$T/in/limitations.md"
refused body 1 "limitations.md has a code fence that is not closed" "an open code fence"
start; sed '/AC2/d' "$T/in/evidence.md" > "$T/new"; cat "$T/new" > "$T/in/evidence.md"
refused body 1 "no evidence for AC2" "a criterion without a row"
start; sed 's/the log/missing: a run/' "$T/in/evidence.md" > "$T/new"; cat "$T/new" > "$T/in/evidence.md"
refused body 1 "the evidence for AC2 is missing" "a criterion whose evidence is missing"
start; echo 'None.' > "$T/in/documentation.md"
refused body 1 "None without a reason" "a bare None for the documentation"
start; printf 'x\n\n```text\n## Test\n<!-- y -->\n```\n' > "$T/in/limitations.md"
mkdir "$T/repo/scripts"
cp "$SCRIPT" "$HERE/../pr-section.sh" "$HERE/../lib.sh" "$T/repo/scripts/" 2> /dev/null
OUT=$(cd "$T/repo/docs/specs" && sh ../../scripts/record.sh body 5 7 "$T/in" 2> "$T/err"); RC=$?
rm -r "$T/repo/scripts"
[ "$RC" -eq 0 ] && grep -qx '## Test' "$STUB/body"
report "body: a heading in pasted output, and a relative path from a subfolder" $?
start; printf 'x\n## Risk assessment\n' > "$T/in/deviations.md"
refused body 1 "deviations.md has a level-2 heading" "a file that would end its section"
start; grep -v '^## Known' "$STUB/body" > "$T/new"; cat "$T/new" > "$STUB/body"
refused body 1 "cannot read the section '## Known limitations'" "a body without one of the sections"

}

# --- The short path ---

# on_commit <commit>: the change is that commit.
on_commit() { git checkout -q "$1" && HEAD=$(git rev-parse HEAD); }

group_short() {
on_commit "$SHORT"
start
run short
_url=https://github.com/o/r/pull/7#issuecomment-1
{
  echo "$_url"
  for h in 'Acceptance criteria and evidence' Documentation 'Test output' 'Known limitations' 'Deviations from plan' 'Risk assessment'; do
    echo "#7: '## $h' replaced"
  done
} > "$T/want"
[ "$RC" -eq 0 ] && [ "$OUT" = "$(cat "$T/want")" ] &&
  [ "$(tr '\n' ' ' < "$STUB/writes")" = 'comment edit edit edit edit edit edit ' ]
report "short: one comment, then the six sections" $?

cat > "$T/want" <<COMMENT
## Short path

Tested head: $SHORT

**Commands**

- \`sh scripts/trace.sh\`: passed in CI, job trace (ubuntu-latest), https://github.com/o/r/actions/runs/90
- \`npm test | tee log\`: passed in CI, job trace (windows-latest), https://github.com/o/r/actions/runs/90

**CI checks**

- trace (ubuntu-latest): pass, https://github.com/o/r/actions/runs/90
- trace (windows-latest): pass, https://github.com/o/r/actions/runs/90
- extra: skipped, https://github.com/o/r/actions/runs/90

**Scenarios this change touches**, from the log of trace (ubuntu-latest), trace (windows-latest):

\`\`\`text
CAP-1.3 not-yet later
\`\`\`

**Acceptance criteria**

- AC1: a_test.sh passed
- AC2: checked by CAP-1.3

**Documents changed**

- \`docs/a.md\`: changed
- \`docs/b.md\`: removed

**Known limitations**

None

**Deviations from plan**

None

**Risk:** risk:low. Only text a reader sees.
COMMENT
diff "$T/want" "$STUB/comment" > "$T/err"
report "short: the whole comment" $?

_see="See the [Short path record]($_url)."
{
  printf '## Summary\n\n<!-- What. -->\n\n## Linked issue\n\nCloses #5\n'
  for h in 'Acceptance criteria and evidence' Documentation 'Test output' 'Known limitations' 'Deviations from plan'; do
    printf '\n## %s\n\n%s\n' "$h" "$_see"
  done
  printf '\n## Risk assessment\n\n**Tier:** risk:low\n\n%s\n' "$_see"
} > "$T/want"
# $( ) drops the line ends at the end, which are not the same after a write.
[ "$(cat "$STUB/body")" = "$(cat "$T/want")" ] || { diff "$T/want" "$STUB/body" > "$T/err"; false; }
report "short: the body links to the comment, the summary and the linked issue stay" $?

start
echo more > docs/c.md
git add docs/c.md && git commit -q -m more
git rev-parse HEAD > "$STUB/head"
printf 'Checked by hand: it works.' > "$T/in/notes.md"
echo 'CAP-1.1' > "$T/in/scenarios"
run short
[ "$RC" -eq 0 ] && has 'CAP-1.1 tested a_test.sh' && has '- `docs/c.md`: added' &&
  [ "$(grep -A 2 '^Checked by hand' "$STUB/comment" | tr '\n' '|')" = 'Checked by hand: it works.||**Documents changed**|' ]
report "short: notes, more scenarios and an added document" $?

on_commit "$SHORT"
start; : > "$STUB/no-edit"
run short
[ "$RC" -eq 3 ] && [ "$OUT" = "$_url" ] && [ "$(cat "$STUB/writes")" = comment ] &&
  tail -n 1 "$T/err" | grep -qF "stopped at the section '## Acceptance criteria and evidence'"
report "short: a failed write of the body names the comment and the section" $?
}

group_short_files() {
on_commit "$SHORT"
# A copy of the scripts, for a stub of short-path.sh next to it.
mkdir "$T/scripts"
cp "$SCRIPT" "$HERE/../pr-section.sh" "$HERE/../lib.sh" "$T/scripts/"
_real=$SCRIPT
SCRIPT=$T/scripts/record.sh
for s in 'exit 3' 'exit 1'; do
  start; echo "$s" > "$T/scripts/short-path.sh"
  refused short 3 "could not judge the files of the change" "a short-path.sh with only: $s"
done
SCRIPT=$_real

mkdir scripts
echo : > scripts/x.sh
git add scripts/x.sh && git commit -q -m script
on_commit HEAD
start
refused short 1 "the change does not qualify: scripts/x.sh: not an .md file" "a script in the change"
on_commit origin/main
start
refused short 1 "the change does not qualify: no file changed" "no file changed"
on_commit "$SHORT"
start
git update-ref -d refs/remotes/origin/main
refused short 3 "could not compare with origin/main" "a base that is not there"
}

group_short_folder() {
on_commit "$SHORT"
for f in commands criteria.md limitations.md deviations.md risk.md; do
  start; rm "$T/in/$f"
  refused short 1 "the file $f is missing" "without $f"
done
start; echo 'And more.' >> "$T/in/risk.md"
refused short 1 "the file risk.md is not one line" "a reason of two lines"
for f in limitations.md deviations.md; do
  start; printf 'x\n\n```text\ny\n' > "$T/in/$f"
  refused short 1 "the file $f has a code fence that is not closed" "an open code fence in $f"
done
start; printf 'ask %sclaude\n' '@' > "$T/in/risk.md"
refused short 1 "the file risk.md contains the at-sign" "the trigger text"
start; echo '- AC1: only' > "$T/in/criteria.md"
refused short 1 "criteria.md has no line for AC2" "a criterion without a line"
start; echo 'make x | trace (ubuntu-latest) | done' >> "$T/in/commands"
refused short 1 "differ on: make x" "a command that is not listed"
}

group_short_ci() {
on_commit "$SHORT"
start; sed 's/a_test.sh finished/not there/' "$T/in/commands" > "$T/new"; cat "$T/new" > "$T/in/commands"
refused short 1 "nothing shows that sh scripts/trace.sh ran" "a text that is not in the log"
start; sed 's/^pass\(.*windows\)/fail\1/' "$STUB/checks" > "$T/new"; cat "$T/new" > "$STUB/checks"
refused short 1 "trace (windows-latest) is fail" "a check that failed"
start; echo 0000000000000000000000000000000000000000 >> "$STUB/head"
refused short 1 "the head of #7 is 0000" "a head that moves during the run"
start; sed '/^## Risk/,$d' "$STUB/body" > "$T/new"; cat "$T/new" > "$STUB/body"
refused short 1 "cannot read the section '## Risk assessment'" "a body without the last section"
start; printf '\n```text\ny\n' >> "$T/in/criteria.md"
refused short 1 "the file criteria.md has a code fence that is not closed" "an open code fence in criteria.md"
start; printf '```text\ny\n' > "$T/in/notes.md"
refused short 1 "the file notes.md has a code fence that is not closed" "an open code fence in notes.md"
}

group_usage() {
start
for a in "test 5 7" "other 5 7 $T/in" "test x 7 $T/in" "test 7 7 $T/in" "short 5 7"; do
  # shellcheck disable=SC2086
  OUT=$(sh "$SCRIPT" $a 2> "$T/err"); RC=$?
  [ "$RC" -eq 2 ] && [ ! -s "$STUB/writes" ]
  report "usage error: ${a%% "$T"*}" $?
done

}

GROUPS_="test shared_test shared_body folder log truth text names body files content short short_files short_folder short_ci usage"
for _g in $GROUPS_; do
  (
    T=$TOP/$_g
    STUB=$T/stub
    export STUB
    mkdir "$T"
    cp -R "$TOP/repo" "$T/repo" && cd "$T/repo" || exit 1
    group_$_g
    echo done > "$T/done"
  ) > "$TOP/$_g.out" 2>&1 &
done
wait

# A group that stopped early is a failure, whatever its lines say.
for _g in $GROUPS_; do
  [ -f "$TOP/$_g/done" ] || echo "FAIL record: the group $_g stopped early" >> "$TOP/$_g.out"
  cat "$TOP/$_g.out"
done > "$TOP/all"
cat "$TOP/all"
PASS=$(grep -c '^ok ' "$TOP/all")
FAIL=$(grep -c '^FAIL ' "$TOP/all")
echo "record_test: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && [ "$PASS" -gt 0 ]
