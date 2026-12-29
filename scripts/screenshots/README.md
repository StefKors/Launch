# Screenshot set

`make_screenshots.sh` builds a Debug copy of Launch and captures six states, light and dark, at 2x.
Each one is saved twice: the window alone with its shadow on a transparent background, and the window on
a gradient.

| State | File | Shows |
| --- | --- | --- |
| `apps` | `01-apps.png` | Apps for "ma" |
| `files` | `02-files.png` | File search for "report" |
| `calculator` | `03-calculator.png` | "10 km in miles" |
| `kill` | `04-kill.png` | Processes for "sa" |
| `settings` | `05-settings.png` | The settings window |
| `onboarding` | `06-onboarding.png` | The first step of the welcome tour |

## Quick start

```bash
scripts/screenshots/make_screenshots.sh

# One state while iterating
scripts/screenshots/make_screenshots.sh --state kill --skip-frames

# Reuse the last build
scripts/screenshots/make_screenshots.sh --no-build
```

A run takes about a minute after the build.

## Elements

`make_elements.sh` exports single parts of the app on a transparent background: the launcher in five
states, a selected row with its glow, the mode badges, key caps, icons, the welcome tour's features and the
rows of the calendar menu.

```bash
scripts/screenshots/make_elements.sh
scripts/screenshots/make_elements.sh --no-build
```

`Launch/Debug/ScreenshotElements.swift` lists the elements and the app draws them with its own
views. To add one, add a line to `elements`. PNGs are trimmed to the object and its shadow. Files that
look the same in light and dark are in `screenshots/elements/`, the others in `light/` and `dark/`.

## Options

These are for `make_screenshots.sh`; `make_elements.sh` only has `--no-build` and `--help`.

```
--state NAME     Limit to one state; repeatable.
--skip-frames    Skip the versions composed on a backdrop.
--no-build       Reuse the app in SCREENSHOT_DERIVED.
-h, --help       Show the options.
```

| Variable | Default | Purpose |
| --- | --- | --- |
| `SCREENSHOT_OUT` | `./screenshots` | Output root |
| `SCREENSHOT_DERIVED` | `$TMPDIR/launch-screenshots` | DerivedData and logs |

## Prerequisites

- What [DEVELOPMENT.md](../../DEVELOPMENT.md) asks for, and a Retina display.
- Python 3 with Pillow: `python3 -m pip install --user Pillow`.
- Screen Recording permission for your terminal, in System Settings > Privacy & Security.

You can keep using the Mac during a run. The app opens in the background and does not take the keyboard.
The script captures only the app's own windows.

## How the states are made

The app reads `LAUNCH_SCREENSHOT_STATE` at launch. `Launch/Debug/ScreenshotState.swift` holds the query and
the results for each state: apps that come with macOS, and invented files and processes. All of it is inside
`#if DEBUG`, so a Release build ignores the variable.

In a screenshot state the app indexes nothing, reads no processes and no calendar, and doesn't register the
shortcut, the login item or the update check. The script builds with the bundle id
`com.stefkors.Launch.screenshots`, so the settings of an installed copy are not touched.

The launcher is clear glass and shows what is behind it. `capture_scene.swift` captures it together with the
gradient the app puts behind it, and nothing else on the screen. `glass.py` then cuts the window out of that
picture. The glow of the selected row stands still, because two captures of a moving glow are never the same.

The calendar menu only exists as an element. A real menu opens under the pointer and would take over the Mac
during a run.

To add a state, add a case to `ScreenshotState` and a line to `STATES` in the script.

## Output

```
screenshots/
  launcher.png          made by hand, not by this script
  app-icon-1024.png
  mac/{light,dark}/01-apps.png ...
  composed/mac/{light,dark}/01-apps.jpg ...
  elements/icon-kill.png, elements/{light,dark}/launcher-apps.png ...
```

The script stops with an error if the build fails, the app does not show its window, or a capture is one
flat colour.
