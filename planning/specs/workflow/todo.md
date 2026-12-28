# Check-selection checklist

[Plan](plan.md) · [Acceptance contract](SPEC-check-selection.md)

Approved and implemented locally. To repeat the checks, run
`python3.12 -m unittest discover -s scripts -p 'test_check_selection.py'`
and `python3 scripts/harness_parity.py`. For C1–C5 the shared files are
`scripts/check_selection.py` and `scripts/test_check_selection.py`.
Fixtures use temporary clean repositories and synthetic host inputs.

## A · One end-to-end report

- [x] **C1 · Planning-only PR** — No dependency. Shared files and
  `scripts/README.md` (medium). Define input fields and produce the #648
  dev-open inventory. Compare two client requests to a handwritten list
  containing docs, check-dev, full source and review obligations. Require
  identical normalized bytes and no ordinary hosted job. Verify bad JSON,
  duplicate keys and unknown schema return 1 with no usable inventory.
- [x] **C2 · Trust the checkout** — Requires C1. Shared files (small).
  Verify source identity and diff boundaries. Test stale head, dirty and
  untracked files, missing base and changed inputs during inspection.
  Expect exit 2 and visible uncertainty. Preserve paths with spaces and
  newlines. Verify a clean empty diff is distinct from an unavailable diff.
- [x] **Checkpoint A** — Inspect one complete and one incomplete report
  from both clients. Confirm neither changed checkout state.

## B · Preserve the full inventory

- [x] **C3 · Local obligations** — Requires C2. Shared files (small).
  Test CSS (#647), numerical work with docs, guide-only versus executable
  changes and optimizer renames in both directions. Check site build,
  affected QA, simulations, focused feedback and final checks against
  independent expectations. Run `sh scripts/test-risk-tier.sh`.
- [x] **C4 · Event and target obligations** — Requires C2. Shared files
  (small). Compare ordinary dev, run-qc label, main release PR and squash
  fixtures to actual trigger definitions. Require all five QC jobs where
  applicable, release-specific checks on main and fresh post-merge gates.
  Run `python3 scripts/test-integration-guard.py`.
- [x] **C5 · Overlap classification** — Requires C2. Shared files (small).
  Vary each equivalence field separately, including unknown values. Test
  parent and quick child, explicit independent repeats and the same tree at
  different commits. Assert all origins survive and no estimated savings
  are credited for uncertain comparisons.
- [x] **Checkpoint B** — Plant four defects individually and confirm each
  fails its expected test. Remove full tests, drop the old rename path,
  falsely include full tests in quick mode and allow cross-commit reuse.
  Restore clean behavior and verify the whole fixture set.

## C · Host integration and measurement

- [x] **C6 · Optional display** — Requires C3, C4 and C5. Update both
  orchestrator SKILL.md files, `scripts/README.md` and the selector tests
  (medium). Compare every spec example twice per host, including reasons
  and prerequisites. Simulate missing, slow and broken advisors. Verify
  unchanged scheduling and host permissions. Run
  `python3 scripts/test-harness-receipts.py`.
- [x] **C7 · Safety and timing** — Requires C6. Selector tests and
  `scripts/README.md` (small). Instrument subprocess, network and write
  boundaries. Reject injected commands and sensitive output. Record machine,
  Python version, fixture and revision. Time the specified CLI end to end
  on the fixed C1 fixture, one cold invocation followed by ten warm ones.
  Report all timings and require warm median below two seconds.
- [x] **Checkpoint C** — Review parity, all fallback branches, clean status
  and timing evidence.

- [ ] **Future PR only** — Before any separately authorized dev PR run
  `python3.12 scripts/check-dev.py` and `scripts/check-local.sh --full-tests`
  on the final revision. Keep release-only checks separate.

## Local results

December 14, 2026 · Selector revision `5dca0b4c` · Apple arm64,
Darwin 27.2.0, Python 3.12.16.

- All 22 tests passed. The CLI fixtures compared normalized bytes twice per
  host. The complete C1 example listed eight obligations. Omitting the base
  returned 2 with a checkout warning, manual review and all eight preserved.
  Both fixture checkouts stayed clean. Host inputs were simulated. The
  adapters are written instructions, so missing or slow advisor handling
  relies on the operator. Git errors and timeouts were injected locally.
- Separate temporary edits each failed the expected assertion in
  `test_planning`, `test_rename`, `test_overlap` and
  `test_same_tree_new_commit`. The original source stayed intact.
- Harness parity, 12 guard tests, three receipt tests, risk-tier fixtures,
  Ruff and whitespace checks passed. No package or hosted run was requested.
- Timing used the clean C1 planning and .STATUS fixture from
  `Selection.setUp`, host codex, no extra requests. Each invocation started
  a new Python process and captured stdout. All 11 outputs matched.
  First launch took 138.10 ms without flushing OS caches. The next ten took
  135.31, 130.99, 131.03, 129.37, 128.55, 133.39, 129.44, 129.44, 128.49 and
  126.69 ms. The warm median was **129.44 ms** against a 2,000 ms budget.
  This measures reporting only. No saved verification time is claimed.
