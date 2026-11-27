# A gentle Camera that reveals the Word, not the Enemy

The Camera's slide on every Focus was distracting, so it is weaker and slower: `cameraFollow` 0.25 to 0.1 and `cameraTimeConstant` 0.25 s to 0.6 s. When the Focused Word's text is not fully inside the default view by `cameraInset` (2 to 0.1 units), the Camera moves only as far as puts it that far inside the edge; the Enemy's square may stay partly outside, because the Enemy is approaching and will be visible in an instant.

## Considered Options

- **No slide for visible Enemies, or no Camera movement at all:** rejected, the slide stays as Focus feedback.
- **Drop the bring-into-view rule and keep only the slide:** rejected, the Word must end up fully readable.
- **A soft-start easing curve:** rejected for now in favour of changing numbers only; the exponential curve stays and can be revisited after play.
