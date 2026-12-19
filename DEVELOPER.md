# Dawn Chorus developer guide

For installation and practice instructions, see the [user guide](README.md).

## Build on macOS

To build from source, clone the repository or unzip the source archive. Use a Mac with recent Apple Command Line Tools and Swift 6. Run `xcode-select --install` if you need the tools. Run the following commands in Terminal from the project directory.

```sh
./build.sh test
./build.sh
open ".build/Dawn Chorus.app"
```

The app is signed locally for development. Tests cover list matching, study sets, scoped imports, bird selection, the review queue, recording rotation and bundled resources. They run without network access or an API key.

## Include the starter media

The full-size media files stay outside Git. For the same starter set as the release, open the [release DMG](https://github.com/akovcharova/dawn-chorus/releases/latest) in Finder, right-click Dawn Chorus, choose **Show Package Contents**, and copy `Contents/Resources/Starter` into the project's `Data/` folder as `Data/Starter`. Rebuild the app after copying the folder. The build verifies the files against [the starter checksums](Packaging/starter.sha256). Without this folder the app still builds. Choose **Field guide → Beginner set → Review birds → Review downloads** to download your own media.

## Adding mnemonics and listening tips

Edit [Resources/mnemonics.json](Resources/mnemonics.json). Use the scientific name exactly as shown on the answer screen as the key. Include the English name in `name`, a short memory phrase in `mnemonic`, and an optional listening cue in `tip`. Keep one entry per species.

Run `./build.sh test` and `./build.sh`, then reopen the rebuilt app. Existing study sets pick up new entries without another import. Adding an entry does not add the bird to the [beginner set](Resources/birds.json) or download media.

## Local data and review scheduling

Local builds and the installed app share the same bundle identifier. They use the same macOS preferences for study sets, imported bird metadata, review timing and settings. Dawn Chorus stores downloaded media in the `Photos/` and `Songs/` subfolders of `~/Library/Application Support/Dawn Chorus/`. Cached catalogs sit alongside those folders.

History starts with version 1.5. The app stores each guess locally in `~/Library/Application Support/Dawn Chorus/Guesses.jsonl`. Earlier versions stored review counts and scheduling data only.

New birds get a first turn. After that, the app ranks birds by `waiting × (2 + misses)`. Here, `waiting` counts questions answered since the last review of that bird, and `misses` counts mistakes in its last ten answers across both modes. Ties are random. The schedule persists across rounds and restarts. Version 1.6 imports existing multiple-choice answers and retains earlier review counts. Older Recall outcomes were not stored individually.

## Create a DMG

With the verified `Data/Starter` folder in place, run `./make-dmg.sh` on macOS with Python 3.9 or newer and a Swift toolchain that supports both Mac architectures. The script installs [dmgbuild](https://github.com/dmgbuild/dmgbuild) in a local virtual environment under `.build/`, runs the tests, builds the universal app, and verifies the mounted disk image. The DMG and SHA-256 checksum are written to `.build/`.

## Sharing a build

The DMG contains the verified starter set and its attribution and license notices. Additional media is downloaded on each Mac. Keep API keys, downloaded catalogs, backups and user data private.

Review the [license and data use terms](README.md#license-and-data-use), [third-party notices](THIRD_PARTY_NOTICES.md) and [media credits](CREDITS.md) before distributing a build.
