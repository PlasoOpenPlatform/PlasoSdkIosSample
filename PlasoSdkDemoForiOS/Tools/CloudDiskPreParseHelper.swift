//
//  CloudDiskPreParseHelper.swift
//  PlasoSdkDemoForiOS
//
//  云盘预解析文件插入与 getPreParseFileName 请求的 Demo 公共实现。
//

import Foundation
import UIKit
import PlasoStyleUpime
import Alamofire

/// 预解析文件 URL 查询接口响应
private struct ParsedUrlResp: Decodable {
    let success: Bool
    let url: String?
}

/// 云盘预解析 Demo 辅助：文件类型解析、UpimeFile 构造、预解析 URL 拉取
enum CloudDiskPreParseHelper {

    /// SDK 图片模式 insertFileToPdfToImageReview 拉原始文档签名 URL 的 suffix（与窗口模式页资源 suffix 区分）
    private static let pictureModeSourceSuffix = "?"

    /// 根据云盘条目解析 Upime 文件类型
    static func resolveFileType(fileTypeStr: String, pptTypeForPPT: () -> UpimeFileType) -> UpimeFileType {
        switch fileTypeStr {
        case "Audio":
            return .AUDIO
        case "Video":
            return .VIDEO
        case "PPT":
            return pptTypeForPPT()
        case "IPPT":
            return .ISPRING_PPT
        case "PDF":
            return .PDF
        case "Word":
            return .WORD
        case "Excel":
            return .EXCEL
        case "Image":
            return .IMAGE
        default:
            return .CANNOTHANDLE
        }
    }

    /// 将云盘选中条目转为 UpimeFile（支持预解析与非预解析）
    static func makeUpimeFile(
        from file: [String: AnyObject],
        openFileMode: UpimeOpenFileMode = .window,
        pptTypeForPPT: () -> UpimeFileType
    ) -> UpimeFile? {
        guard let fileTypeStr = file["fileType"] as? String else {
            return nil
        }

        var fileType = resolveFileType(fileTypeStr: fileTypeStr, pptTypeForPPT: pptTypeForPPT)
        let isParsedFile = isPreParsedCloudFile(file)
        
        if !isParsedFile && fileTypeStr == "PPT" && fileType == .ISPRING_PPT {
            fileType = .PPT
        }

        if fileType == .IMAGE,
           let urlStr = file["url"] as? String,
           let webUrl = URL(string: urlStr) {
            let upimeFile = UpimeFile(url: webUrl, type: fileType)
            upimeFile.title = file["title"] as? String ?? ""
            return upimeFile
        }

        if isParsedFile, let fileIdValue = file["id"], !(fileIdValue is NSNull) {
            // 图片模式 PDF/Word/Excel 在插入前拉签名 URL，不走 parsed info
            if openFileMode == .picture && isPictureModeDocumentPreviewType(fileType) {
                if let urlStr = file["url"] as? String, let webUrl = URL(string: urlStr) {
                    let upimeFile = UpimeFile(url: webUrl, type: fileType)
                    upimeFile.title = file["title"] as? String ?? ""
                    return upimeFile
                }
                return nil
            }
            if fileTypeStr == "PPT" || fileTypeStr == "IPPT" {
                fileType = .ISPRING_PPT
            }
            let fileId = String(describing: fileIdValue)
            let totalPages = (file["totalPages"] as? NSNumber)?.intValue
                ?? (file["totalPages"] as? Int)
                ?? Int((file["totalPages"] as? String) ?? "")
                ?? 0
            let infoArray: NSArray = [
                "parsed",
                ["id": fileId]
            ]
            let upimeFile = UpimeFile(info: infoArray, type: fileType)
            upimeFile.title = file["title"] as? String ?? ""
            upimeFile.pages = totalPages
            return upimeFile
        }

        if let urlStr = file["url"] as? String, let webUrl = URL(string: urlStr) {
            let upimeFile = UpimeFile(url: webUrl, type: fileType)
            upimeFile.title = file["title"] as? String ?? ""
            return upimeFile
        }

        if let fileInfo = file["info"] as? NSObject & NSCoding & NSCopying {
            let upimeFile = UpimeFile(info: fileInfo, type: fileType)
            upimeFile.title = file["title"] as? String ?? ""
            return upimeFile
        }

        return nil
    }

