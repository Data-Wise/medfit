# Implementation plan for advisory check selection

**Status** · Approved and implemented locally · December 14, 2026
[Approved specification](SPEC-check-selection.md) · [Checklist](todo.md) · [Capability map](capability-map.md)

**Build one offline reporter for both hosts.** A reviewer should be able to
explain why a check appears twice without running either copy. The reporter
cannot schedule, suppress or approve work. The first demonstration uses the
planning-only change in #648, which still required full tests before and
after merge.

## Decisions

1. **One input contract.** The gates role supplies a versioned request in
   the ignored task workspace. Both hosts use the same Python 3.12 command.
   Their adapters are instructions and examples, with no second rule engine.
   Keep host permissions outside the report. Document who supplies every
   field and distinguish asserted facts from those verified locally.
2. **Observe the checkout.** Compare supplied IDs and changed paths with
   read-only Git results. Inspect status, object modes and both rename paths
   using NUL-delimited output. Compare PR changes from the merge base and
   post-merge changes from the verified parent. Never fetch or execute a
   supplied command. Reject ambiguous JSON, unknown versions and invalid
   path encodings. A missing base or changed checkout makes the report
   incomplete. Never substitute an empty diff.
3. **Preserve requirements.** Start with stage and target obligations, then
   add path, event and explicit requests. Cite the owning rule and record
   prerequisites. Keep conditional reviews and live checks visible. A local
   report cannot confirm branch rules or live PR state. Compare the rule
   inventory with the [gate contract](../../../.claude/agents/medfit-gates.md)
   and workflow definitions in tests. Unclassified input keeps all plausible
   requirements and a manual review warning.
4. **Explain overlap last.** Distinguish an exact repeat from a child of
   another command, a similar request with missing facts, and an independent
   rerun. Group for display only. Preserve every origin and original purpose.
   Compare against the full equivalence list in the spec. A different
   checkout after squash always produces a distinct entry.
5. **Emit predictable output.** Order prerequisites first, breaking ties by
   stable ID and scope. Preserve argument order. Exclude timestamps, elapsed
   time, machine paths and credentials from normalized output. Measure
   runtime externally. Use exit 0 for complete, 2 for incomplete and 1 for
   invalid or failed. Only complete reports may describe exact matches.
   Both hosts continue the normal process on any result, including timeout
   or a missing executable. No CI job or mandatory hook is added.

## Sequence and review points

| Milestone | Dependencies | Demonstration required to proceed |
|---|---|---|
| A · C1–C2 | C1 then C2 | Both clients read the same #648 inventory. A stale checkout produces an explicit warning |
| B · C3–C5 | All follow C2 | Compare all expected checks to independent examples. Missing evidence never removes an obligation |
| C · C6–C7 | C6 joins C3–C5, then C7 | Show the two hosts agree, fault injection catches omissions and the timing budget holds |

After A, derive local, hosted and equivalence fixtures independently.
Serialize edits to the shared selector and test file. Keep implementation
in one script until a demonstrated need warrants splitting it. Do not start
parallel test execution, evidence reuse or deployment work in this module.

## Risks and fallback

- **Drift.** Hand-write expected IDs from the current rules. Do not generate
  expected output from the selector. Treat disagreement as incomplete and
  show the differing rules to the reviewer.
- **False confidence.** Source eligibility, report freshness and a successful
  inventory are different claims. No inventory may satisfy a test receipt or
  replace the live integration guard.
- **Cost or interference.** Read only the necessary metadata. If a trial
  misses the budget or modifies state, keep host integration disabled and
  profile the failing case. Never drop validation to save time.

Rollback means removing the optional invocation from both host instructions.
All checks, approval rules and release holds remain in force. The seven-task
pilot stays parked. Synthetic fixtures do not count toward H6.

## Review decision

The maintainer approved C1–C7. See the [local results](todo.md#local-results).
Scheduling, skipped checks and merge policy remain unchanged.
