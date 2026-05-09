# ResoSwitch

Native macOS menu bar resolution switching without opening System Settings.

![ResoSwitch icon](assets/ResoSwitch-icon-source.png)

ResoSwitch is a lightweight AppKit menu bar app for quickly switching display resolutions, pinning favorite modes per display, and keeping common resolution changes close at hand.

## Features

- Native macOS menu bar app
- Built-in and external display support
- Per-display favorite resolutions
- `Cmd+1` through `Cmd+9` shortcuts for favorites
- 15-second keep/revert prompt for unusual display modes
- Start at Login using macOS ServiceManagement
- PKG installer, DMG distribution, and uninstaller

## Download

Download the latest `.pkg` or `.dmg` from [GitHub Releases](https://github.com/mikerte/resoswitch/releases).

The installer places files here:

```text
/Applications/ResoSwitch/ResoSwitch.app
/Applications/ResoSwitch/ResoSwitch Uninstaller.command
```

## Unsigned Build Notice

Public builds are not Developer ID signed or notarized yet.

macOS may show a warning when opening the installer or app. If needed, right-click the downloaded file and choose `Open`.

Developer ID signing and notarization are planned for a future release.

## Usage

Click the ResoSwitch monitor icon in the menu bar.

- The top item shows the current resolution.
- Favorites appear above the full resolution list for each display.
- Pick a resolution to switch immediately.
- Hold Option in the menu to reveal Add Favorite or Remove Favorite alternate items.
- Use `Options` -> `Manage Favorites` for a visible favorite editor.
- Use `Options` -> `Start at Login` to launch automatically after reboot/login.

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
