import Foundation

enum PlasoPreloadListSupport {
    static func parseManualListJson(_ raw: String) -> [[Any]]? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        guard let data = trimmed.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [[Any]] else {
            return nil
        }
        return json
    }

    static func formatListForEditor(_ items: [[Any]]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: items, options: [.prettyPrinted]),
              let str = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return str
    }

    static func buildEntriesFromPickItems(_ selected: [PlasoPreloadPickItem]) -> [[Any]] {
        selected.map { [$0.targetPath, $0.title, $0.layerType] }
    }

    static func normalizeForSdk(_ raw: [[Any]]) -> [[Any]] {
        raw.compactMap { row in
            guard row.count >= 3 else { return nil }
            let typeNum: Int?
            if let n = row[2] as? Int { typeNum = n }
            else if let n = row[2] as? Double { typeNum = Int(n) }
            else if let s = row[2] as? String { typeNum = Int(s) }
            else { typeNum = nil }
            guard let type = typeNum else { return nil }
            return [String(describing: row[0]), String(describing: row[1]), type]
        }
    }

    /// 后缀 → 文件类别（21 PPT / 100 PDF / 110 Word / 120 Excel，与资料中心同一套）。
    /// 宿主只需说明是什么文件；连续滚动/图片模式对应的最终层类型由 SDK 按课堂配置转换。
    static func mapExtToPreloadFileType(_ ext: String) -> Int? {
        switch ext {
        case "ppt", "pptx": return 21
        case "pdf": return 100
        case "doc", "docx": return 110
        case "xls", "xlsx": return 120
        default: return nil
        }
    }
}