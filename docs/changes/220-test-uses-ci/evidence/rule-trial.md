# Trial of the rule in "Test commands and CI"

Part of the [design](../design.md) of #220. On 2026-12-26 agents that had not
seen the expected answers judged the cases of the
[test design](../test-design.md#trial-cases) from the text of section 7 of
[`skills/_shared/preamble.md`](../../../../skills/_shared/preamble.md) alone. Each
round used a new agent. This is written cases, not a real pull request in a
project whose CI leaves a command out; SKILL-3.11 stays "not yet" for that.

| Round | Cases | Matched | What changed after it |
|---|---|---|---|
| 1 | C1 to C16 | 16 | A later command that hides a failure, the same text in another folder, and output that shows a failure were not covered: rule extended, C17 to C19 added |
| 2 | C1 to C19 | 19 | A job that tests another branch, and a job that never appears, were not covered: rule extended, C20 and C21 added |
| 3 | C1 to C21 | 21 | Two clauses added after the round, not tried again: `pull_request_target` never counts, and a copied script does not count when the change edits a file it loads |

## Answers of round 3

| Case | Expected | Answer | Match |
|---|---|---|---|
| C1 | CI covers it | CI covers it | yes |
| C2 | run it locally | run it locally | yes |
| C3 | run it locally | run it locally | yes |
| C4 | run it locally | run it locally | yes |
| C5 | CI covers it | CI covers it | yes |
| C6 | run it locally | run it locally | yes |
| C7 | run it locally | run it locally | yes |
| C8 | run it locally | run it locally | yes |
| C9 | CI covers it | CI covers it | yes |
| C10 | run it locally | run it locally | yes |
| C11 | run it locally | run it locally | yes |
| C12 | neither: Test is blocked | neither: Test is blocked | yes |
| C13 | CI covers it | CI covers it | yes |
| C14 | run it locally | run it locally | yes |
| C15 | run it locally | run it locally | yes |
| C16 | run it locally | run it locally | yes |
| C17 | run it locally | run it locally | yes |
| C18 | run it locally | run it locally | yes |
| C19 | run it locally | run it locally | yes |
| C20 | run it locally | run it locally | yes |
| C21 | run it locally | run it locally | yes |

## Known limits

- A green job whose log shows the command failing is no proof, so the command
  runs locally and that run decides, as before this change. A fault that shows
  only on CI's system can pass that way.
- Two copies of a script that already differed before the change are taken as
  the same script.
