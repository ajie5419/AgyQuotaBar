import Foundation

// MARK: - On-Disk JSON Schema (~/.cache/agy-quota/accounts.json)

struct QuotaStoreFile: Codable {
    var activeEmail: String?
    var updatedAt: String?
    var accounts: [String: AccountSnapshot]

    enum CodingKeys: String, CodingKey {
        case activeEmail = "active_email"
        case updatedAt = "updated_at"
        case accounts
    }
}

struct AccountSnapshot: Codable, Identifiable, Equatable {
    var id: String { email }
    let email: String
    let planTier: String?
    let modelDisplayName: String?
    let quota: [String: QuotaBucketRaw]
    let updatedAt: String?

    enum CodingKeys: String, CodingKey {
        case email
        case planTier = "plan_tier"
        case modelDisplayName = "model_display_name"
        case quota
        case updatedAt = "updated_at"
    }
}

struct QuotaBucketRaw: Codable, Equatable {
    let remainingFraction: Double?
    let remainingAmount: Double?
    let resetTime: String?
    let resetInSeconds: Double?
    let disabled: Bool?

    enum CodingKeys: String, CodingKey {
        case remainingFraction = "remaining_fraction"
        case remainingAmount = "remaining_amount"
        case resetTime = "reset_time"
        case resetInSeconds = "reset_in_seconds"
        case disabled
    }
}

// MARK: - Presentation Models

enum QuotaWindowKind: String, Equatable {
    case weekly
    case fiveHour
    case other
}

struct QuotaWindowItem: Identifiable, Equatable {
    let id: String
    let shortLabel: String          // e.g. "7 天周期", "5 小时窗口"
    let kind: QuotaWindowKind
    let sortOrder: Int
    let remainingFraction: Double   // 0.0 ... 1.0
    let resetDate: Date?
    let windowDurationSeconds: TimeInterval
    let isDisabled: Bool

    var usedFraction: Double {
        max(0, min(1, 1.0 - remainingFraction))
    }

    var isIdleCycle: Bool {
        guard usedFraction <= 0.0001 else { return false }
        guard let resetDate else { return true }
        return resetDate.timeIntervalSinceNow <= 0
    }

    func displayFraction(showRemaining: Bool) -> Double {
        showRemaining ? max(0, min(1, remainingFraction)) : usedFraction
    }

    func displayPercent(showRemaining: Bool) -> Int {
        Int((displayFraction(showRemaining: showRemaining) * 100.0).rounded())
    }

    /// Fraction (0...1) of how far into the reset window current time has progressed.
    func elapsedTimeFraction(now: Date) -> Double? {
        guard !isIdleCycle, let resetDate, windowDurationSeconds > 0 else { return nil }
        let remaining = resetDate.timeIntervalSince(now)
        guard remaining > 0 else { return nil }
        let elapsed = windowDurationSeconds - remaining
        return max(0.0, min(1.0, elapsed / windowDurationSeconds))
    }

    func resetSubtitle(now: Date) -> String {
        if isIdleCycle {
            return "未开启周期 · 满额可用"
        }
        guard let resetDate else { return "重置时间未知" }
        let remaining = resetDate.timeIntervalSince(now)
        if remaining <= 0 {
            return usedFraction <= 0.0001 ? "未开启周期 · 满额可用" : "即将重置"
        }
        let countdown = Self.formatDuration(remaining)
        let dateStr = Self.formatResetTimestamp(resetDate, now: now, includeDate: remaining >= 20 * 3600)
        return "\(countdown)后重置 · \(dateStr)"
    }

    private static func formatDuration(_ seconds: TimeInterval) -> String {
        let totalMinutes = max(1, Int(seconds / 60))
        let days = totalMinutes / (60 * 24)
        let hours = (totalMinutes % (60 * 24)) / 60
        let minutes = totalMinutes % 60

        if days > 0 {
            return "\(days)天\(hours)时"
        } else if hours > 0 {
            return "\(hours)小时\(minutes)分"
        } else {
            return "\(minutes)分钟"
        }
    }

    private static let sameDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let dateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M/d HH:mm"
        return f
    }()

    private static func formatResetTimestamp(_ date: Date, now: Date, includeDate: Bool) -> String {
        let sameDay = Calendar.current.isDate(date, inSameDayAs: now)
        return (!includeDate && sameDay)
            ? sameDayFormatter.string(from: date)
            : dateTimeFormatter.string(from: date)
    }
}

struct QuotaGroupItem: Identifiable, Equatable {
    let id: String
    let title: String
    let sortOrder: Int
    let windows: [QuotaWindowItem]
}

struct AccountCardModel: Identifiable, Equatable {
    let id: String
    let email: String
    let planTitle: String
    let isActive: Bool
    let updatedAt: Date?
    let groups: [QuotaGroupItem]

