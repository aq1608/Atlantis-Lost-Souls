# Changelog

All notable changes to PS1 Resurrect are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Fixed
- Fixed: each PS1Viewport now gets its own PostRect material, so two viewports no longer share one source texture.

## [1.0.0] - 2026-11-29

### Added
- Eight toggleable PS1 hardware quirks: vertex jitter, texture warping (affine mapping), Gouraud lighting,
  blocky textures, color banding (15-bit color), dithering (4x4 Bayer), low resolution and depth cueing.
- `PS1Settings` resource that holds every quirk toggle and tuning value.
- `PS1Viewport` node that renders to a low-resolution SubViewport and upscales with nearest filtering.
- `PS1Math` pure GDScript functions that mirror the shader formulas so they can be tested.
- Registration of the 12 shader globals when the plugin is enabled.
- Demo scenes: `ps1_post_demo` and `test_cube`.

### Known limits
- No z-buffer or polygon sorting emulation.