# README demo GIF

Scripts that produce `readme_figures/demo.gif`.

`record.py` drives a pkgnet report in headless Chrome (Playwright) and saves
one PNG per frame plus `frames.json` (per-frame delays). The terminal, cursor,
and open dropdown menus are drawn by the script because headless Chrome cannot
screenshot native `<select>` popups.

`compose.py` wraps each frame in macOS-style window chrome, scales it, and
builds the GIF with ImageMagick.

## Requirements

- R with pkgnet installed
- Google Chrome
- Python 3 with `playwright` and `Pillow`
- ImageMagick 7 (`magick`)

## Steps

```bash
WORK=$(mktemp -d)

Rscript -e 'pkgnet::CreatePackageReport("data.table", report_path = "'$WORK'/report.html")'

python3 -m venv $WORK/venv
$WORK/venv/bin/pip install playwright Pillow

$WORK/venv/bin/python readme_figures/demo_scripts/record.py $WORK/report.html $WORK/frames
$WORK/venv/bin/python readme_figures/demo_scripts/compose.py $WORK/frames readme_figures/demo.gif 800 2
```

`compose.py` arguments: frames directory, output GIF, output width in pixels
(default 800), playback speed multiplier (default 2).

The fake temp path in the terminal and address bar and the log timestamp are
hardcoded in the scripts. Update them when re-recording.
