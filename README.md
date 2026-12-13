# Desktop Cleaner

A macOS menu bar app that moves everything off your desktop (or any other folder) into a folder you choose, grouped by month or by day. Files are never deleted, and you can undo the last clean.

- Clean manually or let the background agent clean every day or every week
- Grouping: all into one folder, by month (`YYYY-MM`), or by day (`YYYY-MM-DD`)
- Optionally skip items with Finder tags
- Undo the last clean, notifications, launch at login

Requires macOS 15 Sequoia or later.

## Install

```sh
brew tap skar404/desktop-cleaner https://github.com/skar404/desktop-cleaner
brew install --cask desktop-cleaner
```

## Build

Open `clean.xcodeproj` in Xcode, or run:

```sh
xcodebuild -project clean.xcodeproj -scheme clean test
```

## Release

```sh
scripts/release.sh
```

The script builds the app, signs it with Developer ID, notarizes it with the Apple ID signed in to Xcode, and prints the zip path and its sha256. Upload the zip to the GitHub Release `v<version>`, then update `version` and `sha256` in `Casks/desktop-cleaner.rb`.
