# Enemies spawn just outside the slide window

Enemies spawned on a circle past the view's corners, so on a 16:9 view one stayed off screen for about 8 s (median) and up to 14 s. A new Enemy now appears along a rectangle: its square and Word are just outside the **slide window**, which is the default view widened on each side by `cameraFollow` times the half-width and heightened by `cameraFollow` times the half-height, plus `spawnRadius` (now extra distance, default 0). The first Enemy of a Round spawns at once; later ones keep their intervals.

## Considered Options

- **Circle (before):** every Enemy reaches the Player the same time after spawning, but waits far too long unseen.
- **Just outside the screen:** almost no wait, but a Camera slide would show new Enemies appearing out of nowhere at the edge.
- **Just outside the slide window (chosen):** about 1.8 s median and 2.8 s longest wait at the defaults, and an ordinary slide shows no sudden appearance.

## Consequences

- Enemies from above or below reach the Player sooner after spawning than those from the sides or corners, so a Round's first Hit can come earlier.
- The spawn distance follows `cameraFollow`: a stronger slide moves it out.
- Focusing a long Word that is only partly visible can move the Camera past the slide window. This rare sudden appearance is accepted.
