import Foundation

// MARK: - Provider

enum QuotaProvider: String, CaseIterable, Identifiable {
    case antigravity
    case codex

    var id: String { rawValue }

    var label: String {
        switch self {
        case .antigravity: return "Antigravity"
        case .codex: return "Codex"
        }
    }
}

// MARK: - Codex On-Disk Schema (~/.cache/agy-quota/codex.json)

struct CodexQuotaFile: Codable {
    let email: String?
    let planType: String?
    let updatedAt: String?
    let limits: [CodexLimit]
    let resetCreditsAvailable: Int?

    enum CodingKeys: String, CodingKey {
        case email
        case planType = "plan_type"
        case updatedAt = "updated_at"
        case limits
        case resetCreditsAvailable = "reset_credits_available"
    }
}

struct CodexLimit: Codable {
    let id: String
    let limitId: String?
    let limitName: String?
    let windowMinutes: Double?
    let usedPercent: Double?
    let resetsAt: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case limitId = "limit_id"
        case limitName = "limit_name"
        case windowMinutes = "window_minutes"
        case usedPercent = "used_percent"
        case resetsAt = "resets_at"
    }
}

enum CodexParser {
    static func buildCard(from file: CodexQuotaFile) -> AccountCardModel? {
        let email = (file.email?.isEmpty == false) ? file.email! : "Codex 账号"

        var groupMap: [String: (title: String, windows: [QuotaWindowItem])] = [:]
        var groupOrder: [String] = []

        for limit in file.limits {
            guard let minutes = limit.windowMinutes, minutes > 0 else { continue }
            let limitId = limit.limitId ?? "codex"

            let title: String = {
                if let name = limit.limitName, !name.isEmpty { return name }
                return limitId == "codex" ? "GPT / Codex 模型" : limitId
            }()

            let kind: QuotaWindowKind
            let label: String
            let order: Int
            switch Int(minutes) {
            case 300:
                kind = .fiveHour; label = "5 小时窗口"; order = 1
            case 10080:
                kind = .weekly; label = "7 天周期"; order = 0
            default:
                kind = .other
                let hours = minutes / 60
                label = hours >= 24
                    ? "\(Int((hours / 24).rounded())) 天周期"
                    : "\(Int(hours.rounded())) 小时窗口"
                order = 2
            }

            let used = max(0, min(100, limit.usedPercent ?? 0)) / 100.0
            let resetDate = limit.resetsAt.map { Date(timeIntervalSince1970: $0) }

            let item = QuotaWindowItem(
                id: limit.id,
                shortLabel: label,
                kind: kind,
                sortOrder: order,
                remainingFraction: 1.0 - used,
                resetDate: resetDate,
                windowDurationSeconds: minutes * 60,
                isDisabled: false
            )

            if groupMap[limitId] == nil {
                groupMap[limitId] = (title, [])
                groupOrder.append(limitId)
            }
            groupMap[limitId]?.windows.append(item)
        }

        let groups = groupOrder.enumerated().compactMap { index, key -> QuotaGroupItem? in
            guard let entry = groupMap[key] else { return nil }
            return QuotaGroupItem(
                id: key,
                title: entry.title,
                sortOrder: index,
                windows: entry.windows.sorted { $0.sortOrder < $1.sortOrder }
            )
        }

        var planTitle = formatPlan(file.planType)
        if let credits = file.resetCreditsAvailable, credits > 0 {
            planTitle += " · 可重置 \(credits) 次"
        }

        return AccountCardModel(
            id: "codex:\(email)",
            email: email,
            planTitle: planTitle,
            isActive: true,
            updatedAt: QuotaParser.parseISO(file.updatedAt),
            groups: groups
        )
    }

    private static func formatPlan(_ raw: String?) -> String {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return "ChatGPT"
        }
        switch raw.lowercased() {
        case "plus": return "ChatGPT Plus"
        case "pro": return "ChatGPT Pro"
        case "team": return "ChatGPT Team"
        case "business": return "ChatGPT Business"
        case "enterprise": return "ChatGPT Enterprise"
        case "edu": return "ChatGPT Edu"
        case "free": return "ChatGPT Free"
        default: return "ChatGPT \(raw.capitalized)"
        }
    }
}
