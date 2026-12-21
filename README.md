# CoverFlow pre macOS

Natívna macOS aplikácia v Swift / SwiftUI spájajúca klasický **iPad Music Flow / iOS 6 Cover Flow** s moderným **iOS 17 Apple Music** štýlom — vrátane vysúvacieho vinylu z obalu albumu, synchronizovaných textov piesní, dynamického ambientného pozadia a podpory mediálnych kláves Macu.

## Funkcie

- **3D Cover Flow + vysúvací 12" vinyl**
  - Plynulé 3D otáčanie obalov albumov so zrkadlovým odrazom na podlahe a dynamickým rozmazaným pozadím podľa farieb obalu (`⌘G` prepína čistú čiernu)
  - **Vysúvací vinyl**: kliknutím na hornú časť obalu (alebo klávesom `V`) sa z obalu plynulo vysunie čierny vinyl s drážkami a etiketou z obalu albumu, ktorý sa pri prehrávaní plynulo otáča bez trhnutia pri pauze
  - **Otočenie obalu o 180° na tracklist**: kliknutím na stred obalu (alebo `Enter` / `I`) zobrazíš zoznam skladieb s priamym spustením
- **Synchronizované texty piesní (Lyrics)**
  - Tlačidlo **Text piesne** (`L`) otvorí priehľadný bočný panel s automatickým karaoke posúvaním a kliknutím na ľubovoľný riadok preskočíš priamo na dané miesto v skladbe
  - Podporuje vložené texty v lokálnych súboroch, texty z Apple Music, online databázu **LRCLIB** aj vstavané synchronizované ukážkové texty
- **Prepracovaný ovládací panel & prehrávač**
  - Väčšie plastické tlačidlá (`Shuffle`, `Predchádzajúca`, `Prehrať/Pozastaviť`, `Ďalšia`, `Repeat`, `Vinyl`, `Text piesne`, `Now Playing`, `Skryť`)
  - Responzívny časový posuvník (kliknutie aj plynulé ťahanie) so živou synchronizáciou z Apple Music aj lokálnych súborov
- **Podpora klávesnice a mediálnych kláves Macu**
  - Natívna integrácia `MediaPlayer` (`MPNowPlayingInfoCenter` + `MPRemoteCommandCenter`) pre hardvérové klávesy `⏮` / `⏯` / `⏭`, AirPods a Ovládacie centrum macOS
- **Apple Music + Lokálna hudba + Ukážka**
  - **Apple Music**: natívny `iTunesLibrary.framework` + locale-safe `NSAppleScript` (`com.apple.Music`) + živá synchronizácia cez `DistributedNotificationCenter`
  - **Lokálna hudba**: podpora `MP3`, `M4A`, `FLAC`, `WAV`, `AIFF`, `AAC`, `ALAC` vrátane drag & drop priečinkov

## Klávesové skratky

| Skratka | Akcia |
| --- | --- |
| `←` / `→` | Predchádzajúci / nasledujúci album |
| `Medzerník` alebo `⏯` | Prehrať / pozastaviť |
| `⌘←` / `⌘→` alebo `⏮` / `⏭` | Predchádzajúca / ďalšia skladba |
| `⌥←` / `⌥→` | Posunúť v skladbe o −10 s / +10 s |
| `Klik na vrch obalu` alebo `V` | Vytiahnuť / zasunúť vinyl z obalu |
| `L` | Zobraziť / skryť text piesne |
| `Enter` alebo `I` | Otočiť stredový obal (zoznam skladieb) |
| `Dvojklik` na obal | Vycentrovať a spustiť prehrávanie albumu |
| `H` | Skryť / zobraziť hornú lištu |
| `N` | Otvoriť / zavrieť Now Playing |
| `S` / `R` | Náhodné poradie / Opakovanie |
| `↑` / `↓` / `M` | Hlasitosť + / − / Stlmiť |
| `⌘G` | Prepnúť ambientné pozadie / čistú čiernu |
| `⌘F` | Vyhľadávanie |
| `⌘O` / `⌘R` | Pridať lokálny priečinok / Obnoviť Apple Music |
| `Esc` | Zavrieť text piesne / Now Playing / otočiť obal späť / zasunúť vinyl |

## Zostavenie a spustenie

Vyžaduje **macOS 14+** a **Swift 6+**.

```bash
./scripts/bundle_app.sh
open dist/CoverFlow.app
```