    /// 图片模式下未解析 Word/Excel、网络图片先下载到本地；预解析 PDF/Word/Excel 先拉签名 URL 再插入
    static func prepareUpimeFileForInsert(
        from file: [String: AnyObject],
        openFileMode: UpimeOpenFileMode,
        pptTypeForPPT: @escaping () -> UpimeFileType,
        completion: @escaping (UpimeFile?) -> Void
    ) {
        guard let fileTypeStr = file["fileType"] as? String else {
            completion(nil)
            return
        }
        let fileType = resolveFileType(fileTypeStr: fileTypeStr, pptTypeForPPT: pptTypeForPPT)

        if openFileMode == .picture,
           isPictureModeDocumentPreviewType(fileType),
           isPreParsedCloudFile(file),
           let fileIdValue = file["id"],
           !(fileIdValue is NSNull) {
            let fileId = String(describing: fileIdValue)
            fetchSignedOriginalDocumentUrl(fileId: fileId) { signedURL in
                DispatchQueue.main.async {
                    guard let urlStr = signedURL,
                          !urlStr.isEmpty,
                          let webUrl = URL(string: urlStr) else {
                        print("picture mode preparsed document: failed to resolve signed url, fileId: \(fileId)")
                        completion(nil)
                        return
                    }
                    let upimeFile = UpimeFile(url: webUrl, type: fileType)
                    upimeFile.title = file["title"] as? String ?? ""
                    completion(upimeFile)
                }
            }
            return
        }

        if shouldDownloadRemoteFileBeforeInsert(
            file: file,
            openFileMode: openFileMode,
            fileType: fileType
        ), let urlStr = file["url"] as? String, let remoteURL = URL(string: urlStr) {
            downloadRemoteFile(from: remoteURL) { result in
                DispatchQueue.main.async {
                    switch result {
                    case .success(let localURL):
                        let upimeFile = UpimeFile(url: localURL, type: fileType)
                        upimeFile.title = file["title"] as? String ?? localURL.lastPathComponent
                        completion(upimeFile)
                    case .failure(let error):
                        print("download cloud file failed: \(error), fallback to remote url")
                        completion(makeUpimeFile(from: file, openFileMode: openFileMode, pptTypeForPPT: pptTypeForPPT))
                    }
                }
            }
            return
        }

        completion(makeUpimeFile(from: file, openFileMode: openFileMode, pptTypeForPPT: pptTypeForPPT))
    }

    /// 资料中心挂在课堂 VC 上，需在其 presentedViewController 上 dismiss，再插入文件。
    static func dismissCloudDiskThenInsert(
        on editorVC: UIViewController?,
        upimeFile: UpimeFile?,
        insert: @escaping (UpimeFile) -> Void
    ) {
        let doInsert = {
            guard let upimeFile = upimeFile else {
                notifyInsertPreparationFailed(on: editorVC)
                return
            }
            insert(upimeFile)
        }
        if let cloudDisk = editorVC?.presentedViewController {
            cloudDisk.dismiss(animated: true, completion: doInsert)
        } else {
            doInsert()
        }
    }

    /// OSS 结构体文件 URL 拼接（getExtFileName）
    static func resolveExtFileName(from info: [Any]) -> String? {
        guard let params = info[safe: 1] as? [String: Any],
              let host = params["host"] as? String,
              let path = params["path"] as? String,
              let fileName = params["fileName"] as? String else {
            if let url = info[safe: 1] as? String {
                return url
            }
            return nil
        }
        return host + path + fileName
    }

    /// getExtFileName 统一入口：struct / 字符串（不处理 parsed，避免影响窗口模式）
    static func resolveGetExtFileName(from info: [Any], result: @escaping (String) -> Void) {
        if let url = resolveExtFileName(from: info) {
            result(url)
            return
        }
        result("")
    }

    /// getPreParseFileName 入口：窗口模式预解析页资源；suffix=? 为 SDK 图片模式兜底
    static func resolveGetPreParseFileName(info: [Any], suffix: String, result: @escaping (String) -> Void) {
        if suffix == pictureModeSourceSuffix {
            guard let id = extractPreParseFileId(from: info[safe: 1]) else {
                result("")
                return
            }
            fetchSignedOriginalDocumentUrl(fileId: id) { signedURL in
                DispatchQueue.main.async {
                    result(signedURL ?? "")
                }
            }
            return
        }
        fetchPreParseFileName(info: info, suffix: suffix, result: result)
    }

