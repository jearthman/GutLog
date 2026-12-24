import AVFoundation
import Foundation

enum AudioRecorderError: LocalizedError {
    case permissionDenied
    case failedToStart(String)
    case noRecordingInProgress

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Microphone access is required to record voice logs. You can enable it in Settings or type your entry instead."
        case .failedToStart(let reason):
            return "Could not start audio recording: \(reason)"
        case .noRecordingInProgress:
            return "No active recording found."
        }
    }
}

struct RecordedAudio: Sendable {
    let url: URL
    let duration: TimeInterval
}

@MainActor
@Observable
final class AudioRecorderService: NSObject {
    private(set) var isRecording = false
    private(set) var elapsedTime: TimeInterval = 0
    private(set) var audioLevel: Float = 0
    private(set) var levelHistory: [Float] = Array(repeating: 0.08, count: 36)

    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var meterTask: Task<Void, Never>?
    private var startDate: Date?

    func requestPermission() async -> Bool {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            return true
        case .denied:
            return false
        case .undetermined:
            return await AVAudioApplication.requestRecordPermission()
        @unknown default:
            return false
        }
    }

    func startRecording() async throws {
        guard await requestPermission() else {
            throw AudioRecorderError.permissionDenied
        }

        stopMetering()

        do {
            try await Self.activateAudioSession()
        } catch {
            throw AudioRecorderError.failedToStart(error.localizedDescription)
        }

        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("gutlog-\(UUID().uuidString).wav")

        // 16 kHz mono 16-bit PCM WAV matches Parakeet's native input format cleanly.
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16_000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        do {
            let newRecorder = try AVAudioRecorder(url: fileURL, settings: settings)
            newRecorder.isMeteringEnabled = true
            guard newRecorder.prepareToRecord(), newRecorder.record() else {
                throw AudioRecorderError.failedToStart("AVAudioRecorder failed to start.")
            }

            self.recorder = newRecorder
            self.recordingURL = fileURL
            self.startDate = Date()
            self.elapsedTime = 0
            self.audioLevel = 0
            self.levelHistory = Array(repeating: 0.08, count: 36)
            self.isRecording = true

            startMetering()
        } catch {
            Self.deactivateAudioSessionInBackground()
            if let recorderError = error as? AudioRecorderError {
                throw recorderError
            }
            throw AudioRecorderError.failedToStart(error.localizedDescription)
        }
    }

    func stopRecording() throws -> RecordedAudio {
        guard let recorder, let url = recordingURL else {
            throw AudioRecorderError.noRecordingInProgress
        }

        let duration = max(recorder.currentTime, Date().timeIntervalSince(startDate ?? Date()))
        recorder.stop()
        stopMetering()

        self.recorder = nil
        self.recordingURL = nil
        self.isRecording = false
        self.audioLevel = 0

        Self.deactivateAudioSessionInBackground()

        return RecordedAudio(url: url, duration: duration)
    }

    func cancelRecording() {
        recorder?.stop()
        stopMetering()

        if let url = recordingURL {
            try? FileManager.default.removeItem(at: url)
        }

        recorder = nil
        recordingURL = nil
        isRecording = false
        elapsedTime = 0
        audioLevel = 0
        levelHistory = Array(repeating: 0.08, count: 36)

        Self.deactivateAudioSessionInBackground()
    }

    nonisolated private static func activateAudioSession() async throws {
        try await Task.detached(priority: .userInitiated) {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: .spokenAudio,
                options: [.defaultToSpeaker, .allowBluetoothHFP]
            )
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        }.value
    }

    nonisolated private static func deactivateAudioSessionInBackground() {
        Task.detached(priority: .utility) {
            try? AVAudioSession.sharedInstance().setActive(
                false,
                options: .notifyOthersOnDeactivation
            )
        }
    }

    private func startMetering() {
        meterTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, let recorder = self.recorder, self.isRecording else { break }
                recorder.updateMeters()
                let power = recorder.averagePower(forChannel: 0) // -160 dB to 0 dB
                let normalized = Self.normalize(decibels: power)
                self.audioLevel = normalized
                self.elapsedTime = Date().timeIntervalSince(self.startDate ?? Date())

                var history = self.levelHistory
                history.removeFirst()
                history.append(max(0.08, normalized))
                self.levelHistory = history

                try? await Task.sleep(for: .milliseconds(55))
            }
        }
    }

    private func stopMetering() {
        meterTask?.cancel()
        meterTask = nil
    }

    private static func normalize(decibels: Float) -> Float {
        guard decibels.isFinite else { return 0 }
        let floor: Float = -55
        if decibels <= floor { return 0 }
        if decibels >= 0 { return 1 }
        let linear = (decibels - floor) / abs(floor)
        return pow(linear, 1.35)
    }
}
