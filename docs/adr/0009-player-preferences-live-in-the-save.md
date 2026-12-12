# Player preferences live in the Save

The sound choices (master, effects volume, typing sounds) are the Player's preferences, not playtesting Settings, so they are kept in the Save in both builds and the deployed page honours them. They are edited in the typed Settings menu on the start page, not on the Settings page, and a Reset progress leaves them alone.

ADR 0007 still holds for the web Settings page (`tuning`): it stays a local playtesting tool, and the deployed build ignores stored settings. ADR 0005 applies to the Settings page only; the words of the Settings menu are described by the README.

## Considered Options

- **Sound as a Setting of the Settings page:** the deployed build would have no sound choices, and a visitor could not mute the game.
- **A third store beside the Save and the settings:** one more key to load, migrate and lock for a newer build, for three values.
- **In the Save, outside the progress (chosen).**

## Consequences

- A Save from a newer build is read-only: the menu still works in the session and nothing is stored.
- Reset progress keeps the sound choices.
- An old Save without them reads the defaults.
