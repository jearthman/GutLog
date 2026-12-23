import Foundation

enum JournalExporter {
    static func markdown(for entries: [JournalEntry]) -> String {
        let sorted = entries.sorted { $0.createdAt > $1.createdAt }
        let dayFormatter = DateFormatter()
        dayFormatter.dateStyle = .full
        dayFormatter.timeStyle = .none

        let timeFormatter = DateFormatter()
        timeFormatter.dateStyle = .none
        timeFormatter.timeStyle = .short

        var lines: [String] = [
            "# GutLog Journal Export",
            "_Exported \(Date().formatted(date: .abbreviated, time: .shortened))_",
            ""
        ]

        var currentDay = ""
        for entry in sorted {
            let day = dayFormatter.string(from: entry.createdAt)
            if day != currentDay {
                currentDay = day
                lines.append("## \(day)")
                lines.append("")
            }

            let time = timeFormatter.string(from: entry.createdAt)
            var badges: [String] = []
            if let bristol = entry.bristolScale {
                badges.append("Bristol \(bristol)")
            }
            if let severity = entry.severity {
                badges.append("Severity \(severity)/5")
            }
            if !entry.tags.isEmpty {
                badges.append(entry.tags.map { "#\($0)" }.joined(separator: " "))
            }
            let badgeSuffix = badges.isEmpty ? "" : " _(\(badges.joined(separator: " · ")))_"

            lines.append("- **\(time) · \(entry.category.shortTitle)**: \(entry.polishedText)\(badgeSuffix)")
        }

        return lines.joined(separator: "\n")
    }
}
