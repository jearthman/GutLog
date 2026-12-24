import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

enum LocalLLMAvailability: Sendable {
    case available
    case unavailable(reason: String)

    var isAvailable: Bool {
        if case .available = self { return true }
        return false
    }

    var statusLabel: String {
        switch self {
        case .available:
            return "Apple On-Device LLM Ready"
        case .unavailable(let reason):
            return reason
        }
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
private struct GeneratedJournalPolish {
    @Guide(description: "Clean, nicely reworded journal entry that preserves every factual detail from the transcript without adding or inventing anything.")
    var polishedText: String

    @Guide(description: "Up to 4 short lowercase tags for foods, drinks, symptoms, or stool characteristics explicitly mentioned.")
    var tags: [String]

    @Guide(description: "For symptom logs only: severity from 1 (mild) to 5 (severe) if intensity was stated or clearly implied, otherwise nil.")
    var severity: Int?

    @Guide(description: "For bowel movement logs only: Bristol Stool Scale number 1 to 7 if consistency or type was mentioned, otherwise nil.")
    var bristolScale: Int?
}
#endif

/// Thin Apple Intelligence adapter; delegates all offline polishing, filler stripping,
/// tag extraction, and refinement checks to Blood (`BloodJournalStore.polishInBlood`).
struct LocalEntryPolisher: Sendable {

    func checkAvailability() -> LocalLLMAvailability {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return .available
            case .unavailable(let reason):
                switch reason {
                case .deviceNotEligible:
                    return .unavailable(reason: "Device not eligible for Apple Intelligence — using Blood core cleanup.")
                case .appleIntelligenceNotEnabled:
                    return .unavailable(reason: "Enable Apple Intelligence in iOS Settings for on-device LLM rewording.")
                case .modelNotReady:
                    return .unavailable(reason: "Apple on-device model is downloading in iOS Settings.")
                @unknown default:
                    return .unavailable(reason: "On-device LLM unavailable — using Blood core cleanup.")
                }
            }
        }
        #endif
        return .unavailable(reason: "Requires iOS 26+ with Apple Intelligence — using Blood core cleanup.")
    }

    @MainActor
    func polish(
        transcript: String,
        category: EntryCategory,
        style: PolishStyle,
        allowLocalLLM: Bool,
        bloodStore: BloodJournalStore
    ) async -> PolishedEntryResult {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return PolishedEntryResult(
                polishedText: "",
                tags: [],
                severity: nil,
                bristolScale: nil,
                usedLocalLLM: false
            )
        }

        if allowLocalLLM {
            #if canImport(FoundationModels)
            if #available(iOS 26.0, *),
               case .available = SystemLanguageModel.default.availability {
                do {
                    return try await polishWithFoundationModels(
                        transcript: trimmed,
                        category: category,
                        style: style
                    )
                } catch {
                    // Fall back cleanly to Blood's pure polisher.
                }
            }
            #endif
        }

        return bloodStore.polishInBlood(transcript: trimmed, category: category)
    }

    #if canImport(FoundationModels)
    @available(iOS 26.0, *)
    private func polishWithFoundationModels(
        transcript: String,
        category: EntryCategory,
        style: PolishStyle
    ) async throws -> PolishedEntryResult {
        let styleInstruction: String = switch style {
        case .conciseJournal:
            "Write a clean, concise journal note (1-2 short sentences or a crisp summary phrase). Avoid fluff."
        case .naturalNote:
            "Write a natural, well-phrased first-person journal sentence (1-2 sentences)."
        }

        let categoryGuidance: String = switch category {
        case .meal:
            "This is a meal/drink log. Keep every food, beverage, ingredient, and portion mentioned. Leave severity and bristolScale nil."
        case .symptom:
            "This is a digestive symptom or feeling log. Keep timing, location, and intensity accurately. Only set severity (1-5) if stated or clearly implied. Leave bristolScale nil."
        case .bowelMovement:
            "This is a bowel movement log. Keep factual, calm, clinical-yet-readable wording. Only set bristolScale (1-7) if consistency or Bristol type is mentioned. Leave severity nil."
        }

        let instructions = """
        You polish spoken health journal transcripts into neat, minimal entries.
        Rules:
        - Remove filler words (um, uh, like, you know), false starts, and transcription stutters.
        - Fix capitalization and punctuation cleanly.
        - NEVER invent foods, symptoms, medications, times, or numbers not present in the transcript.
        - \(styleInstruction)
        - \(categoryGuidance)
        """

        let session = LanguageModelSession(instructions: instructions)
        let prompt = "Category: \(category.title)\nSpoken transcript: \"\(transcript)\""

        let response = try await session.respond(
            to: prompt,
            generating: GeneratedJournalPolish.self
        )
        let draft = response.content

        let cleanText = draft.polishedText.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedTags = Array(
            Set(
                draft.tags
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .filter { !$0.isEmpty && $0.count <= 24 }
            )
        ).sorted().prefix(4)

        let clampedSeverity: Int? = if category == .symptom, let s = draft.severity, (1...5).contains(s) {
            s
        } else {
            nil
        }

        let clampedBristol: Int? = if category == .bowelMovement, let b = draft.bristolScale, (1...7).contains(b) {
            b
        } else {
            nil
        }

        return PolishedEntryResult(
            polishedText: cleanText.isEmpty ? transcript : cleanText,
            tags: Array(normalizedTags),
            severity: clampedSeverity,
            bristolScale: clampedBristol,
            usedLocalLLM: true
        )
    }
    #endif
}
