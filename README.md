# Dawn Chorus

Learn bird songs by ear on a Mac. Start with five Eastern US birds or bring a list from anywhere in the world. Each study set draws on the same local collection of photos and recordings. Once the songs are downloaded, you can practice offline.

## License and data use

The original code, documentation and artwork are available under the [MIT license](LICENSE). This app is configured for personal, noncommercial study. [eBird.org](https://ebird.org/) supplies taxonomy data and requires prior written permission for commercial API use. Individual recordings and photos have separate licenses. Read the [third-party notices](THIRD_PARTY_NOTICES.md) before reusing the data or distributing a build.

## Quick start

1. Get a [Xeno-canto API key](https://xeno-canto.org/account) with your own account. Keep it private. No eBird key is required.
2. Download the repository ZIP and unzip it, or clone the repository. On a Mac with recent Apple Command Line Tools and Swift 6, open Terminal in the project folder and run the commands below. If you need the tools, run `xcode-select --install` first and wait for installation to finish.

   ```sh
   ./build.sh
   open ".build/Dawn Chorus.app"
   ```

3. A fresh checkout has no songs or photos. In **Field guide**, choose **Save selection** for the first five birds. Give the set a name, such as **Backyard**, and choose **Review birds**.
4. Check the selection, click **Review downloads**, enter your key and choose **Save & download**. The app looks for a photo and up to three Xeno-canto songs per bird. Size estimates vary with recording length. Start small. The app warns at 50 or more requested songs to help avoid bulk downloads.
5. Choose **Study now**, then **Play song**. Try **Multiple choice** for your first round. The quiz uses only birds with playable recordings in your selection.

To launch from Finder, press Command-Shift-G in the project folder and enter `.build`. You can copy Dawn Chorus.app into Applications. After rebuilding, replace that copy to get the new version.

## Copy a bird list from eBird

1. On an eBird hotspot’s **Bird List** page, choose your date filters and let the list load. Click inside the page and press **⌘A**, then **⌘C**.
2. Open **Field guide → New set**, give it a name and click **Paste eBird page**. Dawn Chorus reads the copied names and species links locally. You can also paste with **⌘V** in the text box and let **Review birds** extract names from the text.
3. Check the matches by family before confirming. Only copied content is available. If the page has more results, copy each page and use the button again to append. Duplicates merge on review.

Copy the page contents rather than the address. Navigation and unmatched text are skipped for page imports. Check for missing names or incidental matches, especially when the page includes observer names or unusual taxa.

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
- Use eBird English names or scientific names such as `Turdus merula`. The locally cached North American code list also supports entries like `AMRO`. For international birds, use full names. Imported birds may have no mnemonic.
- **Review downloads** counts only missing media. Choose **Save without downloading** to prepare a set offline. To resume a partial download, select the set, choose **Edit set**, and review it again. Some species have no suitable song or photo. A missing picture uses a bird icon.
- Switch saved sets with the menu beside **New set**. Switching starts a fresh round. **Edit set** changes the saved list. Using the individual switches creates a temporary selection you can save separately. The trash button removes only the set. Your files and review history stay in the library.

On first launch the app downloads the [IBP/AOS alpha codes](https://birdpop.org/pages/birdSpeciesCodes.php) and saves them on this Mac. If the download fails, use full names and choose **Field guide → Retry codes** when online.

The first list import needs internet to cache the [eBird species catalog](https://api.ebird.org/v2/ref/taxonomy/ebird?fmt=json&cat=species). Matching runs locally. Without that catalog you can still select birds in your library. Downloading media sends species lookups to Wikipedia, Wikimedia Commons and Xeno-canto. Only Xeno-canto receives your API key. **Save in Keychain** is optional. Use **Use saved key** or **Forget key** on the download screen when songs are missing.

## Practice modes

Use the switch at the top of the window. The app remembers your choice.

- **Recall** accepts a four-letter bird code or full English name. Type `AMRO` or `American Robin`, then press Return or click **Check**. Capitalization, hyphens and spaces in names are optional. Unknown entries let you retry. A recognized answer is scored immediately. Recall recognizes library names and the downloaded code list. Find the codes in the Field guide.
- **Multiple choice** shows four species and **None of the above** immediately. About one in five questions omit the singing bird from the four names. Small practice groups draw extra names from the Field guide. Only selected birds supply the audio.

Typed guesses and Multiple choice are scored automatically. If you use **Hint** and click a bird name in Recall, you can still mark **Got it** or **Missed**. Select **Next** or press Return to continue. Switch modes before answering to keep the current recording and round progress.

## Quiz length

Choose 1–100 songs in **Field guide → Quiz length**. The default is 10. Choose a preset or use the stepper. Changes apply when you close the guide. If you have already completed that many songs, the new length starts with the next quiz. The setting is saved across launches.

## Review timing

Dawn Chorus remembers up to ten answered questions for each bird across both modes. Each wrong choice or **Missed** increases the priority of that bird. With fewer than ten attempts, it uses the available results. Replays, flags and unanswered questions do not count.

New birds get a first turn. After that, priority is the number of questions answered since that bird was last reviewed multiplied by two plus its recent miss count, or `waiting × (2 + misses)`. Ties are random. The schedule persists across rounds and restarts. Version 1.6 imports existing multiple-choice answers and retains earlier review counts. Older Recall outcomes were not stored individually.

## Your progress

Click the profile icon beside Field guide to see overall multiple-choice accuracy, your current streak, results by bird or day, and a dated list of guesses. Each submitted multiple-choice answer counts immediately, including **None of the above**. The bird breakdown uses the actual singing species. Recall answers do not affect multiple-choice accuracy.

The chart shows the percentage correct for today and the previous nine local calendar days. Hover over a bar to see the exact count. A dash marks days without guesses.

History starts with version 1.5. The app stores each guess locally in `~/Library/Application Support/Dawn Chorus/Guesses.jsonl`. Earlier versions stored review counts and scheduling data only.

## Flag a busy recording

During playback or after revealing the bird, choose **Flag for replacement** to stop and exclude that clip. **Play another** keeps the same bird and leaves your rating untouched. **Undo flag** restores it immediately. Later, use **Field guide → Flagged recordings → Restore**. The original files stay on disk.

To fill the gaps, open **Field guide → Xeno-canto**, enter your API key and select **Find replacements**. The app skips known clips and favors songs with no other species listed. Background sounds can still be present.

## Build on macOS

The app uses SwiftUI and AVFoundation. Run the offline tests before rebuilding.

```sh
./build.sh test
./build.sh
open ".build/Dawn Chorus.app"
```

The app is signed locally for development. Tests cover list matching, study sets, scoped imports, bird selection, the review queue, recording rotation and bundled resources. They run without network access or an API key.

## Local data

Study sets, imported bird metadata, review timing and settings use local macOS preferences. Downloads and the taxonomy cache live in `~/Library/Application Support/Dawn Chorus/`, with media in `Photos/` and `Songs/`.

Git ignores the entire `Data/` directory. To bundle optional photos for the 13 original species before building, run the following commands.

```sh
./fetch-photos.sh
./build.sh
```

The build copies optional `Data/photos/<id>.jpg` and `Data/recordings/<id>.mp3` files into the local app bundle. IDs come from `Resources/birds.json`. Use the credited originals for the starter tracks because the app adjusts playback for those recordings.

## Recordings

Git tracks no recordings. The app reuses recordings already in `~/Library/Application Support/Dawn Chorus/Songs/` and shares local preferences with other builds using the same bundle identifier.

The separate **Field guide → Xeno-canto** panel fills missing songs across the entire library or finds replacements for flagged clips. Use **Edit set** for downloads limited to one set.

To include the optional original starter set from an existing Dawn Chorus app, point the build at its resources folder. Replace the example path below. This overrides the local starter folder for that build, independently of the photos.

```sh
export STARTER_DIR="/path/to/Dawn Chorus.app/Contents/Resources"
./build.sh test
./build.sh
unset STARTER_DIR
```

## Sharing a build

Share the source so each person can download their own media. For a build without personal media, use a fresh clone with `STARTER_DIR` unset and no `Data/` folder. Check the app's Resources folder before distributing it. Keep API keys, downloaded catalogs, backups and user data private.

## Media credits

The [optional photographs](CREDITS.md) come from Wikimedia Commons. Each retains its listed license. The catalog in [Resources/birds.json](Resources/birds.json) also credits the optional starter tracks. Expand an individual bird in the Field guide to see photo and recording credits. Photos for new species come from the Wikipedia article’s free lead image on Wikimedia Commons. Check the linked file page for details. Check each recording’s terms before sharing any audio or app bundle.

See [future plans](plans/README.md) for ideas under consideration.
