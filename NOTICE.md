# What this app uses

| What | From | Licence |
|---|---|---|
| Surya LoikMon OCR (downloaded, not in this repository) | Fine-tuned from [Surya OCR 2.5](https://huggingface.co/datalab-to/surya-ocr-2.5) by Datalab | Datalab's modified OpenRAIL-M. Its limits on use also apply to the users of this app. It is not free for every business, and not for products that compete with Datalab: ask Datalab before the app is distributed. |
| Pyidaungsu 2.5, Padauk, MON3 Anonta 1 (mm3anonta) | `MonCore/Resources/Fonts` | SIL Open Font License 1.1 (`OFL.txt`) |
| `syllables.json`: how often syllables occur in Mon and Burmese | Counted from the [Mon](https://mnw.wikipedia.org) and [Burmese](https://my.wikipedia.org) Wikipedia | CC BY-SA 4.0 |
| [mlx-swift](https://github.com/ml-explore/mlx-swift), [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm) | Apple | MIT |

Single Mon words of the screen were looked up in MediaWiki's Mon translation.

In `mm3anonta.ttf` one setting was changed: the embedding permission (`fsType`) from 4 to 0, so that Word lets readers edit a document with this font inside. Its licence allows that.
