---
inclusion: fileMatch
fileMatchPattern: ["game/addons/ps1_resurrect/**", "game/tests/**"]
---
# PS1 hardware quirks to recreate
Each quirk must have its own toggle in PS1Settings and a comment naming the hardware cause.

| Quirk | Hardware cause | How to recreate |
|---|---|---|
| Vertex jitter | GTE used fixed-point math with no subpixel precision | Snap clip-space positions to a pixel grid in the vertex shader |
| Texture warping | No perspective correction (affine mapping) | Multiply UV by w in vertex and divide in fragment |
| Gouraud lighting | Lighting was calculated per vertex | Use vertex lighting render mode where supported |
| Blocky textures | No texture filtering or mipmaps | Nearest filtering and mipmaps off. Max texture size 256x256. |
| Color banding | 15-bit color (5 bits per channel) | Quantize to 32 levels per channel in post |
| Dithering | Hardware hid banding with ordered dither | 4x4 Bayer matrix applied before quantizing |
| Low resolution | Common output was 320x240 | Render to a SubViewport and upscale with nearest filtering |
| Depth cueing | GTE faded colors toward a far color by depth | Linear fog from a near to far distance |

Not recreated: missing z-buffer and polygon sorting. Document this as a known limit.

## Rules
- Shader math and ps1_math.gd must give the same results. Update both together.
- Every setting must update live while the game runs.
