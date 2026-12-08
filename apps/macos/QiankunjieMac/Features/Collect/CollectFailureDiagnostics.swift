import Foundation
import QiankunjieCore

enum CollectDiagnosticsStepStatus: Equatable, Sendable {
    case success
    case skipped
    case failure
}

/// 抓取阶段时间线的一步。服务端把诊断轨迹写成
/// `阶段名（14 ms）：结果`，这里解析成可直接渲染的卡片数据。
struct CollectDiagnosticsStep: Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
    let durationMilliseconds: Double?
    let outcome: String?
    let status: CollectDiagnosticsStepStatus

    var durationText: String? {
        guard let durationMilliseconds else { return nil }
        if durationMilliseconds < 1_000 {
            return "\(Int(durationMilliseconds.rounded()))ms"
        }
        return String(format: "%.1fs", durationMilliseconds / 1_000)
    }
}

struct CollectFailureDiagnostics {
    let job: CollectJob

    var summary: String {
        let reason = nonempty(job.errorSummary)
            ?? nonempty(job.error).map { $0.components(separatedBy: .newlines).first ?? $0 }
            ?? "采集失败"
        return Self.redact(reason)
    }

    var hint: String? { nonempty(job.errorHint).map(Self.redact) }

    var details: [String] {
        job.errorDetails.compactMap { nonempty($0).map(Self.redact) }.filter { $0 != summary }
    }

    var additionalLogText: String? {
        guard let raw = nonempty(job.error).map(Self.redact) else { return nil }
        let displayed = Set([summary] + details)
        let remaining = raw.components(separatedBy: .newlines).filter {
            !displayed.contains($0.trimmingCharacters(in: .whitespaces))
        }
        return nonempty(remaining.joined(separator: "\n"))
    }

    var displayURL: String? {
        guard let url = CollectTaskLink.url(for: job) else { return nil }
        return Self.redact(url.absoluteString)
    }

    var displayTitle: String {
        nonempty(job.title).map { Self.redact($0).decodingHTMLEntities } ?? displayURL ?? "采集任务"
    }

    /// 失败诊断的时间线步骤。详情里的阶段/耗时行会被拆成卡片；
    /// 无法解析的杂项仍作为一条记录展示，最后补一条总耗时。
    var steps: [CollectDiagnosticsStep] {
        var parsed = details.enumerated().map { index, line in
            Self.step(from: line, id: index)
        }
        if parsed.isEmpty {
            parsed = [
                CollectDiagnosticsStep(
                    id: 0,
                    name: "采集失败",
                    durationMilliseconds: nil,
                    outcome: summary,
                    status: .failure
                ),
            ]
        }
        if
            let startedAt = job.startedAt,
            let finishedAt = job.finishedAt,
            finishedAt >= startedAt
        {
            parsed.append(
                CollectDiagnosticsStep(
                    id: parsed.count,
                    name: "任务结束",
                    durationMilliseconds: finishedAt.timeIntervalSince(startedAt) * 1_000,
                    outcome: summary,
                    status: .failure
                )
            )
        }
        return parsed
    }

    private static let stepPattern = try? NSRegularExpression(
        pattern: #"^\s*(.+?)\s*[（(]\s*([\d.]+)\s*(ms|毫秒|s|秒)\s*[）)]\s*[：:]\s*(.*)$"#
    )

    static func step(from line: String, id: Int) -> CollectDiagnosticsStep {
        let redacted = redact(line)
        if
            let match = stepPattern?.firstMatch(
                in: redacted,
                range: NSRange(redacted.startIndex..., in: redacted)
            ),
            let nameRange = Range(match.range(at: 1), in: redacted),
            let valueRange = Range(match.range(at: 2), in: redacted),
            let unitRange = Range(match.range(at: 3), in: redacted),
            let outcomeRange = Range(match.range(at: 4), in: redacted),
            let value = Double(redacted[valueRange])
        {
            let unit = redacted[unitRange].lowercased()
            let milliseconds = unit == "s" || unit == "秒" ? value * 1_000 : value
            let outcome = String(redacted[outcomeRange])
            return CollectDiagnosticsStep(
                id: id,
                name: String(redacted[nameRange]),
                durationMilliseconds: milliseconds,
                outcome: outcome,
                status: status(for: outcome)
            )
        }

        return CollectDiagnosticsStep(
            id: id,
            name: "抓取记录",
            durationMilliseconds: nil,
            outcome: redacted,
            status: status(for: redacted)
        )
    }

    private static func status(for outcome: String) -> CollectDiagnosticsStepStatus {
        if outcome.contains("已取得") || outcome.contains("成功") || outcome.contains("HTTP 2") {
            return .success
        }
        let failureHints = [
            "失败", "超时", "不可用", "缺少", "未取得", "未通过", "未返回",
            "拒绝", "错误", "异常", "为空", "不足", "HTTP 4", "HTTP 5",
        ]
        if failureHints.contains(where: outcome.contains) {
            return .failure
        }
        return .skipped
    }

