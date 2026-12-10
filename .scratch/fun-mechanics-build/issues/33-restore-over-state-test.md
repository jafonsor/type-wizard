**Status:** done
**Blocked by:** none

# Restore the test: an Over state yields no second result

From the review ticket "Saved progress and the Testing shortcuts" (`.scratch/fun-mechanics-review/issues/07-saves-and-testing-shortcuts.md`). The cleanup that removed `roundEnded` removed the only test of this rule.

## What to build

- A pure test on the current API: when a Round is already Over, a re-emitted Over state pays no Points and records no second result.

## Acceptance criteria

- [x] The test exists and fails (checked with a mutant) when the guard is removed.

## Comments

Closing commit: 727a538 Restore the test that an Over state pays no Points and records no second result
