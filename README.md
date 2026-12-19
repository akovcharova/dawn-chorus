# Dawn Chorus

Learn bird songs by ear on a Mac. The Mac installer includes a photo, song, mnemonic and listening tip for each of 13 Eastern US birds. Start offline, then add birds from anywhere in the world.

## Install on a Mac

**[Download Dawn Chorus for Mac](https://github.com/akovcharova/dawn-chorus/releases/latest)** · Choose the **.dmg** under **Assets**. The offline starter set is included starting with version 2.4.

The universal app targets macOS Sonoma 14 or later on Apple Silicon and Intel Macs. You don't need Xcode or Terminal.

1. Open the **Dawn-Chorus** disk image in Downloads.
2. Drag **Dawn Chorus** onto the **Applications** folder in the installer window. If you're updating, quit Dawn Chorus first and replace the older copy.
3. Eject the Dawn Chorus disk image in Finder. Open **Dawn Chorus** from Applications.

### If macOS can't verify the developer

This free build is ad-hoc signed and hasn't been notarized by Apple. Only proceed if you trust this project and downloaded the DMG from the release linked above.

After trying to open the app, go to **System Settings → Privacy & Security**. Scroll to **Security**, click **Open Anyway** for Dawn Chorus, then confirm. If macOS reports malware or a damaged app, stop. See [Apple's instructions for opening apps safely](https://support.apple.com/en-us/102445).

## Start your first quiz

1. Open the Mac release and click **Play song**. All 13 Eastern US birds are ready on a fresh install. No account, API key or internet connection is needed for the starter quiz.
2. Choose **Multiple choice** to guess from four names and **None of the above**, or **Recall** to type a full bird name. Four-letter codes become available after the first code-list download.
3. Check the answer, photo and listening tip. Click **Next** to keep going. To start smaller, choose **Field guide → First five**.

For additional species or more recordings, get your own [Xeno-canto API key](https://xeno-canto.org/account). In the Field guide, choose **New set** to import a list or **Xeno-canto** to fill in missing recordings. You don't need an eBird key.

## Screenshots

| Recall | Multiple choice |
| --- | --- |
| [![Recall mode with a four-letter guess and Hint and Check buttons](docs/screenshots/recall.png)](docs/screenshots/recall.png) | [![Multiple choice with four bird names and None of the above](docs/screenshots/multiple-choice.png)](docs/screenshots/multiple-choice.png) |

**After your guess** you can replay the song, check the mnemonic and open the species page on eBird.

[![Correct Northern Cardinal answer with its photograph, song mnemonic and listening tip](docs/screenshots/answer.png)](docs/screenshots/answer.png)

| Field guide | Your progress |
| --- | --- |
| [![Field guide with quiz length controls and bird toggles](docs/screenshots/field-guide.png)](docs/screenshots/field-guide.png) | [![Sample statistics showing accuracy, streak, ten days of results and performance by species](docs/screenshots/stats.png)](docs/screenshots/stats.png) |

Screenshots use sample practice data. [Photo credits and licenses](CREDITS.md) include the Northern Cardinal by Rhododendrites, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).

## Copy a bird list from eBird

1. On an eBird hotspot’s **Bird List** page, choose your date filters and let the list load. Click inside the page and press **⌘A**, then **⌘C**.
2. Open **Field guide → New set**, give it a name and click **Paste eBird page**. Dawn Chorus reads the copied names and species links locally. You can also paste with **⌘V** in the text box and let **Review birds** extract names from the text.
3. Check the matches by family before confirming. Only copied content is available. If the page has more results, copy each page and use the button again to append. Duplicates merge on review.

Copy the page contents rather than the address. Navigation and unmatched text are skipped for page imports. Check the extracted list for missing birds or incorrect matches, especially when the page includes observer names or unusual taxa.

## Make your own study set

Choose **Field guide → New set**. Name your set and paste one bird per line, or choose **Open text file** for a UTF-8 plain text file. For example,

```text
Northern Cardinal
American Robin
Blue Jay
Wood Thrush
Red-eyed Vireo
```

- **Review birds** groups matches by family. Choose whole families or individual birds. Blank lines and duplicates are ignored. Go back to fix unmatched names, or continue to skip them.
- Use eBird English names or scientific names such as `Turdus merula`. The locally cached North American code list also supports entries like `AMRO`. For international birds, use full names. Any species listed in [mnemonics.json](Resources/mnemonics.json) shows its memory phrase and listening tip across study sets.
- **Review downloads** counts only missing media. Choose **Save without downloading** to prepare a set offline. To resume a partial download, select the set, choose **Edit set**, and review it again. Some species have no suitable song or photo. A missing picture uses a bird icon.
- Switch saved sets with the menu beside **New set**. Switching starts a fresh round. **Edit set** changes the saved list. Using the individual switches creates a temporary selection you can save separately. The trash button removes only the set. Your files and review history stay in the library.

On first launch the app downloads the [IBP/AOS alpha codes](https://birdpop.org/pages/birdSpeciesCodes.php) and saves them on this Mac. If the download fails, use full names and choose **Field guide → Retry codes** when online.

The first list import needs internet to cache the [eBird species catalog](https://api.ebird.org/v2/ref/taxonomy/ebird?fmt=json&cat=species). Matching runs locally. Without that catalog you can still select birds in your library. Downloading media sends species lookups to Wikipedia, Wikimedia Commons and Xeno-canto. Only Xeno-canto receives your API key. **Save in Keychain** is optional. Use **Use saved key** or **Forget key** on the download screen when songs are missing.

## Adding mnemonics and listening tips

Edit [Resources/mnemonics.json](Resources/mnemonics.json). Use the scientific name exactly as shown on the answer screen as the key. Include the English name in `name`, a short memory phrase in `mnemonic`, and an optional listening cue in `tip`. Keep one entry per species.

Run `./build.sh test` and `./build.sh`, then reopen the rebuilt app. Existing study sets pick up new entries without another import. Adding an entry does not add the bird to the [beginner set](Resources/birds.json) or download media.

## Practice modes

Use the switch at the top of the window. The app remembers your choice.

- **Recall** accepts a four-letter bird code or full English name. Type `AMRO` or `American Robin`, then press Return or click **Check**. Capitalization, hyphens and spaces in names are optional. Unknown entries let you retry. A recognized answer is scored immediately. Recall recognizes library names and the downloaded code list. Find the codes in the Field guide.
- **Multiple choice** shows four species and **None of the above** immediately. About one in five questions omit the singing bird from the four names. Small practice groups draw extra names from the Field guide. Only selected birds supply the audio.

Typed guesses and Multiple choice are scored automatically. If you use **Hint** and click a bird name in Recall, you can still mark **Got it** or **Missed**. Select **Next** or press Return to continue. Switch modes before answering to keep the current recording and round progress.

## Quiz length

Choose 1–100 songs in **Field guide → Quiz length**. The default is 10. Choose a preset or use the stepper. Changes apply when you close the guide. If you have already completed that many songs, the new length starts with the next quiz. The setting is saved across launches.

## Review timing

Dawn Chorus remembers up to ten answered questions for each bird across both modes. Each wrong choice or **Missed** increases the priority of that bird. With fewer than ten attempts, it uses the available results. Replays, deletions and unanswered questions do not count.

New birds get a first turn. After that, priority is the number of questions answered since that bird was last reviewed multiplied by two plus its recent miss count, or `waiting × (2 + misses)`. Ties are random. The schedule persists across rounds and restarts. Version 1.6 imports existing multiple-choice answers and retains earlier review counts. Older Recall outcomes were not stored individually.

## Your progress

Click the profile icon beside Field guide to see overall multiple-choice accuracy, your current streak, results by bird or day, and a dated list of guesses. Each submitted multiple-choice answer counts immediately, including **None of the above**. The bird breakdown uses the actual singing species. Recall answers do not affect multiple-choice accuracy.

The chart shows the percentage correct for today and the previous nine local calendar days. Hover over a bar to see the exact count. A dash marks days without guesses.

History starts with version 1.5. The app stores each guess locally in `~/Library/Application Support/Dawn Chorus/Guesses.jsonl`. Earlier versions stored review counts and scheduling data only.

## Remove a busy recording

For a built-in song, **Exclude recording** skips it across all study sets. The original stays inside the signed app.

For a downloaded song, choose **Delete recording** to immediately remove the local audio and its credit file across all study sets. There is no undo. The app remembers the recording ID and species so it can skip that recording in future downloads. Previously flagged Xeno-canto recordings are removed when the app opens.

**Play another** keeps the same bird and leaves your score untouched. If no songs remain for that bird, **Find songs** opens the Field guide.

To fill the gaps, open **Field guide → Xeno-canto**, enter your API key and select **Find replacements**. The app skips known clips and favors songs with no other species listed. Background sounds can still be present.

## Build on macOS

The full-size media files stay outside Git. For the same starter set as the release, open the DMG in Finder, right-click Dawn Chorus, choose **Show Package Contents**, and copy `Contents/Resources/Starter` into the project's `Data/` folder as `Data/Starter`. The build verifies the files against [the starter checksums](Packaging/starter.sha256). Without this folder the app still builds. Choose **Field guide → Beginner set → Review birds → Review downloads** to download your own media.

To build from source, clone the repository or unzip the source archive. Use a Mac with recent Apple Command Line Tools and Swift 6. Run `xcode-select --install` if you need the tools. Run the following commands in Terminal from the project directory.

```sh
./build.sh test
./build.sh
open ".build/Dawn Chorus.app"
```

The app is signed locally for development. Tests cover list matching, study sets, scoped imports, bird selection, the review queue, recording rotation and bundled resources. They run without network access or an API key.

## Local data

Study sets, imported bird metadata, review timing and settings use local macOS preferences. Downloads and the taxonomy cache live in `~/Library/Application Support/Dawn Chorus/`, with media in `Photos/` and `Songs/`.

The 13 built-in songs count toward the target of three recordings per bird. The app keeps existing study sets, downloaded songs and exclusions across updates. For the 13 starter species it displays the included photographs.

The separate **Field guide → Xeno-canto** panel fills missing songs across the entire library or finds replacements for deleted clips. Use **Edit set** for downloads limited to one set.

## Create a DMG

With the verified `Data/Starter` folder in place, run `./make-dmg.sh` on macOS with Python 3.9 or newer and a Swift toolchain that supports both Mac architectures. The script installs [dmgbuild](https://github.com/dmgbuild/dmgbuild) in a local virtual environment under `.build/`, runs the tests, builds the universal app, and verifies the mounted disk image. The DMG and SHA-256 checksum are written to `.build/`.

## Sharing a build

The DMG contains the verified starter set and its attribution and license notices. Additional media is downloaded on each Mac. Keep API keys, downloaded catalogs, backups and user data private.

## License and data use

The original code, documentation and artwork are available under the [MIT license](LICENSE). This app is configured for personal, noncommercial study. [eBird.org](https://ebird.org/) supplies taxonomy data and requires prior written permission for commercial API use. Individual recordings and photos have separate licenses. Read the [third-party notices](THIRD_PARTY_NOTICES.md) before reusing the data or distributing a build.

## Media credits

Expand any bird in the Field guide for photo and recording credits, including the starter media. See [credits](CREDITS.md) for sources and [third-party notices](THIRD_PARTY_NOTICES.md) for reuse terms.
