# GutLog

A minimal, privacy-first iOS voice journal for tracking **meals**, **digestive symptoms**, and **bowel movements** — transcribed on-device with **NVIDIA Parakeet** and polished locally on your iPhone.

## Core Flow

Open the app and tap one of three cards:
1. **What I Ate** — meals, snacks, and drinks
2. **How I Felt** — digestive symptoms, comfort, energy, and optional severity (1–5)
3. **Bowel Movement** — timing, comfort, and optional Bristol Stool Scale (1–7)

Tapping any card immediately starts recording. When you tap **Done Speaking**:
1. **On-Device Parakeet ASR** ([FluidAudio](https://github.com/FluidInference/FluidAudio)) transcribes your recording locally on the Apple Neural Engine using CoreML.
2. **On-Device LLM Rewording** (Apple's native `FoundationModels` framework on iOS 26+ with Apple Intelligence) cleans up filler words, rewords your spoken note neatly without inventing facts, and extracts short tags + optional severity or Bristol type. On devices without Apple Intelligence, GutLog falls back to fast offline cleanup.
3. **Review & Save** (or toggle **Auto-Save After Speaking** in Settings) saves the entry to local SwiftData storage and immediately deletes the temporary audio recording.

## Features

- **One-tap voice logging** with live audio waveform metering and a keyboard fallback when you're in a quiet place.
- **Multiple Parakeet CoreML models** selectable in Settings:
  - **Parakeet Redux** (~220 MB, default — fast and lightweight for iPhone)
  - **Parakeet v2** (English-focused, high recall)
  - **Parakeet v3** (25 European languages)
  - **Parakeet Bark 3 Clean** (English dictation model that naturally trims filler words)
- **Local LLM Polish** with two writing styles (*Concise Journal* and *Natural Sentence*) plus an expandable view of the original verbatim Parakeet transcript.
- **Minimal Timeline** grouped by day with category filters, tap-to-edit detail view, and **Markdown export** via the iOS Share Sheet.
- **100% Private**: Audio recordings, speech transcription, local LLM polishing, and SwiftData logs stay on your iPhone.

## Requirements

- **Xcode 26+** (built and verified with Xcode 27 / iOS SDK)
- **iOS 18.0+** deployment target
  - Parakeet CoreML ASR via `FluidAudio` runs on iOS 18+
  - Apple's built-in `FoundationModels` on-device LLM automatically activates on iOS 26+ devices with Apple Intelligence enabled

## Getting Started

1. Clone this repository:
   ```bash
   git clone https://github.com/jearthman/GutLog.git
   cd GutLog
   ```
2. Open `GutLog.xcodeproj` in Xcode.
3. Select your Signing Team under **GutLog target → Signing & Capabilities** to run on a physical iPhone.
4. Build and run (`⌘R`). On your first voice entry (or in **Settings → Parakeet Speech Recognition**), the selected Parakeet CoreML model will download once and cache locally on device.

## Project Structure

```text
GutLog/
├── GutLogApp.swift                         # App entry point & SwiftData container
├── Models/
│   └── JournalEntry.swift                  # SwiftData model, categories, preferences
├── Services/
│   ├── AudioRecorderService.swift          # 16 kHz mono WAV recorder + live metering
│   ├── ParakeetTranscriptionService.swift  # FluidAudio CoreML Parakeet wrapper
│   ├── LocalEntryPolisher.swift            # Apple FoundationModels LLM + offline fallback
│   └── JournalExporter.swift               # Markdown journal exporter
├── Views/
│   ├── ContentView.swift                   # Three-card voice launcher + daily timeline
│   ├── VoiceCaptureSheet.swift             # Recording, Parakeet processing, review sheet
│   ├── EntryDetailSheet.swift              # Edit entry, tags, severity/Bristol, raw transcript
│   └── SettingsSheet.swift                 # Parakeet model manager, LLM settings, export
└── Resources/
    └── Assets.xcassets
Packages/
└── FluidAudioASR/                          # Lightweight SPM wrapper enabling ASR-only FluidAudio traits
```

## License

MIT
