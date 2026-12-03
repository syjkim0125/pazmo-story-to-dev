#!/usr/bin/env bash
# Structure and rule checks for the plugin. Run from anywhere: bash scripts/check.sh
set -u
cd "$(dirname "$0")/.."

fails=0
checks=0
fail() { echo "FAIL: $*"; fails=$((fails + 1)); }

need_file() { checks=$((checks + 1)); [ -f "$1" ] || fail "missing file $1"; }
need_absent() { checks=$((checks + 1)); [ ! -e "$1" ] || fail "should not exist: $1"; }
need_text() { checks=$((checks + 1)); [ -f "$1" ] && grep -qF -- "$2" "$1" || fail "$1 lacks: $2"; }
forbid_fixed() { checks=$((checks + 1)); [ -f "$1" ] && ! grep -qF -- "$2" "$1" || fail "$1 should not contain: $2"; }
frontmatter() { awk -v k="$2" 'NR==1&&$0!="---"{exit} NR>1&&$0=="---"{exit} NR>1{ if (index($0, k": ")==1) { print substr($0, length(k)+3); exit } }' "$1" 2>/dev/null; }
need_front() { checks=$((checks + 1)); [ "$(frontmatter "$1" "$2")" = "$3" ] || fail "$1 frontmatter $2 should be '$3' (got '$(frontmatter "$1" "$2")')"; }

# Manifests
for m in .claude-plugin/plugin.json .claude-plugin/marketplace.json .codex-plugin/plugin.json; do
  checks=$((checks + 1))
  python3 -m json.tool "$m" >/dev/null 2>&1 || fail "$m is not valid JSON"
  need_text "$m" '"version": "0.5.3"'
done

# Layout
need_absent skills/story-qa
need_file skills/story/references/risks.md
for f in assets/STORY.md assets/REVIEW.md references/intake.md references/large.md references/quality.md; do need_file "skills/story/$f"; done
for f in QA-ENV.md qa-dev.yml qa-dev-triage.yml; do need_file "skills/qa/assets/$f"; done
need_absent skills/qa/assets/qa-check.sh

# /story
S=skills/story/SKILL.md
need_front "$S" name story
need_front "$S" disable-model-invocation true
for t in 'In doubt, one size up' 'medium --max-findings 5' 'Example check' 'pazmo-story-to-dev:qa-runner' \
  'security-review' 'PAZMO_NO_TELEMETRY=1 npx -y @pazmo/cli@0.1.3 scan . --json --base <base>' 'in one message' 'Commit everything' 'not run' 'Auto-merge: on' '확인하지 못한 것' '스캐너' 'never sleep or poll'; do
  need_text "$S" "$t"
done
T=skills/story/assets/STORY.md
for t in '## Why' '## What the person will see' '## Scope' '## Human decides' '## Quality bars' '## Done when' 'Size: small | medium | large' 'Status: Draft | Approved'; do need_text "$T" "$t"; done
forbid_fixed "$T" '## QA'

# QA agents
A=agents/qa-runner.md
need_front "$A" name qa-runner
need_front "$A" omitClaudeMd true
need_absent agents/qa-writer.md
need_absent skills/qa/assets/QA-STORY.md
for t in 'free port' 'uncommitted changes' 'No substitute checks' 'one at a time' 'Examples:' 'Target: dev'; do
  need_text agents/qa-runner.md "$t"
done
E=skills/qa/assets/QA-ENV.md
for t in 'Target: local | preview' 'Setup:' 'Preview:' 'Database: in-memory | per-run container | shared'; do need_text "$E" "$t"; done

# /qa
Q=skills/qa/SKILL.md
need_front "$Q" name qa
need_front "$Q" disable-model-invocation true
checks=$((checks + 1)); frontmatter "$Q" argument-hint | grep -qF '[local|preview|dev]' || fail "$Q argument-hint lacks [local|preview|dev]"
for t in 'pazmo-story-to-dev:qa-runner' 'never sleep or poll' 'follow steps 3 and 4'; do
  need_text "$Q" "$t"
