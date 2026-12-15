# medfit 0.23.1 candidate

The proposed GitHub maintenance release brings the current development
homepage and documentation to the release site. The published package
and release site currently show 0.23.0.

- The homepage shows direct and indirect effects and the proportion
  mediated from a runnable example. It adds live GitHub and CRAN badges,
  including CRAN downloads from the RStudio CRAN mirror.
- Screen readers receive live badge values when available and descriptive
  labels otherwise. The homepage model links have larger targets.
- The probmed comparison article and its checks cover probmed 0.5.0.
- Website publication builds once from a main push. A guarded manual run
  recovers a failed deployment, and the release check verifies the live
  source, version and key files.
- Routine development checks still run locally. Eligible roadmap and
  status PRs can reuse matching full pre-merge evidence.

## Release preparation

Verify the comparison with tagged probmed 0.5.0. Run Rforge, the full
source suite and the site build on the candidate before merging into dev.
Review the final diff from v0.23.0 and run hosted checks on the dev-to-main
PR.

After separate release approval, verify the main merge and obtain the
green local-only receipt for the release commit. Publish the GitHub tag
and release, then confirm Pages serves the tagged build using the
[publication check](../../../scripts/README.md#publish-and-verify-the-website).

CRAN and PR #635 remain on hold.
