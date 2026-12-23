import Foundation
import SwiftData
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

enum ParakeetModelChoice: String, CaseIterable, Identifiable, Sendable {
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

enum PolishStyle: String, CaseIterable, Identifiable, Sendable {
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

@Model
final class JournalEntry {
    var id: UUID
    var createdAt: Date
    var categoryRaw: String
    var polishedText: String
    var rawTranscript: String
    var tags: [String]
    var severity: Int?
    var bristolScale: Int?
    var audioDuration: TimeInterval
    var usedLocalLLM: Bool
    var asrModelName: String

    init(
        id: UUID = UUID(),
        createdAt: Date = .now,
        category: EntryCategory,
        polishedText: String,
        rawTranscript: String,
        tags: [String] = [],
        severity: Int? = nil,
        bristolScale: Int? = nil,
        audioDuration: TimeInterval = 0,
        usedLocalLLM: Bool = false,
        asrModelName: String = ParakeetModelChoice.redux.displayName
    ) {
        self.id = id
        self.createdAt = createdAt
        self.categoryRaw = category.rawValue
        self.polishedText = polishedText
        self.rawTranscript = rawTranscript
        self.tags = tags
        self.severity = severity
        self.bristolScale = bristolScale
        self.audioDuration = audioDuration
        self.usedLocalLLM = usedLocalLLM
        self.asrModelName = asrModelName
    }

    var category: EntryCategory {
        get { EntryCategory(rawValue: categoryRaw) ?? .meal }
        set { categoryRaw = newValue.rawValue }
    }
}

@MainActor
@Observable
final class AppPreferences {
    private enum Keys {
        static let parakeetModel = "gutlog.parakeetModel"
        static let enableLocalLLM = "gutlog.enableLocalLLM"
        static let polishStyle = "gutlog.polishStyle"
        static let autoSave = "gutlog.autoSave"
    }

    var selectedParakeetModel: ParakeetModelChoice {
        didSet { UserDefaults.standard.set(selectedParakeetModel.rawValue, forKey: Keys.parakeetModel) }
    }

    var enableLocalLLMPolish: Bool {
        didSet { UserDefaults.standard.set(enableLocalLLMPolish, forKey: Keys.enableLocalLLM) }
    }

    var polishStyle: PolishStyle {
        didSet { UserDefaults.standard.set(polishStyle.rawValue, forKey: Keys.polishStyle) }
    }

    var autoSaveAfterRecording: Bool {
        didSet { UserDefaults.standard.set(autoSaveAfterRecording, forKey: Keys.autoSave) }
    }

    init() {
        let defaults = UserDefaults.standard
        if let rawModel = defaults.string(forKey: Keys.parakeetModel),
           let parsed = ParakeetModelChoice(rawValue: rawModel) {
            self.selectedParakeetModel = parsed
        } else {
            self.selectedParakeetModel = .redux
        }

        if defaults.object(forKey: Keys.enableLocalLLM) != nil {
            self.enableLocalLLMPolish = defaults.bool(forKey: Keys.enableLocalLLM)
        } else {
            self.enableLocalLLMPolish = true
        }

        if let rawStyle = defaults.string(forKey: Keys.polishStyle),
           let parsed = PolishStyle(rawValue: rawStyle) {
            self.polishStyle = parsed
        } else {
            self.polishStyle = .conciseJournal
        }

        self.autoSaveAfterRecording = defaults.bool(forKey: Keys.autoSave)
    }
}
