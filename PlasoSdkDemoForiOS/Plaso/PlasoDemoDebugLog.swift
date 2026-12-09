import Foundation

/// Demo 联调用：在 Xcode 控制台过滤 `PlasoDemo` 即可查看资料中心 / Plaso API 全链路。
enum PlasoDemoDebugLog {
    private static let maxBodyChars = 12_000

    static var isEnabled: Bool {
        #if DEBUG
        return true
        #else
        return UserDefaults.standard.bool(forKey: "PlasoDemoDebugLog")
        #endif
    }

    static func action(_ component: String, _ message: String) {
        guard isEnabled else { return }
        NSLog("[PlasoDemo][%@] %@", component, message)
    }

    static func httpRequest(
        requestId: String,
        method: String,
        url: String,
        body: String? = nil,
        extra: String? = nil
    ) {
        guard isEnabled else { return }
        var lines = [
            "── HTTP REQUEST ── id=\(requestId)",
            "method=\(method)",
            "url=\(url)",
        ]
        if let body, !body.isEmpty {
            lines.append("body=\(body)")
        }
        if let extra, !extra.isEmpty {
            lines.append(extra)
        }
        NSLog("[PlasoDemo][HTTP] %@", lines.joined(separator: "\n"))
    }

    static func httpResponse(
        requestId: String,
        url: String,
        status: Int?,
        bytes: Int,
        body: Data?,
        error: Error?,
        elapsedMs: Int
    ) {
        guard isEnabled else { return }
        var lines = [
            "── HTTP RESPONSE ── id=\(requestId)",
            "url=\(url)",
            "status=\(status.map(String.init) ?? "nil")",
            "bytes=\(bytes)",
            "elapsedMs=\(elapsedMs)",
        ]
        if let error {
            lines.append("error=\(error.localizedDescription)")
        }
        if let body, !body.isEmpty {
            if let text = String(data: body, encoding: .utf8), !text.isEmpty {
                if text.count > maxBodyChars {
                    lines.append("body=\(String(text.prefix(maxBodyChars)))…(total \(text.count) chars)")
                } else {
                    lines.append("body=\(text)")
                }
            } else {
                lines.append("body=<\(body.count) bytes, non-utf8>")
            }
        } else {
            lines.append("body=<empty>")
        }
        NSLog("[PlasoDemo][HTTP] %@", lines.joined(separator: "\n"))
    }

    static func result(_ component: String, success: Bool, detail: String) {
        guard isEnabled else { return }
        let tag = success ? "OK" : "FAIL"
        NSLog("[PlasoDemo][%@][%@] %@", component, tag, detail)
    }
}