done

# README
R=README.md
for t in '/story' '/qa' '@pazmo/cli' 'PAZMO_NO_TELEMETRY' 'PolyForm Shield' 'security-guidance' '0.3.0' '0.4.0'; do need_text "$R" "$t"; done
checks=$((checks + 1)); [ "$(grep -c '/story-qa' "$R")" -le 1 ] || fail "$R mentions /story-qa outside the change note"

# Final-review fixes
need_text skills/story/SKILL.md 'Fix the app, never the plan or anything under `qa/`'
need_text agents/qa-runner.md 'default: `Target` in `docs/qa.md`, else `local`'
need_text skills/qa/SKILL.md 'pass `Target: <target>` to every `qa-runner` start'
need_text agents/qa-runner.md 'within 30 minutes'
need_text agents/qa-runner.md 'edit nothing outside `qa/`'
need_text agents/qa-runner.md 'start no subagents'
need_text agents/qa-runner.md 'temp directory outside the repository'
need_text skills/story/SKILL.md 'if the error is in code this branch changed'
need_text skills/story/SKILL.md 'On `Not run: uncommitted changes`'
need_text skills/qa/SKILL.md 'follow steps 3 and 4 of [../story/SKILL.md](../story/SKILL.md)'
need_text skills/story/SKILL.md 'not the marketplace `code-review` plugin'
need_text skills/story/SKILL.md 'Scanner: ran | ran, partial: <reasons> | not run: <error>'
need_text skills/story/SKILL.md 'Keep the scanner'"'"'s `new` entries'
need_text skills/story/SKILL.md 'exit code 2, or no JSON report, means it did not run'
forbid_fixed skills/story/SKILL.md '@pazmo/cli@0.1.2'
forbid_fixed README.md '@pazmo/cli@0.1.2'
# Medium and large hand steps 3-4 and the review file to a finisher, with a short hand-off
need_text skills/story/SKILL.md 'write a hand-off of at most 15 lines from what you know'
need_text skills/story/SKILL.md 'The diff is the record of what was built'
need_text skills/story/SKILL.md 'Skip its finisher paragraph.'
need_text skills/story/SKILL.md 'more than 8 files or more than 300 inserted lines'
need_text skills/story/SKILL.md 'An example that fails is this work'"'"'s to fix even when the code behaved that way before the branch'
need_text agents/qa-runner.md 'That question is only for Unchanged items'
need_text skills/story/SKILL.md 'when a finisher ran, it did this; use its return'
# Guards: QA scripts that could delete more than their temp folder do not run; a review file that breaks its rules is not committed
need_file hooks/hooks.json
need_file hooks/qa-guard.sh
need_file hooks/review-guard.sh
need_file skills/story/scripts/check-review.sh
checks=$((checks + 1)); python3 -m json.tool hooks/hooks.json >/dev/null 2>&1 || fail "hooks/hooks.json is not valid JSON"
need_text hooks/hooks.json '${CLAUDE_PLUGIN_ROOT}/hooks/qa-guard.sh'
need_text hooks/hooks.json '${CLAUDE_PLUGIN_ROOT}/hooks/review-guard.sh'
need_text agents/qa-runner.md 'Fill only the lines marked `FILL`; keep the temp folder, the cleanup and the port check as they are'
need_text agents/qa-runner.md 'The kit checks every script under `qa/` before it runs'
need_text skills/story/SKILL.md 'scripts/check-review.sh docs/stories/<slug>.review.md'
need_text skills/story/SKILL.md 'each choice that departs from how the code already does the same operation, with the existing way and why not, for a yes or no'
need_text skills/story/assets/REVIEW.md '[Unchanged와 충돌 | 결정과 충돌 | 예시가 틀린 듯 | 두 번 고쳐도 실패]'
need_text skills/story/assets/REVIEW.md '- 테스트: 전체'
G=$(mktemp -d) || { fail "mktemp failed"; G=""; }
if [ -n "$G" ]; then
  mkdir -p "$G/qa"
  printf '#!/usr/bin/env bash\nset -u\nT=$(mktemp -d) || exit 1\ntrap '"'"'rm -rf "${T:?}"'"'"' EXIT\n' > "$G/qa/good.sh"
  printf '#!/usr/bin/env bash\nT=$(mktemp -d)\ntrap '"'"'rm -rf "$T"'"'"' EXIT\nrm -rf .\n' > "$G/qa/bad.sh"
  # the run.sh skeleton in qa-runner.md passes the guard
  awk '/^`qa\/<slug>\.run\.sh` starts from this/{on=1} on&&/^```bash$/{inb=1;next} inb&&/^```$/{exit} inb{print}' agents/qa-runner.md > "$G/qa/skel.sh"
  checks=$((checks + 1)); [ -s "$G/qa/skel.sh" ] && bash -n "$G/qa/skel.sh" 2>/dev/null || fail "the run.sh skeleton in qa-runner.md is missing or not valid bash"
  checks=$((checks + 1)); bash hooks/qa-guard.sh --lint "$G/qa/good.sh" "$G/qa/skel.sh" >/dev/null || fail "qa-guard refuses a safe script: $(bash hooks/qa-guard.sh --lint "$G/qa/good.sh" "$G/qa/skel.sh")"
  checks=$((checks + 1)); [ "$(bash hooks/qa-guard.sh --lint "$G/qa/bad.sh" | wc -l | tr -d ' ')" = 4 ] || fail "qa-guard should report 4 problems in an unsafe script"
  checks=$((checks + 1)); printf '{"tool_input":{"command":"bash qa/bad.sh"},"cwd":"%s"}' "$G" | bash hooks/qa-guard.sh 2>/dev/null; [ $? = 2 ] || fail "qa-guard hook should block running an unsafe script"
  checks=$((checks + 1)); printf '{"tool_input":{"command":"cat qa/bad.sh"},"cwd":"%s"}' "$G" | bash hooks/qa-guard.sh 2>/dev/null || fail "qa-guard hook should let a script be read"
  printf '## 4 근거\n| E1 | script | PASS | ok |\n| E2 | script | FAIL | x |\n- 테스트: 전체 9/9, 새로 깨짐 0 (기준 0), 기준 커밋에서도 실패 0\n- 보안: 지적 없음; 스캐너 ran, security-review ran\n## 5 사람이 정할 것\n- E2 [결정과 충돌]: D1\n## 6 확인하지 못한 것\n- 없음\n## 7 판단\n' > "$G/ok.review.md"
  sed 's/- E2 \[결정과 충돌\]: D1/- E2: already so at the base/' "$G/ok.review.md" > "$G/bad.review.md"
  checks=$((checks + 1)); bash skills/story/scripts/check-review.sh "$G/ok.review.md" >/dev/null || fail "check-review refuses a valid review: $(bash skills/story/scripts/check-review.sh "$G/ok.review.md")"
  checks=$((checks + 1)); ! bash skills/story/scripts/check-review.sh "$G/bad.review.md" >/dev/null || fail "check-review should refuse a failing example without an allowed reason"
  # review-guard: blocks a commit (with any git options) while a broken review file is changed
  mkdir -p "$G/r/docs/stories" && git -C "$G/r" init -q && cp "$G/bad.review.md" "$G/r/docs/stories/x.review.md"
  for c in 'git commit -m x' 'git add -A && git -c user.name=t commit -m x' 'git --no-pager -C . commit -am x'; do
    checks=$((checks + 1)); printf '{"tool_input":{"command":"%s"},"cwd":"%s"}' "$c" "$G/r" | bash hooks/review-guard.sh 2>/dev/null; [ $? = 2 ] || fail "review-guard should block: $c"
  done
  checks=$((checks + 1)); printf '{"tool_input":{"command":"git status; echo commit"},"cwd":"%s"}' "$G/r" | bash hooks/review-guard.sh 2>/dev/null || fail "review-guard should not block a command that does not commit"
  cp "$G/ok.review.md" "$G/r/docs/stories/x.review.md"
  checks=$((checks + 1)); printf '{"tool_input":{"command":"git commit -m x"},"cwd":"%s"}' "$G/r" | bash hooks/review-guard.sh 2>/dev/null || fail "review-guard should let a valid review file be committed"
  rm -rf "${G:?}"