    var suggestedFilename: String { "storing-collect-error-\(job.id).txt" }

    var metadata: [(label: String, value: String)] {
        var fields = [("任务 ID", String(job.id)), ("状态", job.status), ("阶段", job.stage)]
        if let method = nonempty(job.method) { fields.append(("采集方式", method)) }
        if let strategy = nonempty(job.captureStrategy) { fields.append(("抓取策略", strategy)) }

        let timestamps = [("创建时间", job.createdAt), ("开始时间", job.startedAt), ("结束时间", job.finishedAt)]
        fields += timestamps.compactMap { label, time in
            time.map { (label, $0.ISO8601Format()) }
        }
        return fields.map { ($0.0, Self.redact($0.1)) }
    }

    func exportText(appVersion: String, systemVersion: String) -> String {
        var fields = [("客户端版本", appVersion), ("系统版本", systemVersion)] + metadata
        if let displayURL { fields.append(("任务链接", displayURL)) }
        if let hint { fields.append(("处理建议", hint)) }

        var sections = [
            "乾坤戒采集错误日志",
            fields.map { "\($0.0)：\($0.1)" }.joined(separator: "\n"),
            "失败原因\n\(summary)",
        ]
        if !details.isEmpty {
            sections.append("抓取详情\n\(details.joined(separator: "\n"))")
        }
        if let additionalLogText {
            sections.append("错误日志\n\(additionalLogText)")
        }
        return sections.joined(separator: "\n\n") + "\n"
    }

    // Match URLs and free-text secrets in one pass so the rendered URL cannot be redacted again.
    private static let redactionPattern = try? NSRegularExpression(pattern: #"""
    (?ix)
      (?<url>(?:https?|ftp)://[^\s<>"'，。；]+)
    | \b(?:proxy-authorization|authorization|set-cookie|cookie)\h*[:=][^\r\n]*
    | (?<!\w)--cookie(?:\h+|=)(?:"[^"\r\n]*"|'[^'\r\n]*'|\S+)
    | \b[\w.-]*(?:token|secret|signature|cookie|csrf|api[-_]?key|password|credential|session[-_]?id|auth)[\w.-]*["']?\h*[:=]\h*
        (?:"(?:\\.|[^"\\\r\n])*"|'(?:\\.|[^'\\\r\n])*'|[^\s,;&"']+)
    | \bBearer\h+[^\s,;"']+
    | (?<path>
          "(?:file://)?/(?:Users|home|private|var/folders)/[^"\r\n]+"
        | '(?:file://)?/(?:Users|home|private|var/folders)/[^'\r\n]+'
        | file:///(?:Users|home|private|var/folders)/[^\s<>"']+
        | (?<![\w/])/(?:Users|home|private|var/folders)/[^\s<>"']+
      )
    """#)

    static func redact(_ text: String) -> String {
        guard let pattern = redactionPattern else { return "[诊断文本已隐藏]" }
        var result = text
        for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let range = Range(match.range, in: result) else { continue }
            let replacement: String
            if match.range(withName: "url").location != NSNotFound {
                replacement = redactURL(String(result[range]))
            } else if match.range(withName: "path").location != NSNotFound {
                replacement = "[本地路径已隐藏]"
            } else {
                replacement = "[敏感字段已隐藏]"
            }
            result.replaceSubrange(range, with: replacement)
        }
        return result
    }

    private static func redactURL(_ url: String) -> String {
        guard var components = URLComponents(string: url), components.host?.isEmpty == false else {
            return "[已隐藏 URL]"
        }
        components.user = nil
        components.password = nil
        components.fragment = nil

        let sensitivePathNames = ["token", "secret", "signature", "credential", "session", "cookie", "auth", "password", "ticket", "reset"]
        let hidesPath = sensitivePathNames.contains { components.path.localizedCaseInsensitiveContains($0) }
        if hidesPath { components.path = "" }

        // Query parameters can contain credentials under site-specific names.
        let query = components.percentEncodedQueryItems?.map { item in
            item.value == nil ? item.name : "\(item.name)=[已隐藏]"
        }.joined(separator: "&")
        components.query = nil

        guard let base = components.string else { return "[已隐藏 URL]" }
        return base + (hidesPath ? "/[已隐藏路径]" : "") + (query.map { "?" + $0 } ?? "")
    }

    private func nonempty(_ value: String?) -> String? {
        guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}

enum CollectTaskLink {
    static func url(for job: CollectJob) -> URL? {
        webURL(job.url) ?? webURL(job.normalizedURL)
    }

    private static func webURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil
        else { return nil }
        return url
    }
}
