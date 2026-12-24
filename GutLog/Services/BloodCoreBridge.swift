import Foundation
import GutLogCore

/// Thin Swift <-> Blood C ABI bridge backed by `GutLogCore.xcframework` (`gutcore` + `gutffi`).
/// All domain refinement validation (`Severity`, `BristolScale`), offline transcript polishing,
/// tag extraction, atomic JSON persistence, filtering, and Markdown export execute in Blood.
@MainActor
@Observable
final class BloodJournalStore {
    private(set) var entries: [JournalEntry] = []
    private(set) var totalCount: Int = 0
    private(set) var todayCount: Int = 0
    private(set) var engineVersion: String = "Blood 0.0.20"
    var preferences: AppPreferences = AppPreferences()
    var selectedFilter: EntryCategory? {
        didSet { refresh() }
    }

    private var handle: UInt64 = 0
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    init() {
        _ = blood_thread_enter()

        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dataDir = docs.appendingPathComponent("gutlog-data", isDirectory: true).path
        let bytes = Array(dataDir.utf8)

        self.handle = bytes.withUnsafeBufferPointer { ptr in
            gutlog_open(ptr.baseAddress, ptr.count)
        }
        refresh()
    }

    func refresh() {
        guard handle != 0 else { return }
        let filterBytes = Array((selectedFilter?.rawValue ?? "").utf8)
        let todayStart = Int64(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970)

        let raw = readBloodString { outPtr, outLen in
            filterBytes.withUnsafeBufferPointer { fPtr in
                gutlog_state_json(handle, fPtr.baseAddress, fPtr.count, todayStart, outPtr, outLen)
            }
        }

        guard let data = raw.data(using: .utf8),
              let snapshot = try? decoder.decode(JournalSnapshot.self, from: data) else {
            return
        }

        self.entries = snapshot.entries
        self.totalCount = snapshot.totalCount
        self.todayCount = snapshot.todayCount
        self.preferences = snapshot.preferences
        self.engineVersion = snapshot.engineVersion
    }

    func polishInBlood(transcript: String, category: EntryCategory) -> PolishedEntryResult {
        let catBytes = Array(category.rawValue.utf8)
        let txtBytes = Array(transcript.utf8)

        let raw = readBloodString { outPtr, outLen in
            catBytes.withUnsafeBufferPointer { cPtr in
                txtBytes.withUnsafeBufferPointer { tPtr in
                    gutlog_polish_transcript(
                        cPtr.baseAddress,
                        cPtr.count,
                        tPtr.baseAddress,
                        tPtr.count,
                        outPtr,
                        outLen
                    )
                }
            }
        }

        if let data = raw.data(using: .utf8),
           let decoded = try? decoder.decode(PolishedEntryResult.self, from: data) {
            return decoded
        }

        return PolishedEntryResult(
            polishedText: transcript.trimmingCharacters(in: .whitespacesAndNewlines),
            tags: [],
            severity: nil,
            bristolScale: nil,
            usedLocalLLM: false
        )
    }

    @discardableResult
    func addEntry(_ entry: JournalEntry) -> Bool {
        guard handle != 0, let data = try? encoder.encode(entry) else { return false }
        let ok = data.withUnsafeBytes { rawBuf in
            let ptr = rawBuf.bindMemory(to: UInt8.self).baseAddress
            return gutlog_add_entry(handle, ptr, data.count)
        }
        if ok { refresh() }
        return ok
    }

    @discardableResult
    func updateEntry(_ entry: JournalEntry) -> Bool {
        guard handle != 0, let data = try? encoder.encode(entry) else { return false }
        let ok = data.withUnsafeBytes { rawBuf in
            let ptr = rawBuf.bindMemory(to: UInt8.self).baseAddress
            return gutlog_update_entry(handle, ptr, data.count)
        }
        if ok { refresh() }
        return ok
    }

    @discardableResult
    func deleteEntry(id: String) -> Bool {
        guard handle != 0 else { return false }
        let bytes = Array(id.utf8)
        let ok = bytes.withUnsafeBufferPointer { ptr in
            gutlog_delete_entry(handle, ptr.baseAddress, ptr.count)
        }
        if ok { refresh() }
        return ok
    }

    func savePreferences(_ updated: AppPreferences) {
        self.preferences = updated
        guard handle != 0, let data = try? encoder.encode(updated) else { return }
        _ = data.withUnsafeBytes { rawBuf in
            let ptr = rawBuf.bindMemory(to: UInt8.self).baseAddress
            return gutlog_save_preferences(handle, ptr, data.count)
        }
    }

    func exportMarkdown() -> String {
        guard handle != 0 else { return "" }
        return readBloodString { outPtr, outLen in
            gutlog_export_markdown(handle, outPtr, outLen)
        }
    }

    /// Calls a Blood C ABI fill-buffer function, growing the buffer automatically if needed.
    private func readBloodString(_ call: (UnsafeMutablePointer<UInt8>?, Int) -> UInt64) -> String {
        var capacity = 16_384
        for _ in 0..<4 {
            var buffer = [UInt8](repeating: 0, count: capacity)
            let needed = Int(buffer.withUnsafeMutableBufferPointer { ptr in
                call(ptr.baseAddress, ptr.count)
            })
            if needed == 0 {
                return ""
            }
            if needed <= capacity {
                return String(decoding: buffer[0..<needed], as: UTF8.self)
            }
            capacity = needed + 256
        }
        return ""
    }
}
