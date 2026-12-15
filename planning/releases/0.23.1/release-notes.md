# medfit 0.23.1 draft

The proposed GitHub maintenance release brings the current development
homepage and documentation to the release site. The published package
and release site currently show 0.23.0.

- The homepage shows direct and indirect effects and the proportion
  mediated from a runnable example. It adds live GitHub and CRAN badges,
  including CRAN downloads.
- Badge values are available to screen readers when the service responds.
  The homepage model links have larger targets.
- The probmed comparison article and its checks cover probmed 0.5.0.
- Website publication builds once from a main push. A guarded manual run
  recovers a failed deployment, and the release check verifies the live
  source, version and key files.
- Routine development checks still run locally. Eligible roadmap and
  status PRs can reuse matching full pre-merge evidence.

## Release preparation

Integrate the website change into dev and review the final diff from
v0.23.0. Confirm the release number and scope, then update DESCRIPTION,
NEWS and the current release references in the docs. Run the exact
candidate through Rforge, the full source suite, the site build and the
repository release checklist. Run the hosted release checks on the final
dev-to-main PR. After approval, verify the main merge, publish the GitHub
tag and release, and confirm Pages serves the tagged build using the
[publication check](../../../scripts/README.md#publish-and-verify-the-website).

CRAN and PR #635 remain on hold.
