---
name: qa
description: Use when the developer runs /qa to run QA for a Story on a branch, after a later fix, or on another target (local, preview, dev).
argument-hint: "<docs/stories/<slug>.md> [local|preview|dev]"
disable-model-invocation: true
---

# QA for a Story

QA checks the Story's examples, its Unchanged items and its Quality bars on the running app. Write to the person in their language. Start each agent, then wait for its result; never sleep or poll for it.

The argument names the feature Story (`docs/stories/<slug>.md`), and optionally a target. Without a target, use `Target` from `docs/qa.md` (default `local`).

1. The working tree must be clean. If it is not, tell the person to commit first and stop.
2. For `local`, when `qa/<slug>.run.sh` exists (QA ran on this branch before), run it with the background mode of your shell tool, writing its output to a file, and report its result; start `qa-runner` (with `Fix: no` and `Examples:`) only for the ids its `Needs an agent` line lists, or when it cannot start the app. Otherwise, for `local` or `preview`, follow steps 3 and 4 of [../story/SKILL.md](../story/SKILL.md): QA, security and review at the same time, then fix and rerun. Use the plan's `Size:` line (medium when it has none) and pass `Target: <target>` to every `qa-runner` start. Report the runner's table, the `보안` and `리뷰` lines, what was fixed (with commits), and what was not run (`없음` when empty).
3. For `dev`: start the agent `pazmo-story-to-dev:qa-runner` with `Story: docs/stories/<slug>.md`, `Repository: <repository path>`, `Base commit: <the integration branch's merge base>`, `Fix: no` and `Target: dev`. Report its table and what was not run. Steps that need a person: ask for them, then start `qa-runner` again with `Examples: <ids>`.

Commit any scripts the runner wrote, and the `docs/qa.md` fields it filled.

## Hosts without plugin agents

When the host cannot start these agents, do their work here under the same rules: read [../../agents/qa-runner.md](../../agents/qa-runner.md) and follow it. Start the app on a free port with the background mode of your shell tool (in Claude Code: Bash with `run_in_background`, stopped with `TaskStop`; never `&` or `nohup`), check each example, stop that task and check the port is free. If the app cannot start, report every example as not run, with no substitute checks. Then run the security checks and the review of step 3 of [../story/SKILL.md](../story/SKILL.md) yourself, after QA.
