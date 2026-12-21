# CoverFlow pre macOS

Natívna macOS aplikácia v Swift / SwiftUI inšpirovaná klasickým **iOS 6 / iTunes Cover Flow** — čierne lesklé pozadie, 3D náklon obalov albumov, zrkadlový odraz na podlahe a otočenie obalu na zoznam skladieb.

## Funkcie

- **Klasický 3D Cover Flow (iOS 6 / iTunes štýl)**
  - Plynulé 3D otáčanie a ukladanie obalov albumov so zrkadlovým odrazom na lesklej čiernej podlahe
  - **Otočenie obalu o 180° na tracklist** — kliknutím na stredový album (alebo tlačidlo `(i)` / kláves `Enter`) sa obal otočí a zobrazí kompletný zoznam skladieb s priamym prehrávaním
  - Klasický horizontálny Cover Flow posuvník pod albumom pre rýchle listovanie veľkou knižnicou
- **Lokálna hudba + Apple Music + Ukážka**
  - **Lokálna hudba**: vyber priečinok (alebo priečinok / skladby jednoducho potiahni do okna) — podporuje `MP3`, `M4A`, `FLAC`, `WAV`, `AIFF`, `AAC`, `ALAC`, číta ID3/MP4 tagy, vložené obaly aj súbory `cover.jpg` / `folder.jpg` v priečinku a ukladá zoznam priečinkov
  - **Apple Music**: načítava albumy a skladby priamo z macOS aplikácie **Hudba (Music.app)** vrátane obalov albumov a priameho ovládania prehrávania
  - **Ukážka**: 10 vstavaných demo albumov s grafikou a ambient syntetizátorom na okamžité vyskúšanie
- **Ovládanie pre Mac**
  - Plynulý scroll na trackpade (dvoma prstami) aj kolieskom myši s automatickým zarovnaním na najbližší obal
  - Ťahanie (drag) myšou priamo po pódiu
  - Rýchle vyhľadávanie podľa albumu, interpreta alebo názvu skladby (`⌘F`)

## Klávesové skratky

| Skratka | Akcia |
| --- | --- |
| `←` / `→` | Predchádzajúci / nasledujúci album |
| `Medzerník` | Prehrať / pozastaviť |
| `Enter` alebo `I` | Otočiť stredový obal (zobraziť / skryť zoznam skladieb) |
| `Dvojklik` na obal | Vycentrovať a spustiť prehrávanie albumu |
| `↑` / `↓` | Hlasitosť + / − |
| `⌘O` | Pridať lokálny priečinok s hudbou |
| `⌘R` | Obnoviť knižnicu Apple Music |
| `⌘F` | Vyhľadávanie |
| `⌘←` / `⌘→` | Predchádzajúca / ďalšia skladba |
| `Esc` | Otočiť obal späť / zatvoriť vyhľadávanie |

## Spustenie a zostavenie

Vyžaduje **macOS 14+** a **Swift 6+** (Command Line Tools alebo Xcode).

### Rýchle spustenie z terminálu

```bash
swift run
```

### Zostavenie samostatnej aplikácie `CoverFlow.app`

```bash
./scripts/bundle_app.sh
open dist/CoverFlow.app
```

> **Poznámka k Apple Music:** Pri prvom načítaní knižnice Apple Music sa macOS opýta na povolenie ovládať aplikáciu **Hudba** (*Systémové nastavenia → Súkromie a bezpečnosť → Automatizácia*).

### Spustenie testov

```bash
swift test
```