    /// 通过预解析 fileId 拉取带签名的原始文档 URL（图片模式插入前使用）
    private static func fetchSignedOriginalDocumentUrl(fileId: String, result: @escaping (String?) -> Void) {
        let encodedSuffix = "?".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "%3F"
        let httpPath = "\(AppConfig.preParseAPIHost)/api/files/\(fileId)/parsed-url?suffix=\(encodedSuffix)"
        let headers: HTTPHeaders = ["Accept": "application/json"]
        AF.request(httpPath, headers: headers).responseDecodable(of: ParsedUrlResp.self) { response in
            switch response.result {
            case .success(let parsedResponse):
                if parsedResponse.success, let url = parsedResponse.url, !url.isEmpty {
                    result(url)
                } else {
                    result(nil)
                }
            case .failure(let error):
                print("fetchSignedOriginalDocumentUrl request error: \(error)")
                result(nil)
            }
        }
    }

    /// 请求预解析文件带签名 URL（getPreParseFileName）
    static func fetchPreParseFileName(info: [Any], suffix: String, result: @escaping (String) -> Void) {
        guard info.count > 1, let extFileId = info[1] as? [String: Any] else {
            result("")
            return
        }

        guard let id = extractPreParseFileId(from: extFileId) else {
            result("")
            return
        }

        let fileName = "_i\(suffix)"
        let httpPath = "\(AppConfig.preParseAPIHost)/api/files/\(id)/parsed-url?suffix=\(fileName)"
        let headers: HTTPHeaders = ["Accept": "application/json"]

        AF.request(httpPath, headers: headers).responseDecodable(of: ParsedUrlResp.self) { response in
            switch response.result {
            case .success(let parsedResponse):
                if parsedResponse.success, let realUrl = parsedResponse.url {
                    DispatchQueue.main.async {
                        result(realUrl)
                    }
                } else {
                    DispatchQueue.main.async {
                        result("")
                    }
                }
            case .failure(let error):
                print("getPreParseFileName request error: \(error)")
                DispatchQueue.main.async {
                    result("")
                }
            }
        }
    }

    /// 图片模式下走 previewPdf 的文档类型（PDF / Word / Excel）
    private static func isPictureModeDocumentPreviewType(_ fileType: UpimeFileType) -> Bool {
        switch fileType {
        case .PDF, .WORD, .EXCEL:
            return true
        default:
            return false
        }
    }

    private static func isPreParsedCloudFile(_ file: [String: AnyObject]) -> Bool {
        file["parsed"] as? Bool == true
    }

    private static func notifyInsertPreparationFailed(on editorVC: UIViewController?) {
        DispatchQueue.main.async {
            let message = "文件准备失败，请稍后重试"
            guard let presenter = editorVC else {
                print("cloud disk insert failed: \(message)")
                return
            }
            let alert = UIAlertController(title: "提示", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "确定", style: .default))
            presenter.present(alert, animated: true)
        }
    }

    private static func shouldDownloadRemoteFileBeforeInsert(
        file: [String: AnyObject],
        openFileMode: UpimeOpenFileMode,
        fileType: UpimeFileType
    ) -> Bool {
        guard let url = file["url"] as? String,
              url.lowercased().hasPrefix("http") else {
            return false
        }
        switch fileType {
        case .IMAGE:
            return true
        case .WORD, .EXCEL:
            return openFileMode == .picture && !isPreParsedCloudFile(file)
        default:
            return false
        }
    }

    private static func downloadRemoteFile(
        from remoteURL: URL,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        let task = URLSession.shared.downloadTask(with: remoteURL) { tempURL, _, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            guard let tempURL = tempURL else {
                completion(.failure(NSError(
                    domain: "CloudDiskPreParseHelper",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "empty download response"]
                )))
                return
            }

            let fileName = remoteURL.lastPathComponent.isEmpty
                ? UUID().uuidString
                : remoteURL.lastPathComponent
            let destURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(fileName)

            do {
                if FileManager.default.fileExists(atPath: destURL.path) {
                    try FileManager.default.removeItem(at: destURL)
                }
                try FileManager.default.moveItem(at: tempURL, to: destURL)
                completion(.success(destURL))
            } catch {
                completion(.failure(error))
            }
        }
        task.resume()
    }

    private static func extractPreParseFileId(from value: Any?) -> String? {
        if let map = value as? [String: Any], let id = map["id"] as? String, !id.isEmpty {
            return id
        }
        if let text = value as? String {
            let pattern = "id\\s*=\\s*([0-9a-fA-F\\-]{36}|[0-9a-zA-Z\\-_]+)"
            if let range = text.range(of: pattern, options: .regularExpression) {
                let matchedString = String(text[range])
                let components = matchedString.components(separatedBy: "=")
                if components.count == 2 {
                    return components[1].trimmingCharacters(in: .whitespaces)
                }
            }
        }
        return nil
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        guard indices.contains(index) else { return nil }
        return self[index]
    }
}
