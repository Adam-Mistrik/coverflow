# CoverFlow pre macOS

Natívna macOS aplikácia v Swift / SwiftUI spájajúca klasický **iPad Music Flow / iOS 6 Cover Flow** (sklopná horná ovládacia lišta s `Hide`, ovládaním hlasitosti, 2-riadkovým prehrávačom so scrubberom, tlačidlom `Now Playing`, vyhľadávaním a zrkadlovými odrazmi) s moderným **iOS 17 Apple Music** štýlom (dynamické rozmazané ambientné pozadie podľa farieb obalu albumu, zaoblené obaly a `E` Explicit odznaky).

## Funkcie

- **3D Cover Flow na celú obrazovku + dynamické ambientné pozadie**
  - Plynulé 3D otáčanie a ukladanie obalov albumov so zrkadlovým odrazom na podlahe
  - Automatické extrahovanie farieb z aktuálneho obalu albumu pre jemné rozmazané pozadie (možnosť prepnúť na čistú čiernu cez `⌘G`)
  - **Otočenie obalu o 180° na tracklist** — kliknutím na stredový album (alebo `(i)` / `Enter`) zobrazíš zoznam skladieb s priamym spustením
- **Sklopná horná ovládacia lišta (Music Flow HUD)**
  - **Skryť (`H`)**: jedným klikom skryješ lištu pre úplne čistý Cover Flow na celú obrazovku
  - **Hlasitosť + zdroj hudby**: klasický lesklý modrý posuvník hlasitosti a rýchle prepínanie medzi `Apple Music`, `Lokálna hudba` a `Ukážka`
  - **Prehrávač v strede**: `Shuffle`, `Predchádzajúca`, `Prehrať / Pozastaviť`, `Ďalšia`, `Repeat` a časový posuvník s uplynulým aj zostávajúcim časom
  - **Now Playing**: otvára prehľad práve prehrávanej skladby, fronty albumu a skok priamo na hrajúci album
  - **Vyhľadávanie (`⌘F`)**: okamžité filtrovanie podľa albumu, interpreta alebo názvu skladby
- **Apple Music + Lokálna hudba + Ukážka**
  - **Apple Music**: využíva natívny `iTunesLibrary.framework` (`ITLibrary`) na okamžité načítanie celej knižnice vrátane obalov a `E` príznakov + in-process `NSAppleScript` (`com.apple.Music`) a `DistributedNotificationCenter` na ovládanie a živú synchronizáciu s macOS apkou **Hudba**
  - **Lokálna hudba**: podpora `MP3`, `M4A`, `FLAC`, `WAV`, `AIFF`, `AAC`, `ALAC` vrátane drag & drop priečinkov
  - **Ukážka**: 10 ukážkových albumov s grafikou a vstavaným syntetizátorom

## Klávesové skratky

| Skratka | Akcia |
| --- | --- |
| `←` / `→` | Predchádzajúci / nasledujúci album |
| `Medzerník` | Prehrať / pozastaviť |
| `Enter` alebo `I` | Otočiť stredový obal (zoznam skladieb) |
| `Dvojklik` na obal | Vycentrovať a spustiť prehrávanie albumu |
| `H` | Skryť / zobraziť hornú lištu |
| `⌘G` | Prepnúť ambientné pozadie / čistú čiernu |
| `⌘F` | Vyhľadávanie |
| `↑` / `↓` | Hlasitosť + / − |
| `⌘O` | Pridať lokálny priečinok s hudbou |
| `⌘R` | Obnoviť knižnicu Apple Music |
| `⌘←` / `⌘→` | Predchádzajúca / ďalšia skladba |
| `Esc` | Zavrieť Now Playing / otočiť obal späť / opustiť hľadanie |

## Zostavenie a spustenie

Vyžaduje **macOS 14+** a **Swift 6+**.

```bash
./scripts/bundle_app.sh
open dist/CoverFlow.app
```

> **Povolenia pre Apple Music:** Skript `./scripts/bundle_app.sh` aplikáciu automaticky ad-hoc podpisuje (`codesign`), aby macOS korektne zobrazil dialóg na povolenie prístupu k **Hudbe** (*Systémové nastavenia → Súkromie a bezpečnosť → Automatizácia* a *Médiá a Apple Music*).
