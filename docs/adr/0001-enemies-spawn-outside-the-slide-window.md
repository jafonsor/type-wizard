# Enemies spawn just outside the slide window

Enemies spawned on a circle past the view's corners, so on a 16:9 view one stayed off screen for about 8 s (median) and up to 14 s. A new Enemy now appears along a rectangle: its square and Word are just outside the **slide window**, which is the default view widened on each side by `cameraFollow` times the half-width and heightened by `cameraFollow` times the half-height, plus `spawnRadius` (now extra distance, default 0). The first Enemy of a Round spawns at once; later ones keep their intervals.

## Considered Options

- **Circle (before):** every Enemy reaches the Player the same time after spawning, but waits far too long unseen.
- **Just outside the screen:** almost no wait, but a Camera slide would show new Enemies appearing out of nowhere at the edge.
- **Just outside the slide window (chosen):** about 1.8 s median and 2.8 s longest wait at the defaults on 16:9, and an ordinary slide shows at most a sliver past the window (below).

## Consequences

- Enemies from above or below reach the Player sooner after spawning than those from the sides or corners, so a Round's first Hit can come earlier. In a narrow window the sides are close too.
- The spawn distance follows `cameraFollow`: a stronger slide moves it out.
- Focusing a Word that is only partly visible can move the Camera past the slide window, and a new Enemy in that strip would appear suddenly. This was accepted as a rare case for long Words. The final review found it larger than that: at the sides the Camera can move up to `0.54 * letters + cameraInset` units against a strip of `cameraFollow` times the half-width, so at the defaults an 8-letter Word reaches about 2 units past the window on 16:9 and about 3 on a square view, where even a 3-letter Word reaches 0.4. **Open:** whether to accept this or widen the window.
- Because the slide follows the Enemy and its Word hangs below it, Focusing a Word at an edge can show up to about 0.2 units past the slide window at the defaults. A new Enemy would have to be in that sliver to appear suddenly.
- The waits above run until any part of the Enemy or its Word shows. The Word itself, which is what makes the Enemy typeable (ADR 0003), shows after about 2.4 s median and 5.2 s longest on 16:9, latest for Enemies from above, because the Word hangs below the square.
