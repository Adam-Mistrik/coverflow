# CoverFlow pre macOS

[![Stiahnuť CoverFlow pre macOS](https://img.shields.io/badge/Stiahnu%C5%A5_CoverFlow.app-macOS_14%2B-000000?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/Adam-Mistrik/coverflow/releases/latest/download/CoverFlow-macOS.zip)
[![Všetky verzie (Releases)](https://img.shields.io/badge/GitHub-Releases-181717?style=for-the-badge&logo=github&logoColor=white)](https://github.com/Adam-Mistrik/coverflow/releases)

Natívna macOS aplikácia v Swift / SwiftUI spájajúca klasický **iOS 6 / iPad Cover Flow** s moderným **Apple Music** dizajnom — hlboká čierna, jemné celoobrazovkové ambientné pozadie podľa obalu hrajúceho albumu, vysúvací 12" vinyl z obalu, synchronizované texty piesní, Lossless / Hi-Res odznaky a podpora mediálnych kláves Macu.

## Rýchla inštalácia (bez kompilácie)

1. Klikni na tlačidlo **Stiahnuť CoverFlow.app** vyššie (stiahne sa `CoverFlow-macOS.zip`).
2. Rozbaľ ZIP a presuň **`CoverFlow.app`** do priečinka **Aplikácie** (`/Applications`).
3. Pri prvom spustení stiahnutej neoverenej apky na macOS na ňu klikni pravým tlačidlom → **Otvoriť** (alebo v Termináli `xattr -cr /Applications/CoverFlow.app`).

## Funkcie

- **3D Cover Flow + vysúvací 12" vinyl**
  - Plynulé 120fps 3D otáčanie obalov albumov so zrkadlovým odrazom na podlahe
  - **Vysúvací vinyl**: kliknutím na hornú časť obalu (alebo klávesom `V`) sa z obalu plynulo vysunie čierna platňa s drážkami a etiketou z obalu albumu
  - **Otočenie obalu na tracklist**: kliknutím na stred obalu (alebo `Enter` / `I`) zobrazíš zoznam skladieb s priamym spustením
- **Celoobrazovkové zobrazenie albumu + živý text piesne (Apple Music štýl)**
  - **Dvojklik na ľubovoľný album** otvorí veľký obal vľavo a synchronizovaný text práve prehrávanej piesne vpravo s jemným celoobrazovkovým ambientným pozadím vo farbách hrajúceho albumu
  - Kliknutím na ľubovoľný riadok textu preskočíš priamo na daný čas v skladbe
  - Podporuje vložené texty v lokálnych súboroch, texty z Apple Music, online databázu **LRCLIB** aj ukážkové texty
- **Lossless / Hi-Res Lossless / Dolby Atmos odznaky**
  - Automaticky číta kodek (`ALAC`, `FLAC`, `WAV`, `AIFF`, `AAC`, `MP3`), bitovú hĺbku (`16-bit` / `24-bit`), vzorkovaciu frekvenciu (`44.1 kHz` / `96 kHz`…) a bitrate
- **Apple Music + Lokálna hudba + Ukážka**
  - **Apple Music**: natívny `iTunesLibrary.framework` + `NSAppleScript` (`com.apple.Music`) + živá synchronizácia cez `DistributedNotificationCenter`
  - **Lokálna hudba**: podpora `MP3`, `M4A`, `FLAC`, `WAV`, `AIFF`, `AAC`, `ALAC` vrátane drag & drop priečinkov
  - **Podpora klávesnice a mediálnych kláves Macu**: `MediaPlayer` (`MPNowPlayingInfoCenter` + `MPRemoteCommandCenter`) pre `⏮` / `⏯` / `⏭`, AirPods a Ovládacie centrum

## Klávesové skratky

| Skratka | Akcia |
| --- | --- |
| `←` / `→` | Predchádzajúci / nasledujúci album |
| `Dvojklik` na obal | Otvoriť zväčšený album + synchronizovaný text piesne |
| `Medzerník` alebo `⏯` | Prehrať / pozastaviť |
| `⌘←` / `⌘→` alebo `⏮` / `⏭` | Predchádzajúca / ďalšia skladba |
| `⌥←` / `⌥→` | Posunúť v skladbe o −10 s / +10 s |
| `Klik na vrch obalu` alebo `V` | Vytiahnuť / zasunúť vinyl z obalu |
| `L` | Zobraziť / skryť bočný panel s textom piesne |
| `Enter` alebo `I` | Otočiť stredový obal (zoznam skladieb) |
| `H` | Skryť / zobraziť hornú lištu |
| `N` | Otvoriť / zavrieť Now Playing |
| `S` / `R` | Náhodné poradie / Opakovanie |
| `↑` / `↓` / `M` | Hlasitosť + / − / Stlmiť |
| `⌘G` | Prepnúť ambientné pozadie / čistú čiernu |
| `⌘F` | Vyhľadávanie |
| `⌘O` / `⌘R` | Pridať lokálny priečinok / Obnoviť Apple Music |
| `Esc` | Návrat z detailu / zavrieť text piesne / Now Playing / otočiť obal späť |

## Zostavenie zo zdrojového kódu

Vyžaduje **macOS 14+** a **Swift 6+**.

```bash
./scripts/bundle_app.sh
open dist/CoverFlow.app
```