fi
# Temp folders: a failed mktemp must never turn a cleanup into rm -rf of the repository
need_text agents/qa-runner.md 'create one with `T=$(mktemp -d) || exit 1`, delete only with `rm -rf "${T:?}"`'
forbid_fixed skills/story/SKILL.md 'T=$(mktemp -d);'
# The full suite runs once in step 3, even when nothing needs a fix
need_text skills/story/SKILL.md "start the repository's full test suite with the background mode of your shell tool, its output in a file in a temp directory, so it runs once even when nothing needs a fix"
need_text skills/story/SKILL.md 'run that test file alone once more'
# Plans follow how the code already does an operation, or log why not
need_text skills/story/SKILL.md 'find how it does it there and the comment or decision that says why'
need_text skills/story/SKILL.md 'A choice that departs from how the code already does the same operation is always logged'
# The runner reuses the browser docs/qa.md names, and writes it once when missing
need_text agents/qa-runner.md 'read the `Browser` row of `docs/qa.md` and use what it says'
need_text agents/qa-runner.md 'write the row with exactly what worked'
need_text skills/qa/assets/QA-ENV.md '- Browser: <how a headless browser runs here'
need_text README.md 'claude plugin update pazmo-story-to-dev@pazmo-story-to-dev'
need_text skills/story/assets/REVIEW.md 'security-review <ran | not run: reason>'
forbid_fixed skills/qa/assets/qa-dev-triage.yml "the Story's QA line"
# No leftovers of the removed QA Story
for f in skills/qa/assets/qa-dev-triage.yml skills/story/references/large.md skills/story/SKILL.md skills/story/assets/REVIEW.md; do forbid_fixed "$f" '.qa.md'; done
for f in skills/story/SKILL.md skills/story/assets/REVIEW.md skills/story/references/large.md skills/story/references/quality.md; do forbid_fixed "$f" 'scenario'; forbid_fixed "$f" '시나리오'; done
# Apps started for QA must be stoppable under a sandbox: background mode of the shell tool, not nohup/&
need_text agents/qa-runner.md 'background mode of your shell tool'
need_text agents/qa-runner.md '`run_in_background`'
need_text agents/qa-runner.md '`TaskStop`'
need_text agents/qa-runner.md 'Left running:'
need_text agents/qa-runner.md 'Never start it with `&` or `nohup`'
forbid_fixed agents/qa-runner.md 'by that process ID'
need_text skills/qa/SKILL.md 'background mode of your shell tool'
need_text skills/story/SKILL.md 'Left running:'
# QA pre-check: no runner when docs/qa.md cannot start the app; bounded start attempts
need_text skills/story/SKILL.md 'Before starting `qa-runner`'
need_text skills/story/SKILL.md 'still a `<...>` placeholder'
need_text agents/qa-runner.md 'at most one retry'
need_text agents/qa-runner.md 'at most 10 minutes for the ready check'

