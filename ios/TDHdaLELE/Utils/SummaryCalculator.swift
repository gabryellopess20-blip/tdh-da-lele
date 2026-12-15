import Foundation

enum SummaryCalculator {
    static func calculate(sessions: [ActivitySession]) -> [ActivitySummary] {
        guard !sessions.isEmpty else { return [] }

        let grouped = Dictionary(grouping: sessions, by: { $0.activityId })

        return grouped.compactMap { activityId, activitySessions -> ActivitySummary? in
            let sorted = activitySessions.sorted { lhs, rhs in
                if lhs.completedAtMillis != rhs.completedAtMillis {
                    return lhs.completedAtMillis > rhs.completedAtMillis
                }
                return lhs.id > rhs.id
            }
            guard let newest = sorted.first else { return nil }

            let count = Int64(sorted.count)
            let total = sorted.reduce(Int64(0)) { $0 + $1.durationMillis }
            let average = (total + (count / 2)) / count
            let minValue = sorted.map(\.durationMillis).min() ?? 0
            let maxValue = sorted.map(\.durationMillis).max() ?? 0

            return ActivitySummary(
                activityId: activityId,
                activityName: newest.activityName,
                sessionCount: sorted.count,
                averageMillis: average,
                totalMillis: total,
                minMillis: minValue,
                maxMillis: maxValue,
                lastCompletedAtMillis: newest.completedAtMillis,
                recentSessions: sorted
            )
        }
        .sorted { lhs, rhs in
            if lhs.averageMillis != rhs.averageMillis {
                return lhs.averageMillis > rhs.averageMillis
            }
            return lhs.activityName.localizedCaseInsensitiveCompare(rhs.activityName) == .orderedAscending
        }
    }
}
