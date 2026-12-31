# Loik Mon OCR

A native Mac app that turns the Mon text in books and photos into text you can edit. It reads on your Mac: no page ever leaves it.

1. **Add files**: PDF, PNG, JPEG, HEIC or TIFF.
2. **Choose pages**: all of them, or only some.
3. **Check and correct**: the picture on the left, the text on the right.
4. **Export**: Word, PDF, EPUB or plain text, with cover, title, author, language and year.

Pictures on a page are found by the model, cut out of the original and put into the text at their place, also in the Word, PDF and EPUB files. In the check step one can be moved, removed, or added by drawing around it.

**Chapters** become the table of contents of the Word, PDF and EPUB files. When a book has a printed table of contents, the app finds its titles in the text by itself and begins a chapter at each of them. In the check step chapters can be added, renamed, removed, or made part of another. Without chapters, every heading goes into the table of contents.

The screen is in English, Mon and Burmese. Needs a Mac with Apple silicon, 8 GB of memory or more, and about 3 GB of free disk space.

## Build

Open `loik mon ocr.xcodeproj` in Xcode 27 and press Run. Xcode fetches the two packages (`mlx-swift`, `mlx-swift-lm`) by itself. At the first start the app downloads the model (1.4 GB) from [Hugging Face](https://huggingface.co/saikchan/surya-mon-ocr).

Run uses the **Release** configuration on purpose: reading a page in Debug is many times slower.

## New models without a new app

The app looks for a new version tag (`v5`, `v6`, …) in the model repository once a day. The new model is downloaded beside the old one, its checksum is compared, and it is made ready for the Mac. Only then does it replace the old one, which stays to go back to. A model of another architecture is refused and the present one keeps working: that one needs a new version of the app.

To publish a model, upload `config.json`, `tokenizer.json` and `model.safetensors`, and add the next tag.

## Memory

| Mac | Pages at once | Model after a pause |
|---|---|---|
| 8 GB | 1, at most 2 | closed after 45 seconds |
| 16 GB | 2, at most 4 | closed after 10 minutes |
| 24-32 GB | 4, at most 8 | closed after 10 minutes |
| 48 GB and more | 8, at most 16 | closed after 10 minutes |

The number goes up while that is faster, and down when macOS starts to swap.

## Code

| Folder | What is in it |
|---|---|
| `Packages/LoikMonKit/Sources/MonCore` | Everything that has no screen and no GPU: spelling rules, syllables, page parts, documents, reading order, editing, Word and EPUB, model updates, the words of the screen |
| `Packages/LoikMonKit/Sources/MonEngine` | The model, on Apple's MLX |
| `Packages/LoikMonKit/Sources/loikmon-read` | A command line tool to try a model on pictures |
| `loik mon ocr` | The app in SwiftUI, one folder for each part of the screen |

The spelling and page rules are those of [mon-ocr](https://github.com/NaiSaikChan/mon-ocr), and must stay the same as there: the model was trained with them. `Tests/make_fixtures.py` writes the answers of the Python code, and the Swift tests compare with them. When a rule changes there, run it again.

`MonCore` also builds on Linux: `swift test --filter MonCoreTests`.

The words of the screen are in `MonCore/Resources/words.json`. A word without Mon is shown in Burmese.

## Fonts

Pyidaungsu, mm3anonta and Padauk come with the app. In the settings and at export, any font that is installed on the Mac can be chosen too; the ones with Mon letters are listed first, and letters that a font lacks are shown in Pyidaungsu. A font goes into Word and EPUB files only when its maker allows that. The app says so when it cannot.

## Your documents

They are in the app's own folder: `~/Library/Containers/com.loikmon.loik-mon-ocr/Data/Library/Application Support/LoikMonOCR`. Each has a copy of the files, the text as it was read, and your corrections. They are not used for training.

See [NOTICE.md](NOTICE.md) for the model, the fonts and the data.
