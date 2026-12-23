import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

struct PolishedEntryResult: Sendable {
    let polishedText: String
    let tags: [String]
    let severity: Int?
    let bristolScale: Int?
    let usedLocalLLM: Bool
}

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
                    return .unavailable(reason: "Device not eligible for Apple Intelligence — using fast local cleanup.")
                case .appleIntelligenceNotEnabled:
                    return .unavailable(reason: "Enable Apple Intelligence in iOS Settings for on-device LLM rewording.")
                case .modelNotReady:
                    return .unavailable(reason: "Apple on-device model is downloading in iOS Settings.")
                @unknown default:
                    return .unavailable(reason: "On-device LLM unavailable — using fast local cleanup.")
                }
            }
        }
        #endif
        return .unavailable(reason: "Requires iOS 26+ with Apple Intelligence — using fast local cleanup.")
    }

    func polish(
        transcript: String,
        category: EntryCategory,
        style: PolishStyle,
        allowLocalLLM: Bool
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
                    // Fall back cleanly if the local model session fails or refuses.
                }
            }
            #endif
        }

        return ruleBasedPolish(transcript: trimmed, category: category)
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

    // Deterministic offline cleanup when Apple Intelligence is unavailable or toggled off.
    func ruleBasedPolish(transcript: String, category: EntryCategory) -> PolishedEntryResult {
        var text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip common spoken filler words at word boundaries.
        let fillerPatterns = [
            #"(?i)\b(um+|uh+|er+|ah+)\b[,\s]*"#,
            #"(?i)\b(you know|i mean|sort of|kind of)\b[,\s]*"#,
            #"(?i)^(so|well|okay|ok|basically|actually)[,\s]+"#
        ]
        for pattern in fillerPatterns {
            text = text.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
        }

        // Collapse whitespace and clean stray punctuation spacing.
        text = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\s+([,.;!?])"#, with: "$1", options: .regularExpression)
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if let first = text.first {
            text = first.uppercased() + text.dropFirst()
        }
        if let last = text.last, ![".", "!", "?"].contains(last) {
            text.append(".")
        }

        let lower = text.lowercased()
        var bristol: Int?
        var severity: Int?
        var tags: [String] = []

        if category == .bowelMovement {
            bristol = extractBristolScale(from: lower)
            if let b = bristol {
                tags.append("bristol \(b)")
            }
            let bowelKeywords = ["normal", "loose", "watery", "hard", "constipated", "urgent", "comfortable", "straining", "incomplete"]
            for keyword in bowelKeywords where lower.contains(keyword) {
                tags.append(keyword)
            }
        } else if category == .symptom {
            severity = extractSeverity(from: lower)
            let symptomKeywords = ["bloating", "bloated", "cramps", "cramping", "nausea", "reflux", "heartburn", "gas", "gassy", "fatigue", "tired", "good", "fine", "settled", "pain", "ache"]
            for keyword in symptomKeywords where lower.contains(keyword) {
                tags.append(keyword)
            }
        } else if category == .meal {
            let mealKeywords = ["coffee", "tea", "water", "dairy", "milk", "cheese", "salad", "chicken", "fish", "eggs", "oats", "oatmeal", "bread", "pasta", "rice", "fruit", "yogurt", "spicy", "fried", "alcohol"]
            for keyword in mealKeywords where lower.contains(keyword) {
                tags.append(keyword)
            }
        }

        return PolishedEntryResult(
            polishedText: text,
            tags: Array(NSOrderedSet(array: tags).compactMap { $0 as? String }.prefix(4)),
            severity: severity,
            bristolScale: bristol,
            usedLocalLLM: false
        )
    }

    private func extractBristolScale(from lower: String) -> Int? {
        let patterns = [
            #"bristol\s*(?:type\s*|scale\s*)?([1-7])"#,
            #"type\s*([1-7])"#
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
               let range = Range(match.range(at: 1), in: lower),
               let value = Int(lower[range]) {
                return value
            }
        }
        return nil
    }

    private func extractSeverity(from lower: String) -> Int? {
        if lower.contains("severe") || lower.contains("terrible") || lower.contains("intense") {
            return 5
        }
        if lower.contains("bad") || lower.contains("strong") || lower.contains("pretty uncomfortable") {
            return 4
        }
        if lower.contains("moderate") || lower.contains("noticeable") {
            return 3
        }
        if lower.contains("mild") || lower.contains("slight") || lower.contains("little bit") {
            return 2
        }
        if lower.contains("great") || lower.contains("no symptoms") || lower.contains("totally fine") {
            return 1
        }
        return nil
    }
}
