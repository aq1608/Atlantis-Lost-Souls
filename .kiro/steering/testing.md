---
inclusion: fileMatch
fileMatchPattern: "game/**/*.gd"
---
# Testing
Use gdUnit4. Use its fuzzers for property-based tests. Run 500 or more iterations with a fixed seed.

## Required properties
- Vertex snap: output always lands on the grid. Snapping twice equals snapping once.
- Color quantize: output has at most 32 levels per channel. Error is never more than one step.
- Dither matrix: all thresholds are between 0 and 1 and unique.
- Flashlight battery: never below 0. Never increases while the light is on.
- Enemy lit timer: the enemy always relocates within 1 second of continuous light.

Any pure logic function gets a test before it is used in a scene.
