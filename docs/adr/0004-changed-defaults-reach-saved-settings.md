---
status: superseded by ADR-0007
---

# A changed default reaches saved settings

The page saves the whole settings record on every load, so a new default alone changes nothing for anyone who has opened the game. Each change of a default therefore raises the settings version with a one-time migration: a stored value still equal to the old default moves to the new one, and any other value is kept.

## Consequences

A player who deliberately chose a value equal to the old default is moved too, because the record cannot tell the two apart.
