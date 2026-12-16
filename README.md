# Dawn Chorus

A native SwiftUI app for learning 13 Eastern US birds by ear. Choose between Recall and Multiple choice. The Field guide lets you pick individual species or add two at a time.

## Practice modes

Use the switch at the top of the window. The app remembers your choice.

- **Recall** accepts a four-letter bird code or full English name. Type `AMRO` or `American Robin`, then press Return or click **Check**. Capitalization, hyphens and spaces in names are optional. Unknown entries let you retry. Any recognized answer is scored immediately, including a bird outside the practice group. Find the codes in the Field guide.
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

Use a recent Xcode or Command Line Tools installation with Swift 6. The app uses SwiftUI and AVFoundation and has no third-party dependencies.

```sh
./build.sh test
./build.sh
open ".build/Dawn Chorus.app"
```

The app is signed locally for development. Tests cover bird selection, the review queue, recording rotation and bundled resources. They run without network access or an API key.

## Local data

Git ignores the entire `Data/` directory. Without photos the app shows a bird symbol. To fetch missing photos from Wikimedia Commons and rebuild, run the following commands.

```sh
./fetch-photos.sh
./build.sh
```

The build copies optional `Data/photos/<id>.jpg` and `Data/recordings/<id>.mp3` files into the local app bundle. IDs come from `Resources/birds.json`. Use the credited originals for the starter tracks because the app adjusts playback for those recordings.

## Recordings

Git tracks no recordings. The app reuses recordings already in `~/Library/Application Support/Dawn Chorus/Songs/` and shares local preferences with other builds using the same bundle identifier.

On a new Mac, open **Field guide → Xeno-canto**, enter a [Xeno-canto API key](https://xeno-canto.org/account) and choose **Download songs**. The importer looks for up to three songs per bird. It keeps each recording and its attribution on the Mac. The app sends the key to Xeno-canto for the import and does not save it. Use the in-app field and keep keys out of source files and Git.

To include the optional original starter set from an existing Dawn Chorus app, point the build at its resources folder. Replace the example path below. This overrides the local starter folder for that build, independently of the photos.

```sh
export STARTER_DIR="/path/to/Dawn Chorus.app/Contents/Resources"
./build.sh test
./build.sh
unset STARTER_DIR
```

## Media credits

The [optional photographs](CREDITS.md) come from Wikimedia Commons. Each retains its listed license. The catalog in [Resources/birds.json](Resources/birds.json) also credits the optional starter tracks. Expand an individual bird in the Field guide to see the source and license for downloaded recordings. Check each recording’s terms before sharing any audio or app bundle.
