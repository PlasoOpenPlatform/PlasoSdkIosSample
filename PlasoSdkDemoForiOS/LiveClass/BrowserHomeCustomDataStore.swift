//
//  BrowserHomeCustomDataStore.swift
//  PlasoSdkDemoForiOS
//

import Foundation

struct BrowserHomeCustomBookmark: Codable {
    var title: String
    var url: String
    var icon: String
}

struct BrowserHomeCustomList: Codable {
    var name: String
    var bookmarks: [BrowserHomeCustomBookmark]
}

final class BrowserHomeCustomDataStore {
    static let shared = BrowserHomeCustomDataStore()

    private let storageKey = "BrowserHomeCustomLists"
    private let singleStorageKey = "BrowserHomeCustomList"
    private let legacyStorageKey = "BrowserHomeCustomCategories"

    func loadLists() -> [BrowserHomeCustomList] {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            return legacyListsFallback()
        }
        return (try? JSONDecoder().decode([BrowserHomeCustomList].self, from: data)) ?? []
    }

    func saveLists(_ lists: [BrowserHomeCustomList]) {
        if let data = try? JSONEncoder().encode(lists) {
            UserDefaults.standard.set(data, forKey: storageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: storageKey)
        }
    }

    func summary() -> String {
        let lists = loadLists()
        if lists.isEmpty {
            return "未配置"
        }
        let totalAddresses = lists.reduce(0) { $0 + $1.bookmarks.count }
        return "\(lists.count)个列表，\(totalAddresses)个地址"
    }

    func sdkCategories() -> [PlasoBrowserHomeCategoryModel] {
        loadLists().map { list in
            let bookmarks = list.bookmarks.map {
                let icon = resolvedIcon(url: $0.url, icon: $0.icon)
                return PlasoBrowserHomeBookmarkModel.bookmark(withTitle: $0.title, url: $0.url, icon: icon)
            }
            return PlasoBrowserHomeCategoryModel.category(withName: list.name, bookmarks: bookmarks)
        }
    }

    private func legacyListsFallback() -> [BrowserHomeCustomList] {
        if let data = UserDefaults.standard.data(forKey: singleStorageKey),
           let single = try? JSONDecoder().decode(BrowserHomeCustomList.self, from: data) {
            let result = [single]
            saveLists(result)
            UserDefaults.standard.removeObject(forKey: singleStorageKey)
            return result
        }

        guard let data = UserDefaults.standard.data(forKey: legacyStorageKey),
              let legacyCategories = try? JSONDecoder().decode([BrowserHomeCustomList].self, from: data),
              !legacyCategories.isEmpty else {
            return []
        }
        saveLists(legacyCategories)
        UserDefaults.standard.removeObject(forKey: legacyStorageKey)
        return legacyCategories
    }

    private func resolvedIcon(url: String, icon: String) -> String {
        let trimmedIcon = icon.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedIcon.isEmpty {
            return trimmedIcon
        }
        return faviconIcoUrlFromPageUrl(url)
    }

    private func faviconIcoUrlFromPageUrl(_ pageUrl: String) -> String {
        let trimmed = pageUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return ""
        }
        guard let url = URL(string: trimmed),
              let scheme = url.scheme,
              !scheme.isEmpty,
              let host = url.host,
              !host.isEmpty else {
            return ""
        }
        var origin = "\(scheme)://\(host)"
        if let port = url.port {
            origin += ":\(port)"
        }
        return "\(origin)/favicon.ico"
    }
}