    func maskedEmail(_ shouldMask: Bool) -> String {
        guard shouldMask else { return email }
        let parts = email.split(separator: "@", maxSplits: 1)
        guard parts.count == 2 else {
            let first = email.prefix(1)
            return "\(first)•••••"
        }
        let user = parts[0]
        let domain = parts[1]
        let userPrefix = user.prefix(1)
        let domainPrefix = domain.prefix(1)
        return "\(userPrefix)•••••@\(domainPrefix)••••••"
    }

    var avatarLetter: String {
        let first = email.trimmingCharacters(in: .whitespacesAndNewlines).first
        return first.map { String($0).uppercased() } ?? "A"
    }

    func updatedAgoText(now: Date) -> String {
        guard let updatedAt else { return "已缓存" }
        let diff = max(0, now.timeIntervalSince(updatedAt))
        if diff < 60 { return "刚刚更新" }
        if diff < 3600 { return "\(Int(diff / 60)) 分钟前更新" }
        if diff < 86400 { return "\(Int(diff / 3600)) 小时前更新" }
        return "\(Int(diff / 86400)) 天前更新"
    }

    /// Highest used fraction across all buckets (for menu bar badge).
    var peakUsedFraction: Double {
        groups.flatMap(\.windows).map(\.usedFraction).max() ?? 0
    }

    /// Lowest remaining fraction across all buckets.
    var minRemainingFraction: Double {
        groups.flatMap(\.windows).map(\.remainingFraction).min() ?? 1
    }

    func percent(for kind: QuotaWindowKind, showRemaining: Bool) -> Int? {
        let matching = groups.flatMap(\.windows).filter { $0.kind == kind }
        guard !matching.isEmpty else { return nil }
        if showRemaining {
            let minRem = matching.map(\.remainingFraction).min() ?? 1
            return Int((minRem * 100.0).rounded())
        } else {
            let maxUsed = matching.map(\.usedFraction).max() ?? 0
            return Int((maxUsed * 100.0).rounded())
        }
    }
}

// MARK: - Bucket Parsing & Grouping

enum QuotaParser {
    private static let isoWithFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoBasic: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parseISO(_ string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        return isoWithFractional.date(from: string) ?? isoBasic.date(from: string)
    }

    static func buildCards(from store: QuotaStoreFile, now: Date = Date()) -> [AccountCardModel] {
        let activeEmail = store.activeEmail ?? ""
        let validAccounts = store.accounts.values.filter { snapshot in
            !(snapshot.email == "unknown@account" && snapshot.quota.isEmpty)
        }
        let cards = validAccounts.map { snapshot -> AccountCardModel in
            let updatedAt = parseISO(snapshot.updatedAt)
            let groups = groupBuckets(snapshot.quota, updatedAt: updatedAt ?? now)
            return AccountCardModel(
                id: snapshot.email,
                email: snapshot.email,
                planTitle: formatPlanTitle(snapshot.planTier),
                isActive: snapshot.email == activeEmail,
                updatedAt: updatedAt,
                groups: groups
            )
        }
        return cards.sorted { lhs, rhs in
            if lhs.isActive != rhs.isActive {
                return lhs.isActive
            }
            return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
        }
    }

