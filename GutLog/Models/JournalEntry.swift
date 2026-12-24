import Foundation
import SwiftUI

enum EntryCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case meal
    case symptom
    case bowelMovement

    var id: String { rawValue }

    var title: String {
        switch self {
        case .meal: "What I Ate"
        case .symptom: "How I Felt"
        case .bowelMovement: "Bowel Movement"
        }
    }

    var shortTitle: String {
        switch self {
        case .meal: "Meal"
        case .symptom: "Symptom"
        case .bowelMovement: "Bowel"
        }
    }

    var subtitle: String {
        switch self {
        case .meal: "Meals, snacks & drinks"
        case .symptom: "Bloating, cramps & comfort"
        case .bowelMovement: "Timing, comfort & Bristol type"
        }
    }

    var recordingPrompt: String {
        switch self {
        case .meal: "Speak naturally about what you ate or drank."
        case .symptom: "Describe how your stomach or digestion feels."
        case .bowelMovement: "Note consistency, comfort, urgency, or Bristol type."
        }
    }

    var systemImage: String {
        switch self {
        case .meal: "fork.knife"
        case .symptom: "waveform.path.ecg"
        case .bowelMovement: "drop.circle"
        }
    }

    var accentColor: Color {
        switch self {
        case .meal: Color(red: 0.78, green: 0.42, blue: 0.22)
        case .symptom: Color(red: 0.22, green: 0.51, blue: 0.45)
        case .bowelMovement: Color(red: 0.44, green: 0.39, blue: 0.58)
        }
    }

    var softBackground: Color {
        accentColor.opacity(0.11)
    }
}

enum ParakeetModelChoice: String, CaseIterable, Codable, Identifiable, Sendable {
    case redux
    case v2
    case v3
    case bark3Clean

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .redux: "Parakeet Redux"
        case .v2: "Parakeet v2 (English)"
        case .v3: "Parakeet v3 (Multilingual)"
        case .bark3Clean: "Parakeet Bark 3 Clean"
        }
    }

    var summary: String {
        switch self {
        case .redux: "Compact ~220 MB CoreML model — fast & lightweight for iPhone."
        case .v2: "High-recall English model (~480 MB) with strong vocabulary accuracy."
        case .v3: "Supports 25 European languages (~480 MB)."
        case .bark3Clean: "English dictation model that naturally trims filler words."
        }
    }

    var shortBadge: String {
        switch self {
        case .redux: "Redux"
        case .v2: "v2 EN"
        case .v3: "v3 Multi"
        case .bark3Clean: "Bark Clean"
        }
    }
}

enum PolishStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case conciseJournal
    case naturalNote

    var id: String { rawValue }

    var title: String {
        switch self {
        case .conciseJournal: "Concise Journal"
        case .naturalNote: "Natural Sentence"
        }
    }

    var description: String {
        switch self {
        case .conciseJournal: "Clean, scannable note (e.g., \"Oatmeal with blueberries and black coffee.\")"
        case .naturalNote: "Polished first-person note (e.g., \"I had oatmeal with blueberries and black coffee.\")"
        }
    }
}

/// Thin Swift view DTO decoded directly from Blood `gutcore.JournalEntry`.
struct JournalEntry: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var createdAt: Int64
    var category: EntryCategory
    var polishedText: String
    var rawTranscript: String
    var tags: [String]
    var severity: Int?
    var bristolScale: Int?
    var audioDuration: Double
    var usedLocalLLM: Bool
    var asrModelName: String

    var createdDate: Date {
        get { Date(timeIntervalSince1970: TimeInterval(createdAt)) }
        set { createdAt = Int64(newValue.timeIntervalSince1970.rounded()) }
    }
}

/// Persisted preferences owned by Blood `gutcore.AppPreferences`.
struct AppPreferences: Codable, Equatable, Sendable {
    var selectedParakeetModel: ParakeetModelChoice = .redux
    var enableLocalLLMPolish: Bool = true
    var polishStyle: PolishStyle = .conciseJournal
    var autoSaveAfterRecording: Bool = false
}

/// Snapshot decoded directly from Blood `gutcore.JournalSnapshot`.
struct JournalSnapshot: Codable, Equatable, Sendable {
    var entries: [JournalEntry]
    var totalCount: Int
    var todayCount: Int
    var preferences: AppPreferences
    var engineVersion: String
}

/// Polished draft decoded from Blood `gutcore.PolishedDraft` or Apple Intelligence.
struct PolishedEntryResult: Codable, Equatable, Sendable {
    let polishedText: String
    let tags: [String]
    let severity: Int?
    let bristolScale: Int?
    let usedLocalLLM: Bool
}
