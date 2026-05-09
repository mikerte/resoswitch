# ResoSwitch

Native macOS menu bar resolution switching without opening System Settings.

![ResoSwitch icon](assets/ResoSwitch-icon-source.png)

ResoSwitch is a lightweight AppKit menu bar app for quickly changing your MacBook or external monitor resolution from the top-right macOS menu bar. It exposes the same kind of display resolution choices you normally dig for in System Settings, but keeps them one click away.

If you regularly switch between scaled display modes, HiDPI resolutions, presentation setups, external monitors, or compact laptop layouts, ResoSwitch is built for that exact workflow.

[Download the latest release](https://github.com/mikerte/resoswitch/releases/latest) · [Report a bug](https://github.com/mikerte/resoswitch/issues/new?template=bug_report.md) · [Request a feature](https://github.com/mikerte/resoswitch/issues/new?template=feature_request.md)

## Features

- Switch macOS display resolutions from the menu bar
- See available scaled, HiDPI, and external display modes
- Pin favorite resolutions per display
- Use `Cmd+1` through `Cmd+9` shortcuts for favorites
- Manage favorites from a visible Options menu
- Start automatically at login with macOS ServiceManagement
- Use a 15-second keep/revert prompt for unusual display modes
- Install with a `.pkg` or `.dmg`
- Remove cleanly with the bundled uninstaller

## Why ResoSwitch?

macOS display settings are powerful, but switching resolution often means opening System Settings, navigating to Displays, showing all resolutions, and picking the right scaled mode. ResoSwitch moves that workflow into a native menu bar utility.

Common uses:

- Quickly switch MacBook resolution for more screen space
- Move between comfortable reading and dense productivity layouts
- Change resolution before screen sharing or recording
- Keep separate favorites for built-in and external monitors
- Avoid hunting through System Settings every time you connect a display

## Keywords

macOS resolution switcher, MacBook resolution changer, menu bar display utility, HiDPI resolution switcher, external monitor resolution tool, macOS display mode switcher, AppKit menu bar app, CoreGraphics display resolution utility.

## Download

Download the latest `.pkg` or `.dmg` from [GitHub Releases](https://github.com/mikerte/resoswitch/releases/latest).

The installer places files here:

```text
/Applications/ResoSwitch/ResoSwitch.app
/Applications/ResoSwitch/ResoSwitch Uninstaller.command
```

## Unsigned Build Notice

Public builds are not Developer ID signed or notarized yet.

macOS may show a warning when opening the installer or app. If needed, right-click the downloaded file and choose `Open`.

If macOS still blocks the downloaded package with a message like `"ResoSwitch-0.3.2.pkg" Not Opened`, remove the quarantine attribute and open it again:

```sh
xattr -dr com.apple.quarantine ~/Downloads/ResoSwitch-0.3.2.pkg
open ~/Downloads/ResoSwitch-0.3.2.pkg
```

Developer ID signing and notarization are planned for a future release.

## Usage

Click the ResoSwitch monitor icon in the menu bar.

- The top item shows the current resolution.
- Favorites appear above the full resolution list for each display.
- Pick a resolution to switch immediately.
- Hold Option in the menu to reveal Add Favorite or Remove Favorite alternate items.
- Use `Options` -> `Manage Favorites` for a visible favorite editor.
- Use `Options` -> `Start at Login` to launch automatically after reboot/login.

## Compatibility

- macOS 13 Ventura or newer
- Built-in MacBook displays
- External displays supported by macOS/CoreGraphics
- Apple Silicon and Intel Macs supported when built with the active local toolchain

## Uninstall

Run:

```text
/Applications/ResoSwitch/ResoSwitch Uninstaller.command
```

The uninstaller quits the app, unregisters Start at Login where possible, removes the app folder, removes the installer receipt, and leaves preferences in place so favorites survive reinstalling.

## Build From Source

Requirements:

- macOS 13 or newer
- Xcode Command Line Tools

Build the app:

```sh
make clean
make app
```

The app bundle is created at:

```text
build/ResoSwitch.app
```

Build release artifacts:

```sh
make release
```

This creates:

```text
dist/ResoSwitch-<version>.pkg
dist/ResoSwitch-<version>.dmg
dist/appcast.xml
```

## Updates And Sparkle

`Check for Updates...` is scaffolded for Sparkle, but automatic updates are not active until the official Sparkle framework is bundled and the appcast is published.

To prepare Sparkle locally:

1. Download the official Sparkle framework.
2. Place it at `vendor/Sparkle.framework`.
3. Run `make release`.

`vendor/Sparkle.framework/` is intentionally ignored by git.

## Release Process

1. Update `VERSION`.
2. Run `make clean && make release`.
3. Create a tag such as `v0.3.2`.
4. Push the tag.
5. GitHub Actions creates a draft release with the `.pkg`, `.dmg`, and `appcast.xml`.

## License

ResoSwitch is available under the [MIT License](LICENSE).