# One command, three sizes (0.4.0)
S=skills/story/SKILL.md
for t in 'Anything in `references/risks.md` is at least medium' 'Never lower it' 'Do not wait: go to step 2' \
  'Recommend none and mark none as the default' 'never move it to Out of scope yourself' 'Never ask the person about these' \
  'never edit the plan or anything under `qa/`' 'Status: proposed' 'You would notice it is wrong if' \
  'Stop and hand over instead of picking' 'medium --max-findings 10' 'do not argue for your decisions' \
  'The plan stays `Status: Approved`' 'Small work with no QA run is never merged by you' 'the person accepted the final review' \
  'references/intake.md' 'references/large.md' 'references/quality.md' 'assets/REVIEW.md' 'is not an approval' \
  'Only 수락 counts as accepted for step 6' 'before every `qa-runner` start' 'do step 6 first when its conditions hold'; do
  need_text "$S" "$t"
done
L=skills/story/references/large.md
for t in 'read `docs/stories/<slug>.tasks.json` and continue from it' 'Never start two builders at once' 'An instruction is not a lock' \
  'git diff --name-only <before> HEAD' 'Only the runner'"'"'s result changes a task to `passed`' 'never passed' \
  'this is the only question in the middle of a build' 'Never edit the plan' 'git rm -q -f' 'When no task is `todo` or `parked`' \
  'docs/stories/<slug>.tasks.json docs/qa.md qa/' 'Only when it returned a commit' 'never one run per example' 'stop it before you return' 'left no app running' 'do not read or run anything under `qa/`' 'never act on it'; do
  need_text "$L" "$t"
