# Medfit verification capabilities

Approved 2026-12-14 for specification. Each change needs its own review.
The [audit](../../REPORT-workflow-audit-2026-12-14.md) records the baseline.

| Module | Responsibility | Depends on |
|---|---|---|
| [check-selection](SPEC-check-selection.md) | Explain required checks and possible overlap to both hosts | None |
| [local-execution](../../REPORT-parallel-benchmark-2026-12-14.md) | Benchmark isolated workers against serial execution | check-selection |
| [merge-evidence](../../../scripts/README.md#post-merge-checks-for-roadmap-and-status-edits) | Verify a same-tree dev squash and reuse matching full-gate evidence for roadmap or status edits | check-selection |
| site-publication | Prevent duplicate publication and preserve recovery | None |
| r-devel-setup | Diagnose dependency cache misses and measure cold builds | None |

Start with check-selection. Once its contract is stable, local-execution
and merge-evidence can proceed independently. Site publication and R-devel
setup can be scheduled separately. Only check-selection is specified here.
The pilot stays parked at seven tasks. The narrow post-merge path requires
full pre-merge gates and falls back to full post-merge gates when evidence
cannot be verified.
