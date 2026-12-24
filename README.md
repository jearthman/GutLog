# GutLog

A minimal, privacy-first iOS voice journal for tracking **meals**, **digestive symptoms**, and **bowel movements** — powered by a **Blood** (`0.0.20`) native core, on-device **NVIDIA Parakeet** speech recognition, and Apple's on-device LLM.

## Architecture (Blood Core + Thin iOS Shell)

GutLog uses a two-package **Blood** workspace (`workspace.blood`) compiled into a dual-slice native iOS `XCFramework` (`Generated/GutLogCore.xcframework`, containing `ios-arm64` and `ios-sim-arm64` static libraries + Clang modulemap), paired with a thin SwiftUI/Apple-OS shell strictly for microphone capture, CoreML Parakeet ASR, and Apple Intelligence:

| Layer | Language | Responsibilities |
| --- | --- | --- |
| `blood/core` (`gutcore`) | **Blood 0.0.20** | Refinement types (`Severity` 1..=5, `BristolScale` 1..=7), pure transcript polisher/filler stripper, Bristol & severity parsers, tag normalizer, typed persistence service (`JournalStore.File` atomic JSON / `JournalStore.Memory` for zero-I/O tests), filtering, sorting, and Markdown exporter |
| `blood/ffi` (`gutffi`) | **Blood 0.0.20** | `@export` C ABI session API (`gutlog_open`, `gutlog_state_json`, `gutlog_polish_transcript`, `gutlog_add_entry`, `gutlog_update_entry`, `gutlog_delete_entry`, `gutlog_save_preferences`, `gutlog_export_markdown`) compiled to `Generated/GutLogCore.xcframework` |
| `GutLog/` | **Swift / SwiftUI** | Thin hardware & Apple-framework adapter: `BloodJournalStore` (`import GutLogCore`), `AVAudioRecorder` 16 kHz WAV capture, `FluidAudio` Parakeet CoreML ASR on Apple Neural Engine, optional Apple `FoundationModels` LLM rewording (iOS 26+), and minimal SwiftUI views |

### Blood Highlights
- **Refinement types (`blood/core/types.blood`):**
  - `pub type Severity = u8 where self >= 1 && self <= 5`
  - `pub type BristolScale = u8 where self >= 1 && self <= 7`
- **Typed effects & zero-I/O testing (`blood/core/store.blood`):**
  - Transcript polishing, metadata extraction, filtering, and Markdown export declare zero side effects (`needs {}`).
  - Persistence is abstracted behind `pub shareable service JournalStore` with `JournalStore.File` (atomic writes via `std.sys.Fs.write_atomic`) and `JournalStore.Memory` for fast deterministic tests.

## Core Flow

Open the app and tap one of three cards:
1. **What I Ate** — meals, snacks, and drinks
2. **How I Felt** — digestive symptoms, comfort, and optional severity (1–5)
3. **Bowel Movement** — timing, comfort, and optional Bristol Stool Scale (1–7)

Tapping any card starts recording immediately. When you tap **Done Speaking**:
1. **Parakeet ASR** ([FluidAudio](https://github.com/FluidInference/FluidAudio)) transcribes locally on the Apple Neural Engine.
2. **Local Polish** uses Apple's built-in `FoundationModels` LLM on iOS 26+ (when enabled and available) and falls back to **Blood's pure `gutcore.polish_transcript`** engine otherwise.
3. **Blood Atomic Persistence** validates all refinement types and writes your journal to `Documents/gutlog-data/entries.json` while deleting the temporary audio clip immediately.

## Building & Verifying

### 1. Check, lint, and test the Blood workspace
Requires [Blood 0.0.20](https://github.com/anomalyco/blood) (`~/.blood/bin/blood`):
```sh
./scripts/verify.sh
```

### 2. Rebuild `Generated/GutLogCore.xcframework` (`ios-sim-arm64` + `ios-arm64`)
```sh
./scripts/build-ios-blood.sh --release
```

### 3. Build & Run in Xcode
1. Open `GutLog.xcodeproj` in Xcode (Xcode 26+ / iOS 18.0+ deployment target).
2. Select your Apple Development Team under **GutLog target → Signing & Capabilities**.
3. Press `⌘R` to run on Simulator or your iPhone.

## Project Structure

```text
GutLog/
├── workspace.blood                         # Blood 0.0.20 workspace manifest
├── blood/
│   ├── core/                               # Pure Blood domain, polisher, JournalStore, tests
│   └── ffi/                                # Blood C ABI staticlib exports & FFI tests
├── Generated/
│   └── GutLogCore.xcframework/             # Dual-slice (ios-arm64 + ios-sim-arm64) Blood library
├── Packages/
│   └── FluidAudioASR/                      # ASR-only FluidAudio SwiftPM wrapper
├── GutLog/
│   ├── GutLogApp.swift                     # App entry point
│   ├── Models/JournalEntry.swift           # Thin Swift DTOs decoded from Blood JSON
│   ├── Services/
│   │   ├── BloodCoreBridge.swift           # Swift <-> Blood C ABI bridge (`import GutLogCore`)
│   │   ├── AudioRecorderService.swift      # 16 kHz mono WAV recorder + live metering
│   │   ├── ParakeetTranscriptionService.swift # FluidAudio CoreML Parakeet wrapper
│   │   └── LocalEntryPolisher.swift        # Apple FoundationModels adapter + Blood fallback
│   └── Views/                              # Minimal SwiftUI views
└── scripts/
    ├── verify.sh                           # blood check + blood lint + blood test
    └── build-ios-blood.sh                  # Cross-compile Blood to iOS XCFramework
```

## License

MIT