    private static func formatPlanTitle(_ tier: String?) -> String {
        guard let raw = tier?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return "Google Antigravity"
        }
        let lower = raw.lowercased()
        if lower.hasPrefix("google") { return raw }
        if lower == "pro" { return "Google AI Pro" }
        if lower == "ultra" { return "Google AI Ultra" }
        if lower == "free" { return "Google AI Free" }
        return "Google AI \(raw)"
    }

    private static func groupBuckets(_ quota: [String: QuotaBucketRaw], updatedAt: Date) -> [QuotaGroupItem] {
        var bucketMap: [String: (title: String, order: Int, windows: [QuotaWindowItem])] = [:]

        for (key, raw) in quota {
            let lower = key.lowercased()

            let groupInfo: (id: String, title: String, order: Int)
            if lower.contains("gemini") || lower.contains("argon") || lower.contains("neon") || lower.contains("hydrogen") {
                groupInfo = ("gemini", "Gemini 模型", 0)
            } else if lower.contains("3p") || lower.contains("claude") || lower.contains("gpt") || lower.contains("anthropic") || lower.contains("openai") {
                groupInfo = ("claude_gpt", "Claude 与 GPT 模型", 1)
            } else {
                groupInfo = ("other", "其他模型", 2)
            }

            let windowInfo: (label: String, kind: QuotaWindowKind, order: Int, duration: TimeInterval)
            if lower.contains("week") || lower.contains("7d") {
                windowInfo = ("7 天周期", .weekly, 0, 7 * 24 * 3600)
            } else if lower.contains("5h") || lower.contains("five") || lower.contains("rolling") || lower.contains("session") {
                windowInfo = ("5 小时窗口", .fiveHour, 1, 5 * 3600)
            } else if lower.contains("day") || lower.contains("24h") || lower.contains("1d") {
                windowInfo = ("24 小时窗口", .other, 2, 24 * 3600)
            } else if lower.contains("hour") || lower.contains("1h") {
                windowInfo = ("1 小时窗口", .other, 3, 3600)
            } else {
                let compact = key
                    .replacingOccurrences(of: "gemini-", with: "")
                    .replacingOccurrences(of: "claude-", with: "")
                    .replacingOccurrences(of: "3p-", with: "")
                windowInfo = (String(compact.prefix(8)), .other, 4, 7 * 24 * 3600)
            }

            let remaining = raw.remainingFraction ?? 1.0
            let resetDate: Date? = {
                if let parsed = parseISO(raw.resetTime) {
                    return parsed
                }
                if let secs = raw.resetInSeconds {
                    return updatedAt.addingTimeInterval(secs)
                }
                return nil
            }()

            let item = QuotaWindowItem(
                id: key,
                shortLabel: windowInfo.label,
                kind: windowInfo.kind,
                sortOrder: windowInfo.order,
                remainingFraction: max(0, min(1, remaining)),
                resetDate: resetDate,
                windowDurationSeconds: windowInfo.duration,
                isDisabled: raw.disabled ?? false
            )

            var entry = bucketMap[groupInfo.id] ?? (groupInfo.title, groupInfo.order, [])
            entry.windows.append(item)
            bucketMap[groupInfo.id] = entry
        }

        return bucketMap.map { id, entry in
            QuotaGroupItem(
                id: id,
                title: entry.title,
                sortOrder: entry.order,
                windows: entry.windows.sorted { $0.sortOrder < $1.sortOrder }
            )
        }
        .sorted { $0.sortOrder < $1.sortOrder }
    }

    /// Demo data matching the reference screenshot for previewing when no live cache exists yet.
    static func demoCards(now: Date = Date()) -> [AccountCardModel] {
        let active = AccountCardModel(
            id: "thomas@gmail.com",
            email: "thomas@gmail.com",
            planTitle: "Google AI Ultra",
            isActive: true,
            updatedAt: now,
            groups: [
                QuotaGroupItem(
                    id: "gemini",
                    title: "Gemini 模型",
                    sortOrder: 0,
                    windows: [
                        QuotaWindowItem(
                            id: "gemini-weekly",
                            shortLabel: "7 天周期",
                            kind: .weekly,
                            sortOrder: 0,
                            remainingFraction: 0.99,
                            resetDate: now.addingTimeInterval(6 * 86400 + 23 * 3600),
                            windowDurationSeconds: 7 * 86400,
                            isDisabled: false
                        ),
                        QuotaWindowItem(
                            id: "gemini-5h",
                            shortLabel: "5 小时窗口",
                            kind: .fiveHour,
                            sortOrder: 1,
                            remainingFraction: 0.98,
                            resetDate: now.addingTimeInterval(4 * 3600 + 50 * 60),
                            windowDurationSeconds: 5 * 3600,
                            isDisabled: false
                        )
                    ]
                ),
                QuotaGroupItem(
                    id: "claude_gpt",
                    title: "Claude 与 GPT 模型",
                    sortOrder: 1,
                    windows: [
                        QuotaWindowItem(
                            id: "claude-weekly",
                            shortLabel: "7 天周期",
                            kind: .weekly,
                            sortOrder: 0,
                            remainingFraction: 0.97,
                            resetDate: now.addingTimeInterval(3 * 86400 + 5 * 3600),
                            windowDurationSeconds: 7 * 86400,
                            isDisabled: false
                        ),
                        QuotaWindowItem(
                            id: "claude-5h",
                            shortLabel: "5 小时窗口",
                            kind: .fiveHour,
                            sortOrder: 1,
                            remainingFraction: 1.0,
                            resetDate: now.addingTimeInterval(4 * 3600 + 59 * 60),
                            windowDurationSeconds: 5 * 3600,
                            isDisabled: false
                        )
                    ]
                )
            ]
        )

        let secondary = AccountCardModel(
            id: "alex@gmail.com",
            email: "alex@gmail.com",
            planTitle: "Google AI Pro",
            isActive: false,
            updatedAt: now.addingTimeInterval(-900),
            groups: [
                QuotaGroupItem(
                    id: "gemini",
                    title: "Gemini 模型",
                    sortOrder: 0,
                    windows: [
                        QuotaWindowItem(
                            id: "gemini-weekly-2",
                            shortLabel: "7 天周期",
                            kind: .weekly,
                            sortOrder: 0,
                            remainingFraction: 1.0,
                            resetDate: now.addingTimeInterval(6 * 86400 + 23 * 3600),
                            windowDurationSeconds: 7 * 86400,
                            isDisabled: false
                        ),
                        QuotaWindowItem(
                            id: "gemini-5h-2",
                            shortLabel: "5 小时窗口",
                            kind: .fiveHour,
                            sortOrder: 1,
                            remainingFraction: 1.0,
                            resetDate: now.addingTimeInterval(4 * 3600 + 59 * 60),
                            windowDurationSeconds: 5 * 3600,
                            isDisabled: false
                        )
                    ]
                )
            ]
        )

        return [secondary, active]
    }
}
