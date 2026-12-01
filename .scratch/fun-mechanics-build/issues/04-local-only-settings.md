# 04: Settings in a local build only

**What to build:** Settings become a playtesting tool. A second, local build has the Settings page; the deployed page uses the defaults in code. The owner can see what differs from the defaults and copy a new defaults file to commit.

**Source:** `.scratch/fun-mechanics/spec.md` (sections 17, 18; ADR 0007)

**Blocked by:** 01 (Tiers become Stages)

**Status:** ready-for-agent

- [ ] A build flag compiles the Settings page into a second local build target with compiler pragmas; the README says how to build and run each
- [ ] The deployed build has no Settings button, uses the defaults and ignores stored settings; the export and deploy still work
- [ ] The local build keeps its settings and saved progress in its own browser storage, apart from the deployed page's
- [ ] All defaults live in one data file in the repo, built into the game; "Copy defaults file" copies the whole file with the current values, ready to paste over it
- [ ] Only values that differ from the defaults are stored, so a changed default applies with no migration; the old migrations are gone and settings saved by today's build are discarded
- [ ] The Settings page starts with each changed value as "name: default → current" with its own reset, or "All defaults"
- [ ] "Reset progress" is on the start page in both builds, needs two clicks and leaves settings alone
- [ ] Ranges are wide and only stop values that would break the game; every setting keeps its description
- [ ] Tests and README cover the change, and the README gates pass with no warnings in the app's modules
- [ ] Verified in a real browser against the built page
