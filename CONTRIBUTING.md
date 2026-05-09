# Contributing

Thanks for taking a look at ResoSwitch.

## Requirements

- macOS 13 or newer
- Xcode Command Line Tools
- `make`

## Build

```sh
make clean
make app
```

The app bundle is created at:

```text
build/ResoSwitch.app
```

## Release Artifacts

```sh
make release
```

This creates:

```text
dist/ResoSwitch-<version>.pkg
dist/ResoSwitch-<version>.dmg
dist/appcast.xml
```

The DMG target uses `hdiutil`, so it must run on macOS.

## Checks

Before opening a pull request, run:

```sh
make clean
make app
plutil -lint build/ResoSwitch.app/Contents/Info.plist
codesign --verify --deep --strict build/ResoSwitch.app
sh -n scripts/*.sh scripts/pkg-scripts/postinstall
```

## Notes

- Generated `build/` and `dist/` artifacts should not be committed.
- The optional Sparkle framework goes in `vendor/Sparkle.framework/` and is intentionally ignored.
- Public binary releases are currently unsigned and not notarized.
