# Contributing to Touchbara

Every change starts as an issue. This avoids work on something that will not be merged.

## Workflow

1. **Open an issue** with the Feature request or Bug report form. Search the open issues first.
2. **Wait for the decision.** A maintainer adds the `accepted` label and a milestone (the release it is planned for), or closes the issue and says why.
3. **Say you want to build it** in a comment on the accepted issue. A maintainer assigns it to you; one person works on an issue at a time.
4. **Open one pull request for that issue.** Write `Closes #<issue number>` in its description. Keep it to what the issue says; open a new issue for anything else.
5. **Review.** A maintainer reviews it. Once merged, it ships with the milestone's release.

A pull request without an accepted issue may be closed. If there has been no activity for 30 days, a maintainer may assign the issue to someone else.

## Before you open a pull request

- `scripts/check.sh` ends with "all checks passed".
- New behaviour has tests.
- The README is updated if what users see changed.

Build and test instructions are in [README_DEV.md](README_DEV.md).

## Licence

By opening a pull request you agree that your contribution is licensed under `AGPL-3.0-only`, like the rest of Touchbara.
