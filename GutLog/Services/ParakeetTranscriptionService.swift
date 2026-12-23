import FluidAudioASR
import Foundation

struct TranscriptionOutput: Sendable {
    let text: String
    let confidence: Float
    let duration: TimeInterval
    let modelName: String
}

enum ParakeetModelState: Equatable, Sendable {
    case idle
    case cachedOnDisk(ParakeetModelChoice)
    case downloading(ParakeetModelChoice, progress: Double)
    case loading(ParakeetModelChoice)
    case ready(ParakeetModelChoice)
    case failed(String)

    var statusPillText: String {
        switch self {
        case .idle:
            return "Parakeet"
        case .cachedOnDisk:
            return "Parakeet Cached"
        case .downloading(_, let progress):
            return "Downloading \(Int(progress * 100))%"
        case .loading:
            return "Loading Parakeet…"
        case .ready(let choice):
            return "Parakeet \(choice.shortBadge)"
        case .failed:
            return "Model Error"
        }
    }

    var isReady: Bool {
        if case .ready = self { return true }
        return false
    }
}

enum ParakeetTranscriptionError: LocalizedError {
    case emptyTranscript
    case modelNotLoaded

    var errorDescription: String? {
        switch self {
        case .emptyTranscript:
            return "No speech was detected in the recording. Try speaking a bit closer to the microphone."
        case .modelNotLoaded:
            return "Parakeet model could not be loaded."
        }
    }
}

extension ParakeetModelChoice {
    var fluidAudioVersion: AsrModelVersion {
        switch self {
        case .redux: .redux
        case .v2: .v2
        case .v3: .v3
        case .bark3Clean: .bark3Clean
        }
    }
}

@MainActor
@Observable
final class ParakeetTranscriptionService {
    private(set) var state: ParakeetModelState = .idle

    private var asrManager: AsrManager?
    private var loadedChoice: ParakeetModelChoice?
    private var activeLoadTask: Task<AsrManager, Error>?

    func refreshCacheStatus(for choice: ParakeetModelChoice) {
        if loadedChoice == choice, asrManager != nil {
            state = .ready(choice)
            return
        }
        if isCached(choice) {
            state = .cachedOnDisk(choice)
        } else {
            state = .idle
        }
    }

    func isCached(_ choice: ParakeetModelChoice) -> Bool {
        let version = choice.fluidAudioVersion
        let cacheDir = AsrModels.defaultCacheDirectory(for: version)
        return AsrModels.modelsExist(at: cacheDir, version: version)
    }

    func preloadIfCached(_ choice: ParakeetModelChoice) async {
        guard isCached(choice) else {
            state = .idle
            return
        }
        do {
            _ = try await ensureLoaded(choice)
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func prepareModel(_ choice: ParakeetModelChoice) async throws {
        _ = try await ensureLoaded(choice)
    }

    func transcribe(audioURL: URL, modelChoice: ParakeetModelChoice) async throws -> TranscriptionOutput {
        let manager = try await ensureLoaded(modelChoice)
        let decoderLayers = await manager.decoderLayerCount
        var decoderState = TdtDecoderState.make(decoderLayers: decoderLayers)
        let result = try await manager.transcribe(audioURL, decoderState: &decoderState)

        let cleaned = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            throw ParakeetTranscriptionError.emptyTranscript
        }

        return TranscriptionOutput(
            text: cleaned,
            confidence: result.confidence,
            duration: result.duration,
            modelName: modelChoice.displayName
        )
    }

    func clearCache(for choice: ParakeetModelChoice) async throws {
        if loadedChoice == choice {
            if let existing = asrManager {
                await existing.cleanup()
            }
            asrManager = nil
            loadedChoice = nil
        }

        let cacheDir = AsrModels.defaultCacheDirectory(for: choice.fluidAudioVersion)
        if FileManager.default.fileExists(atPath: cacheDir.path) {
            try FileManager.default.removeItem(at: cacheDir)
        }
        state = .idle
    }

    private func ensureLoaded(_ choice: ParakeetModelChoice) async throws -> AsrManager {
        if loadedChoice == choice, let existing = asrManager {
            state = .ready(choice)
            return existing
        }

        if let existingTask = activeLoadTask {
            return try await existingTask.value
        }

        let version = choice.fluidAudioVersion
        let alreadyCached = isCached(choice)
        state = alreadyCached ? .loading(choice) : .downloading(choice, progress: 0)

        let onProgress: @Sendable (DownloadProgress) -> Void = { [weak self] progress in
            let fraction = progress.fractionCompleted
            Task { @MainActor [weak self] in
                guard let self else { return }
                if fraction >= 0.99 {
                    self.state = .loading(choice)
                } else {
                    self.state = .downloading(choice, progress: fraction)
                }
            }
        }

        let onLoading: @Sendable () -> Void = { [weak self] in
            Task { @MainActor [weak self] in
                self?.state = .loading(choice)
            }
        }

        let task = Task<AsrManager, Error> {
            let models = try await AsrModels.downloadAndLoad(
                version: version,
                progressHandler: onProgress
            )
            onLoading()

            let manager = AsrManager(config: .default)
            try await manager.loadModels(models)
            return manager
        }

        activeLoadTask = task
        do {
            let manager = try await task.value
            if loadedChoice != choice, let previous = asrManager {
                await previous.cleanup()
            }
            self.asrManager = manager
            self.loadedChoice = choice
            self.activeLoadTask = nil
            self.state = .ready(choice)
            return manager
        } catch {
            self.activeLoadTask = nil
            self.state = .failed(error.localizedDescription)
            throw error
        }
    }
}