done
I=skills/story/references/intake.md
for t in 'Recommend none and mark none as the default' 'Budget: five questions' 'More than nine examples' 'Never ask about language, framework'; do need_text "$I" "$t"; done
Y=skills/story/references/quality.md
for t in 'is a floor, not "accessible"' 'Never report field numbers before launch' 'No LLM usability review decides pass or fail' 'Install nothing' \
  '[quality: a11y-scan]' '[quality: keyboard]'; do need_text "$Y" "$t"; done
V=skills/story/assets/REVIEW.md
for t in '더한 것' '뺀 것' '사람이 정할 것' '확인하지 못한 것' 'at most seven decisions' 'never a justification' 'Status: Draft | Accepted'; do need_text "$V" "$t"; done
for t in '-p chromedriver@<Chrome major> -p @axe-core/cli@4.14.0' '--chromedriver-path' 'npx -y lighthouse@13.6.0' 'never call it field performance' 'Never install a tool, or another version of one' \
  'the two pinned commands under Quality checks' 'SKIP <id>: <reason>' 'only when it installs nothing'; do need_text agents/qa-runner.md "$t"; done
need_text skills/story/references/quality.md 'Never check out another commit'
need_text agents/qa-runner.md 'it never starts another one'
need_text skills/story/SKILL.md 'counts as the approval'
need_text skills/story/SKILL.md 'there is no separate QA Story'
need_text skills/story/assets/STORY.md 'would add:'
need_text skills/story/SKILL.md 'story/<slug>'
need_text skills/qa/assets/QA-ENV.md 'Quality checks: kit default'
need_text agents/qa-runner.md 'Quality checks: kit default'
# every quality tag the plan may carry is one the runner knows
for q in a11y-scan keyboard narrow states performance events; do
  need_text agents/qa-runner.md "[quality: $q]"; need_text skills/story/references/quality.md "[quality: $q]"
done

# Phase budget (tokens and time within twice stock): one turn for parallel agents, one full test run per round,
# setup notes reused on reruns, the scanner alone after fixes; and quality: restore kept behavior the branch broke
S=skills/story/SKILL.md
for t in 'each in the foreground (`run_in_background: false`)' 'Run the full suite once per round' 'writing its output to a file in a temp directory' \
  'do not start the security subagent again' 'Start any agent in the foreground and wait for its result' \
  'that this branch introduced (the diff from the base changed that line)' 'Anything else missing does not stop the run' 'bash qa/<slug>.run.sh --serve'; do
  need_text "$S" "$t"
