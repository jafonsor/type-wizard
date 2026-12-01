# Settings are a playtesting tool

The settings exist for the owner to try out gameplay, so a build flag compiles the Settings page into a local build only, and the deployed page uses the defaults in code and ignores stored settings. The local build stores only the values that differ from those defaults, so a new default applies with no migration. This replaces ADR 0004, whose migrations and saved settings are dropped.

## Considered Options

- **Settings for every visitor:** lets visitors change colours and the view, but with every balance number editable, the Furthest Stage and Bolts would mean little (ADR 0006), and each retuned default would need a migration.
- **Balance numbers fixed in code, with no settings:** keeps one shared game, but each retuning during playtesting needs a rebuild.
- **A local playtesting tool (chosen).**

## Consequences

- Visitors cannot change colours or the Camera.
- Defaults live in one data file, which the Settings page can copy with the current values filled in, to be committed.
- A change during a Round applies to that Round.
