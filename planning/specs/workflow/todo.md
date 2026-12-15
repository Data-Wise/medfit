# Check-selection checklist

[Plan](plan.md) · [Acceptance contract](SPEC-check-selection.md)

Proposed tasks only. Start each with a failing example. For each slice run
`python3.12 -m unittest discover -s scripts -p 'test_check_selection.py'`
and `python3 scripts/harness_parity.py`. For C1–C5 the shared files are
`scripts/check_selection.py` and `scripts/test_check_selection.py`.
Fixtures use temporary clean repositories and synthetic host inputs.

## A · One end-to-end report

- [ ] **C1 · Planning-only PR** — No dependency. Shared files and
  `scripts/README.md` (medium). Define input fields and produce the #648
  dev-open inventory. Compare two client requests to a handwritten list
  containing docs, check-dev, full source and review obligations. Require
  identical normalized bytes and no ordinary hosted job. Verify bad JSON,
  duplicate keys and unknown schema return 1 with no usable inventory.
- [ ] **C2 · Trust the checkout** — Requires C1. Shared files (small).
  Verify source identity and diff boundaries. Test stale head, dirty and
  untracked files, missing base and changed inputs during inspection.
  Expect exit 2 and visible uncertainty. Preserve paths with spaces and
  newlines. Verify a clean empty diff is distinct from an unavailable diff.
- [ ] **Checkpoint A** — Inspect one complete and one incomplete report
  from both clients. Confirm neither changed checkout state.

## B · Preserve the full inventory

- [ ] **C3 · Local obligations** — Requires C2. Shared files (small).
  Test CSS (#647), numerical work with docs, guide-only versus executable
  changes and optimizer renames in both directions. Check site build,
  affected QA, simulations, focused feedback and final checks against
  independent expectations. Run `sh scripts/test-risk-tier.sh`.
- [ ] **C4 · Event and target obligations** — Requires C2. Shared files
  (small). Compare ordinary dev, run-qc label, main release PR and squash
  fixtures to actual trigger definitions. Require all five QC jobs where
  applicable, release-specific checks on main and fresh post-merge gates.
  Run `python3 scripts/test-integration-guard.py`.
- [ ] **C5 · Overlap classification** — Requires C2. Shared files (small).
  Vary each equivalence field separately, including unknown values. Test
  parent and quick child, explicit independent repeats and the same tree at
  different commits. Assert all origins survive and no estimated savings
  are credited for uncertain comparisons.
- [ ] **Checkpoint B** — Plant four defects individually and confirm each
  fails its expected test. Remove full tests, drop the old rename path,
  falsely include full tests in quick mode and allow cross-commit reuse.
  Restore clean behavior and verify the whole fixture set.

## C · Host integration and measurement

- [ ] **C6 · Optional display** — Requires C3, C4 and C5. Update both
  orchestrator SKILL.md files, `scripts/README.md` and the selector tests
  (medium). Compare every spec example twice per host, including reasons
  and prerequisites. Simulate missing, slow and broken advisors. Verify
  unchanged scheduling and host permissions. Run
  `python3 scripts/test-harness-receipts.py`.
- [ ] **C7 · Safety and timing** — Requires C6. Selector tests and
  `scripts/README.md` (small). Instrument subprocess, network and write
  boundaries. Reject injected commands and sensitive output. Record machine,
  Python version, fixture and revision. Time the specified CLI end to end
  on the fixed C1 fixture, one cold invocation followed by ten warm ones.
  Report all timings and require warm median below two seconds.
- [ ] **Checkpoint C** — Review parity, all fallback branches, clean status
  and timing evidence. Before any separately authorized dev PR run
  `python3.12 scripts/check-dev.py` and `scripts/check-local.sh --full-tests`
  on the final revision. Keep release-only checks separate.