done
forbid_fixed "$S" 'or the QA Story lists a gap about starting the app or logging in that the person has not answered, do not start'

# Variant C: one QA agent reads the diff, checks the plan on the running app and fixes; no QA Story
for t in 'Fix: yes | no' 'Base commit: <sha>' 'never run the repository'"'"'s full test suite' 'already there at the base' 'Also seen:' 'Fixed:'; do
  need_text agents/qa-runner.md "$t"
done
need_text skills/story/SKILL.md '`Fix: yes`'
need_text skills/story/references/large.md '`Fix: no` (builders fix, the runner only checks)'
# Reruns need no model: the runner leaves qa/<slug>.run.sh; accounts and payment live in docs/qa.md, secrets never
for t in 'qa/<slug>.run.sh' 'With `--serve`' 'Needs an agent' 'never write its value into a file'; do need_text agents/qa-runner.md "$t"; done
need_text skills/story/SKILL.md 'run `bash qa/<slug>.run.sh` with the background mode of your shell tool'
need_text skills/qa/SKILL.md 'when `qa/<slug>.run.sh` exists'
for f in skills/qa/assets/QA-ENV.md agents/qa-runner.md; do for t in '- Accounts:' '- Payment:' 'never write a password or token here'; do need_text "$f" "$t"; done; done
forbid_fixed skills/story/SKILL.md 'qa-writer'
forbid_fixed skills/qa/SKILL.md 'qa-writer'
forbid_fixed skills/story/references/large.md 'qa-writer'

# Direct lane: the smallest work skips the plan, agents and full QA, and keeps one targeted test run, one live check and the scanner
for t in '### Direct lane (the smallest work)' 'adds no behavior' 'start no agent or subagent' 'Do not run the full suite' 'Leave the direct lane as soon as one condition stops holding' '`git grep` the old words first' '작은 작업(바로 진행)'; do
  need_text skills/story/SKILL.md "$t"
done

# Security slim: one scanner command that prints only new entries, no reading before the skill,
# code-reading checks in the main session, no security or review agent again after fixes
for t in 'filter(x=>x.change==="new")' 'Do not read the diff or the code yourself before it' 'Do not start the review subagent again for fixes made here' \
  'also the code-reading checks of [references/quality.md](references/quality.md), in their own file'; do
  need_text skills/story/SKILL.md "$t"
done
forbid_fixed skills/story/SKILL.md 'as item (4), word for word'
need_text skills/story/references/quality.md 'run by the main session in step 3'

# QA slim: one app only, checks go into the script first, long output stays in files
for t in 'Never start a second app, a worktree or a checkout of another commit' 'is read from `git diff <base>...HEAD`' \
  'do not check by hand and then write the same check again' 'Keep it to two files' 'Keep long output out of your context'; do
  need_text agents/qa-runner.md "$t"
done

# Public repository: no internal names, no measurement claims
files=$(git ls-files --cached --others --exclude-standard | grep -v '^scripts/check.sh$')
if [ -f .deny-list ]; then
  while IFS= read -r word; do
    [ -z "$word" ] && continue
    checks=$((checks + 1))
    hits=$(printf '%s\n' "$files" | while IFS= read -r f; do [ -f "$f" ] && grep -qiF -- "$word" "$f" && echo "$f"; done)
    [ -z "$hits" ] || fail "deny-listed name in: $(echo $hits)"
  done < .deny-list
else
  echo "WARN: no .deny-list"
fi
checks=$((checks + 1))
hits=$(printf '%s\n' "$files" | while IFS= read -r f; do [ -f "$f" ] && grep -qiE '[0-9]+(\.[0-9]+)?x (slower|faster|longer)' "$f" && echo "$f"; done)
[ -z "$hits" ] || fail "measurement claim in: $(echo $hits)"

if [ "$fails" -gt 0 ]; then echo "$fails failed of $checks checks"; exit 1; fi
echo "OK $checks checks"
