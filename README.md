# Card & Passbook Scanner

Flutter mobile application that scans **credit/debit cards** and **bank passbooks** using on-device OCR, then extracts structured data with **manually implemented parsing logic** (no parsing libraries).

**Platform:** Android (mandatory) · iOS (optional, basic project structure included)

---

## Table of Contents

- [Features](#features)
- [Important Constraints](#important-constraints)
- [Core Algorithms](#core-algorithms)
- [Project Structure](#project-structure)
- [Prerequisites](#prerequisites)
- [Steps to Run](#steps-to-run)
- [Libraries Used](#libraries-used)
- [Assumptions Made](#assumptions-made)
- [Edge Cases Handled](#edge-cases-handled)
- [What Was Skipped (and Why)](#what-was-skipped-and-why)
- [Testing](#testing)
- [UI Overview](#ui-overview)
- [Evaluation Alignment](#evaluation-alignment)
- [Interview Discussion Topics](#interview-discussion-topics)

---

## Features

### 1. Card Scanner

- Open **camera** or pick from **gallery** to scan a credit/debit card
- Extract:
  - **Card Number** (with Luhn validation)
  - **Expiry Date** (`12/25`, `12-25`, `VALID THRU 12/25`, etc.)
  - **Card Holder Name** (when detected in OCR text)
- **Mask card number** in UI: `XXXX XXXX XXXX 1234`
- Display extracted fields in a structured card layout
- Show success / warning / error states (e.g. invalid Luhn, no data found)
- Optional **OCR debug** panel to inspect raw text (not shown as final output)

### 2. Passbook / Bank Document Scanner

- **Camera scan** or **image upload**
- Extract:
  - **Account Holder Name**
  - **Account Number** (disambiguated among multiple numbers)
  - **IFSC Code** (when present, 11-character Indian format)
- Display structured results with partial-field warnings
- Masked account number display in UI
- Optional **OCR debug** panel for troubleshooting

---

## Important Constraints

| Allowed | Not Allowed |
|---------|-------------|
| OCR libraries (ML Kit) | Backend / cloud APIs |
| Camera & gallery (`image_picker`) | Libraries for **parsing** extracted text |
| Manual parsing in Dart | Displaying raw OCR output as the result |

All parsing — card number, expiry, names, IFSC, account number, and Luhn validation — is implemented manually under `lib/parsers/`.

---

## Core Algorithms

### 1. Card Parser

**File:** `lib/parsers/card_parser.dart`

```dart
CardDetails parseCard(String rawText)
```

| Requirement | Implementation |
|-------------|----------------|
| Different card number formats | Supports spaced, dashed, and continuous digit groups (13–19 digits) |
| Inconsistent spacing | Normalizes separators before digit extraction |
| Expiry formats | `12/25`, `12-25`, `MM/YYYY`, `VALID THRU`, `EXP` patterns |
| Ignore invalid numbers | Prefers Luhn-valid candidates; warns if checksum fails |
| Card holder name | Shared `name_extractor.dart` — labels, layout near card number/expiry, spaced embossed letters |

### 2. Passbook Parser

**File:** `lib/parsers/passbook_parser.dart`

```dart
BankDetails parsePassbook(String rawText)
```

| Requirement | Implementation |
|-------------|----------------|
| Correct account number among multiple numbers | Label-first (`A/C NO`, `ACCOUNT NUMBER`) + scored digit-run candidates |
| IFSC pattern | `AAAA0XXXXXX` (11 chars), spaced IFSC, label + next-line code, OCR fixes on 5th `0` |
| Name from noisy text | Shared `name_extractor.dart` — labels, split lines, junk-word filtering (bank/branch/VISA) |

### 3. Luhn Algorithm (Mandatory)

**File:** `lib/parsers/luhn.dart`

```dart
bool isValidCard(String cardNumber)
```

- Manual mod-10 (Luhn) implementation
- Strips non-digits before validation
- Accepts lengths 13–19

---

## Project Structure

```
lib/
├── main.dart
├── models/
│   ├── card_details.dart
│   └── bank_details.dart
├── parsers/
│   ├── luhn.dart                 # isValidCard()
│   ├── card_parser.dart          # parseCard()
│   ├── passbook_parser.dart      # parsePassbook()
│   └── name_extractor.dart       # Shared name extraction logic
├── services/
│   └── ocr_service.dart          # ML Kit text recognition
├── screens/
│   ├── home_screen.dart
│   ├── card_scanner_screen.dart
│   └── passbook_scanner_screen.dart
├── theme/
│   └── app_theme.dart
├── utils/
│   ├── image_picker_helper.dart
│   └── image_source.dart
└── widgets/
    ├── image_preview.dart
    ├── detail_row.dart
    ├── status_banner.dart
    └── loading_overlay.dart

test/
├── luhn_test.dart
├── card_parser_test.dart
├── passbook_parser_test.dart
└── name_extractor_test.dart
```

---

## Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) **3.16+** (tested with Flutter 3.44)
- Android Studio or VS Code with Flutter extension
- **Android SDK** — API 36 (compile SDK), physical device or emulator (API 21+)
- USB debugging enabled (for physical device)

---

## Steps to Run

### 1. Clone the repository

```bash
git clone <your-repo-url>
cd flutter_App
```

### 2. Install dependencies

```bash
flutter pub get
```

### 3. Verify Flutter setup

```bash
flutter doctor
```

Resolve any Android toolchain / license issues reported by `flutter doctor`.

### 4. Run on Android device or emulator

```bash
flutter run
```

### 5. Run unit tests

```bash
flutter test
```

### 6. Build release APK (optional)

```bash
flutter build apk --release
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

### Troubleshooting

| Issue | Suggestion |
|-------|------------|
| Missing platform files | Run `flutter create .` once in project root (does not overwrite `lib/`) |
| Android SDK Platform 36 error | Install **Android SDK Platform 36** via Android Studio → SDK Manager |
| Gradle build failure | Run `flutter clean`, then `flutter pub get`, then `flutter run` |
| Camera permission denied | Grant camera permission in device Settings |

---

## Libraries Used

| Package | Version | Purpose |
|---------|---------|---------|
| `google_mlkit_text_recognition` | ^0.14.0 | **OCR only** — on-device text recognition |
| `image_picker` | ^1.1.2 | Camera capture & gallery image selection |
| `permission_handler` | ^11.3.1 | Camera permission request & settings redirect |
| `flutter` | SDK | UI framework |
| `flutter_test` | SDK | Unit tests (dev) |
| `flutter_lints` | ^4.0.0 | Lint rules (dev) |

### Not used

- No parsing libraries (no RegEx-based “smart parsers”, no NLP/ML for field extraction)
- No backend / Firebase / REST APIs
- No Tesseract (ML Kit chosen for simpler Flutter integration and on-device performance)

---

## Assumptions Made

1. **Latin script** — ML Kit Latin script recognizer; optimized for English text on cards and passbooks.
2. **Indian passbooks** — IFSC format (`AAAA0XXXXXX`) and labels such as `A/C NO`, `IFSC CODE`, `ACCOUNT HOLDER` are expected.
3. **Standard card layout** — Card number in a horizontal group; expiry near `VALID THRU` / `EXP`; holder name as embossed text, usually below the number.
4. **Single document per scan** — One card or one passbook page per image.
5. **On-device processing only** — No network calls; all OCR and parsing happen locally.
6. **OCR quality** — Reasonable lighting and focus; extremely blurry images may return partial or incorrect fields.
7. **Privacy** — Scanned images and extracted data are not persisted to disk by the app.

---

## Edge Cases Handled

| Edge case | Handling |
|-----------|----------|
| Blurry / partial scans | Best-effort extraction; warning banners when fields are missing |
| OCR misreads (O↔0, I↔1, S↔5, B↔8) | Context-specific correction in digit vs name parsers |
| Multiple numbers in text | Scoring system picks labeled / highest-confidence account number |
| Duplicate scans | User can tap **Reset** to clear and scan again |
| Missing fields | UI shows `Not detected` and warning/error banners |
| Invalid card number | Luhn check with warning message |
| Spaced embossed name (`J O H N   D O E`) | Collapsed into full name |
| Split name lines (`RAHUL` / `KUMAR SHARMA`) | Merged when both look like name fragments |
| IFSC with spaces (`SBIN 0001234`) | Normalized to 11-character code |
| Brand lines (`VISA PLATINUM`) | Filtered from card holder name candidates |

---

## What Was Skipped (and Why)

| Item | Reason |
|------|--------|
| **iOS full deployment** | Assignment lists iOS as optional; Android is mandatory |
| **Live camera preview with card frame overlay** | Out of scope for time box; `image_picker` camera is sufficient |
| **Card network detection (Visa/MC/Amex icon)** | Not required by assignment |
| **Scan history / database** | Not required; improves privacy and reduces scope |
| **Image preprocessing (deskew, contrast, crop ROI)** | Would improve OCR accuracy but adds significant complexity |
| **Hindi / regional language passbooks** | Latin OCR only; would need additional ML Kit scripts |
| **Backend or cloud OCR** | Explicitly disallowed |
| **CVV extraction** | Not requested; also a security-sensitive field |

---

## Testing

Run all tests:

```bash
flutter test
```

| Test file | Algorithm / area covered |
|-----------|--------------------------|
| `test/luhn_test.dart` | `isValidCard()` — valid/invalid numbers, formatting, length |
| `test/card_parser_test.dart` | `parseCard()` — number, expiry, holder, OCR fixes, empty input |
| `test/passbook_parser_test.dart` | `parsePassbook()` — IFSC, account number, holder name |
| `test/name_extractor_test.dart` | Shared name logic — card layout, labels, junk filtering |

**Requirement met:** At least one test per mandatory algorithm (Luhn, card parser, passbook parser).

---

## UI Overview

| Screen | Elements |
|--------|----------|
| **Home** | Gradient header, Card Scanner & Passbook Scanner entry tiles, on-device privacy note |
| **Card Scanner** | Image preview, Camera / Gallery buttons, masked card number, expiry, holder name, Luhn status banner, OCR debug expander |
| **Passbook Scanner** | Image preview, Camera / Gallery buttons, holder name, masked account number, IFSC, field completion banner, OCR debug expander |

**UI states:** loading overlay during OCR, info banner (no scan yet), success (valid Luhn / all fields), warning (partial data / invalid Luhn), error (OCR failed / no data).

---

## Evaluation Alignment

| Area | Weight | How this project addresses it |
|------|--------|-------------------------------|
| Parsing Logic | 40% | Manual `parseCard`, `parsePassbook`, `isValidCard`; scoring, OCR fixes, name/IFSC heuristics |
| Code Quality | 25% | Separated parsers, models, services, screens, widgets, shared `name_extractor` |
| OCR + Camera | 20% | ML Kit OCR + `image_picker` + permissions |
| Tests | 15% | 4 test files, 26+ unit tests covering all core algorithms |

---

## Interview Discussion Topics

### Handling noisy OCR data

- Digit context: O→0, I→1 when parsing card/account numbers
- Name context: 0→O, 1→I when line is alpha-dominant (not a card number line)
- Label-first extraction before heuristics
- Candidate scoring instead of taking the first match

### Parser design decisions

- **Separation of concerns:** OCR service returns raw string; parsers are pure functions (easy to unit test)
- **Shared name extractor** for card and passbook to avoid duplication
- **No parsing libraries:** Dart `RegExp` is standard library, not a third-party parser
- **Luhn as gate** for card number confidence, not as the only filter

### Improving accuracy in production

- Crop to card/passbook region before OCR
- Image preprocessing (contrast, sharpen, deskew)
- Confidence thresholds from ML Kit blocks
- Retry UX (“Rescan” with tips)
- User confirmation step before using extracted data

### Handling low-quality images

- Show which fields failed and why
- OCR debug mode for support
- Guidance text (lighting, hold steady, fill frame)

### Scaling for real-world usage

- Extract parsers into a pure Dart package
- Golden tests with saved OCR snapshots
- Analytics on parse failure patterns
- Optional on-device card edge detection (ML Kit / custom model)
- PCI-aware design: never log full PAN; mask in UI

---

## Note

AI-assisted tools may be used during development. You should understand the parsing flow, Luhn logic, and how candidates are scored — you may be asked to explain or modify this code in an interview.

---

## Assignment Checklist (Reviewer)

Use this table to verify the submission against the original brief.

### Platform & submission

| Requirement | Status | Notes |
|-------------|--------|-------|
| Flutter app | ✅ | `lib/`, `pubspec.yaml` |
| Android (mandatory) | ✅ | `android/`, camera permissions in manifest |
| iOS (optional) | ✅ | `ios/` present |
| GitHub + README | ⚠️ | README included; push repo and update clone URL |

### Features

| Requirement | Status | Implementation |
|-------------|--------|----------------|
| **Card:** camera scan | ✅ | `image_picker` + `ImagePickerHelper` |
| **Card:** card number | ✅ | `parseCard()` |
| **Card:** expiry date | ✅ | `12/25`, `12-25`, `VALID THRU`, `EXP` |
| **Card:** holder name | ✅ | `name_extractor.dart` |
| **Card:** masked number in UI | ✅ | `XXXX XXXX XXXX 1234` |
| **Passbook:** camera / upload | ✅ | Camera + Gallery |
| **Passbook:** account holder | ✅ | `parsePassbook()` + name extractor |
| **Passbook:** account number | ✅ | Label + scoring among multiple numbers |
| **Passbook:** IFSC | ✅ | `AAAA0XXXXXX` pattern |

### Constraints

| Requirement | Status |
|-------------|--------|
| OCR library allowed (ML Kit) | ✅ |
| No parsing libraries | ✅ |
| Manual parsing only | ✅ `lib/parsers/` |
| No backend | ✅ |
| Structured output (not raw OCR only) | ✅ |

### Mandatory algorithms

| Function | File | Status |
|----------|------|--------|
| `CardDetails parseCard(String rawText)` | `lib/parsers/card_parser.dart` | ✅ |
| `BankDetails parsePassbook(String rawText)` | `lib/parsers/passbook_parser.dart` | ✅ |
| `bool isValidCard(String cardNumber)` | `lib/parsers/luhn.dart` | ✅ |

### UI

| Requirement | Status |
|-------------|--------|
| Clean interface | ✅ |
| Image preview | ✅ |
| Extracted data display | ✅ |
| Error / warning / success states | ✅ |

### Tests (`flutter test`)

| Test file | Algorithm | Status |
|-----------|-----------|--------|
| `test/luhn_test.dart` | Luhn validation | ✅ |
| `test/card_parser_test.dart` | Card parser | ✅ |
| `test/passbook_parser_test.dart` | Passbook parser | ✅ |

**Last verified:** 26 tests passing.

### README sections

| Section | Status |
|---------|--------|
| Steps to run | ✅ |
| Libraries used | ✅ |
| Assumptions made | ✅ |
| What was skipped and why | ✅ |

### Explicitly not implemented (by design)

- Backend / cloud OCR
- Parsing libraries for field extraction
- Card type icon detection
- Scan history database
- Live camera frame overlay

---

## License

Submitted as a technical assignment sample project.
