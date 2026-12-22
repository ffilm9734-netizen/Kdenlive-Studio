# Kdenlive Studio source update

## Included in this update

- Fixed Premiere `.prfpset` importer invocation: the converter script path is now passed to Python, Python 3 is located explicitly, and the converter is searched in installed application data locations rather than relying on the current working directory.
- Added Premiere-style English display labels for the known effect mappings. The internal ADBE identifiers remain available in compatibility reports.
- Added `data/premiere_effect_names.json` as a categorized name catalog.
- Added an experimental CPU-capable AI foreground/background removal helper under `tools/ai_tools/`.

## Important compatibility limits

- Matching Premiere effect names does not make Kdenlive's MLT implementation pixel-identical to Premiere.
- Only effects with explicit mappings are converted. Unsupported effects remain reported as unsupported.
- The AI helper currently performs foreground/background segmentation via rembg/U2-Net and exports transparent PNG frames. It is not yet a click-to-select SAM 2 object-mask editor, temporal object tracker, or native timeline mask integration.
- Premiere `.prproj` import and native Premiere plugin compatibility are not provided by this update.

## Build status

This package contains modified source code, not a compiled Windows executable. A Windows build requires the MSVC toolchain, Qt/KDE Frameworks, MLT, FFmpeg and the other dependencies described in `dev-docs/build-windows.md`. The current execution environment is Linux and has no Windows MSVC or MinGW cross-compiler, so a genuine Windows `.exe` cannot be produced or tested here.

See `dev-docs/build-windows.md` and `tools/ai_tools/README.md` before building.
