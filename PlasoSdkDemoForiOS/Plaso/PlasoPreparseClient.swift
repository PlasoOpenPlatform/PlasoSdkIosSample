import Foundation
import Alamofire

struct PlasoFileRecord {
    let id: String
    let title: String
    let targetPath: String
    let status: String
    let convertPages: Int
    let url: String
}

struct PlasoPreloadPickItem {
    let title: String
    let targetPath: String
    let layerType: Int
}

enum PlasoPreparseClient {
    private static let headers: HTTPHeaders = ["Accept": "application/json"]

    /// 「环境设置」里选中的 AppId。Plaso 通道所有请求必须携带，服务端按它隔离文件（dev / test 各自独立）。
    private static var currentAppId: String {
        UserDefaults.standard.string(forKey: UserDefaultsKey.PLASOAPPID) ?? ""
    }

    private static func encodedQueryValue(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
    }

    private static func newRequestId() -> String {
        String(UUID().uuidString.prefix(8))
    }

    private static func runDataRequest(
        requestId: String,
        method: String,
        url: String,
        bodyLog: String? = nil,
        extraLog: String? = nil,
        _ request: DataRequest,
        onData: @escaping (Data) throws -> Void,
        onFailure: @escaping (Error) -> Void
    ) {
        let start = Date()
        PlasoDemoDebugLog.httpRequest(
            requestId: requestId,
            method: method,
            url: url,
            body: bodyLog,
            extra: extraLog
        )
        request.responseData { response in
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            PlasoDemoDebugLog.httpResponse(
                requestId: requestId,
                url: url,
                status: response.response?.statusCode,
                bytes: response.data?.count ?? 0,
                body: response.data,
                error: response.error,
                elapsedMs: ms
            )
            if let error = response.error {
                PlasoDemoDebugLog.result("PlasoAPI", success: false, detail: "\(method) \(url) transport: \(error.localizedDescription)")
                onFailure(error)
                return
            }
            guard let data = response.data else {
                let err = NSError(domain: "PlasoPreparse", code: -10, userInfo: [
                    NSLocalizedDescriptionKey: "empty response body",
                ])
                PlasoDemoDebugLog.result("PlasoAPI", success: false, detail: "\(method) \(url) empty body")
                onFailure(err)
                return
            }
            do {
                try onData(data)
            } catch {
                PlasoDemoDebugLog.result("PlasoAPI", success: false, detail: "\(method) \(url) parse: \(error.localizedDescription)")
                onFailure(error)
            }
        }
    }

    static func fetchPlasoFileList(
        completion: @escaping (Result<[PlasoFileRecord], Error>) -> Void
    ) {
        let requestId = newRequestId()
        let url = "\(PlasoPreparseConfig.baseURL)/api/plaso/files/list?appId=\(encodedQueryValue(currentAppId))&status=completed&limit=10000&offset=0"
        PlasoDemoDebugLog.action("PlasoAPI", "fetchPlasoFileList start id=\(requestId)")
        runDataRequest(
            requestId: requestId,
            method: "GET",
            url: url,
            AF.request(url, headers: headers),
            onData: { data in
                let records = try parseFiles(from: data)
                PlasoDemoDebugLog.result(
                    "PlasoAPI",
                    success: true,
                    detail: "fetchPlasoFileList id=\(requestId) count=\(records.count)"
                )
                for (idx, r) in records.prefix(20).enumerated() {
                    PlasoDemoDebugLog.action(
                        "PlasoAPI",
                        "  [\(idx)] id=\(r.id) status=\(r.status) title=\(r.title) targetPath=\(r.targetPath)"
                    )
                }
                if records.count > 20 {
                    PlasoDemoDebugLog.action("PlasoAPI", "  … and \(records.count - 20) more")
                }
                completion(.success(records))
            },
            onFailure: { completion(.failure($0)) }
        )
    }

    static func fetchMeetingFiles(
        meetingId: String,
        completion: @escaping (Result<[PlasoFileRecord], Error>) -> Void
    ) {
        let requestId = newRequestId()
        let url = "\(PlasoPreparseConfig.baseURL)/api/meetings/\(meetingId)/files"
        PlasoDemoDebugLog.action("PlasoAPI", "fetchMeetingFiles start id=\(requestId) meetingId=\(meetingId)")
        runDataRequest(
            requestId: requestId,
            method: "GET",
            url: url,
            AF.request(url, headers: headers),
            onData: { data in
                let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
                let dataObj = root["data"] as? [String: Any] ?? [:]
                let files = dataObj["files"] as? [[String: Any]] ?? []
                let records = files.compactMap { parseFileObject($0) }
                PlasoDemoDebugLog.result(
                    "PlasoAPI",
                    success: true,
                    detail: "fetchMeetingFiles id=\(requestId) count=\(records.count)"
                )
                completion(.success(records))
            },
            onFailure: { completion(.failure($0)) }
        )
    }

    static func buildParsedUrl(fileId: String, suffix: String) -> String {
        let encoded = suffix.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? suffix
        let url = "\(PlasoPreparseConfig.baseURL)/api/plaso/files/\(fileId)/parsed-url?appId=\(encodedQueryValue(currentAppId))&suffix=\(encoded)"
        PlasoDemoDebugLog.action("PlasoAPI", "buildParsedUrl fileId=\(fileId) suffix=\(suffix) -> \(url)")
        return url
    }

    static func bindMeetingFile(
        meetingId: String,
        fileId: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        let requestId = newRequestId()
        let url = "\(PlasoPreparseConfig.baseURL)/api/meetings/\(meetingId)/files"
        let body: [String: Any] = ["fileId": fileId]
        let bodyLog = (try? JSONSerialization.data(withJSONObject: body)).flatMap { String(data: $0, encoding: .utf8) }
        PlasoDemoDebugLog.action("PlasoAPI", "bindMeetingFile start id=\(requestId) meetingId=\(meetingId) fileId=\(fileId)")
        runDataRequest(
            requestId: requestId,
            method: "POST",
            url: url,
            bodyLog: bodyLog,
            AF.request(
                url,
                method: .post,
                parameters: body,
                encoding: JSONEncoding.default,
                headers: headers
            ),
            onData: { data in
                let root = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
                if root["success"] as? Bool == false {
                    let msg = root["error"] as? String ?? "bind failed"
                    PlasoDemoDebugLog.result("PlasoAPI", success: false, detail: "bindMeetingFile id=\(requestId) \(msg)")
                    throw NSError(domain: "PlasoPreparse", code: -1, userInfo: [
                        NSLocalizedDescriptionKey: msg,
                    ])
                }
                PlasoDemoDebugLog.result("PlasoAPI", success: true, detail: "bindMeetingFile id=\(requestId)")
                completion(.success(()))
            },
            onFailure: { completion(.failure($0)) }
        )
    }

    /// 文档 5.4：`DELETE /api/meetings/{meetingId}/files/{fileId}`，仅删绑定。
    static func unbindMeetingFile(
        meetingId: String,
        fileId: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        let requestId = newRequestId()
        let encodedMeeting = meetingId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? meetingId
        let url = "\(PlasoPreparseConfig.baseURL)/api/meetings/\(encodedMeeting)/files/\(fileId)"
        PlasoDemoDebugLog.action(
            "PlasoAPI",
            "unbindMeetingFile start id=\(requestId) meetingId=\(meetingId) fileId=\(fileId)"
        )
        runDataRequest(
            requestId: requestId,
            method: "DELETE",
            url: url,
            AF.request(url, method: .delete, headers: headers),
            onData: { data in
                let root = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
                if root["success"] as? Bool == false {
                    let msg = root["error"] as? String ?? "unbind failed"
                    throw NSError(domain: "PlasoPreparse", code: -4, userInfo: [
                        NSLocalizedDescriptionKey: msg,
                    ])
                }
                PlasoDemoDebugLog.result("PlasoAPI", success: true, detail: "unbindMeetingFile id=\(requestId)")
                completion(.success(()))
            },
            onFailure: { completion(.failure($0)) }
        )
    }

    /// Plaso 文档未写全库删文件；Demo 后端对同一 fileId 支持 `DELETE /api/files/{fileId}`。
    static func deleteFileRecord(
        fileId: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        let requestId = newRequestId()
        let url = "\(PlasoPreparseConfig.baseURL)/api/files/\(fileId)"
        PlasoDemoDebugLog.action("PlasoAPI", "deleteFileRecord start id=\(requestId) fileId=\(fileId)")
        runDataRequest(
            requestId: requestId,
            method: "DELETE",
            url: url,
            AF.request(url, method: .delete, headers: headers),
            onData: { data in
                let root = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
                if root["success"] as? Bool == false {
                    let msg = root["error"] as? String ?? root["message"] as? String ?? "delete failed"
                    throw NSError(domain: "PlasoPreparse", code: -5, userInfo: [
                        NSLocalizedDescriptionKey: msg,
                    ])
                }
                PlasoDemoDebugLog.result("PlasoAPI", success: true, detail: "deleteFileRecord id=\(requestId)")
                completion(.success(()))
            },
            onFailure: { completion(.failure($0)) }
        )
    }

    static func mimeType(forFileName fileName: String) -> String {
        let ext = (fileName as NSString).pathExtension.lowercased()
        switch ext {
        case "pdf": return "application/pdf"
        case "ppt": return "application/vnd.ms-powerpoint"
        case "pptx": return "application/vnd.openxmlformats-officedocument.presentationml.presentation"
        case "doc": return "application/msword"
        case "docx": return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        case "xls": return "application/vnd.ms-excel"
        case "xlsx": return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        default: return "application/octet-stream"
        }
    }

    static func uploadFile(
        fileURL: URL,
        fileName: String,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        let requestId = newRequestId()
        let url = "\(PlasoPreparseConfig.baseURL)/api/plaso/files/upload"
        let mime = mimeType(forFileName: fileName)
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? NSNumber)?.intValue ?? -1
        PlasoDemoDebugLog.action(
            "PlasoAPI",
            """
            uploadFile start id=\(requestId) fileName=\(fileName) mime=\(mime) \
            size=\(fileSize) localPath=\(fileURL.path)
            """
        )
        let start = Date()
        PlasoDemoDebugLog.httpRequest(
            requestId: requestId,
            method: "POST",
            url: url,
            body: "multipart field=file fileName=\(fileName) mime=\(mime)",
            extra: "localPath=\(fileURL.path) sizeBytes=\(fileSize)"
        )
        AF.upload(
            multipartFormData: { form in
                if let appIdData = currentAppId.data(using: .utf8) {
                    form.append(appIdData, withName: "appId")
                }
                form.append(
                    fileURL,
                    withName: "file",
                    fileName: fileName,
                    mimeType: mime
                )
            },
            to: url,
            headers: headers
        ).responseData { response in
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            PlasoDemoDebugLog.httpResponse(
                requestId: requestId,
                url: url,
                status: response.response?.statusCode,
                bytes: response.data?.count ?? 0,
                body: response.data,
                error: response.error,
                elapsedMs: ms
            )
            if let error = response.error {
                PlasoDemoDebugLog.result("PlasoAPI", success: false, detail: "uploadFile id=\(requestId) \(error.localizedDescription)")
                completion(.failure(error))
                return
            }
            guard let data = response.data else {
                completion(.failure(NSError(domain: "PlasoPreparse", code: -10, userInfo: [
                    NSLocalizedDescriptionKey: "empty response body",
                ])))
                return
            }
            let root = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
            guard root["success"] as? Bool != false,
                  let dataObj = root["data"] as? [String: Any] else {
                let msg = root["error"] as? String ?? "upload failed"
                PlasoDemoDebugLog.result("PlasoAPI", success: false, detail: "uploadFile id=\(requestId) \(msg)")
                completion(.failure(NSError(domain: "PlasoPreparse", code: -2, userInfo: [
                    NSLocalizedDescriptionKey: msg,
                ])))
                return
            }
            let fileId = (dataObj["fileId"] as? String) ?? (dataObj["id"] as? String) ?? ""
            if fileId.isEmpty {
                PlasoDemoDebugLog.result("PlasoAPI", success: false, detail: "uploadFile id=\(requestId) missing fileId in data")
                completion(.failure(NSError(domain: "PlasoPreparse", code: -3, userInfo: [
                    NSLocalizedDescriptionKey: "missing fileId",
                ])))
            } else {
                PlasoDemoDebugLog.result("PlasoAPI", success: true, detail: "uploadFile id=\(requestId) fileId=\(fileId)")
                completion(.success(fileId))
            }
        }
    }

    static func fetchPreloadPickItems(
        meetingId: String?,
        completion: @escaping (Result<[PlasoPreloadPickItem], Error>) -> Void
    ) {
        PlasoDemoDebugLog.action(
            "PlasoAPI",
            "fetchPreloadPickItems meetingId=\(meetingId ?? "nil")"
        )
        let map: ([PlasoFileRecord]) -> Void = { records in
            let items = records.compactMap { toPreloadPickItem($0) }
            PlasoDemoDebugLog.result("PlasoAPI", success: true, detail: "fetchPreloadPickItems pickable=\(items.count)")
            completion(.success(items))
        }
        if let meetingId, !meetingId.isEmpty {
            fetchMeetingFiles(meetingId: meetingId) { result in
                switch result {
                case .success(let files):
                    let completed = files.filter { $0.status.lowercased() == "completed" }
                    if !completed.isEmpty {
                        map(completed)
                    } else {
                        fetchPlasoFileList { listResult in
                            switch listResult {
                            case .success(let all): map(all)
                            case .failure(let e): completion(.failure(e))
                            }
                        }
                    }
                case .failure:
                    fetchPlasoFileList { listResult in
                        switch listResult {
                        case .success(let all): map(all)
                        case .failure(let e): completion(.failure(e))
                        }
                    }
                }
            }
        } else {
            fetchPlasoFileList { listResult in
                switch listResult {
                case .success(let all): map(all)
                case .failure(let e): completion(.failure(e))
                }
            }
        }
    }

    private static func parseFiles(from data: Data) throws -> [PlasoFileRecord] {
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        let dataObj = root["data"] as? [String: Any] ?? [:]
        let files = dataObj["files"] as? [[String: Any]] ?? []
        return files.compactMap { parseFileObject($0) }
    }

    private static func parseFileObject(_ item: [String: Any]) -> PlasoFileRecord? {
        let id = (item["id"] as? String) ?? (item["fileId"] as? String) ?? ""
        if id.isEmpty { return nil }
        let originalName = item["originalName"] as? String ?? ""
        let fileName = item["fileName"] as? String ?? ""
        let url = item["url"] as? String ?? ""
        let title = !originalName.isEmpty ? originalName : (!fileName.isEmpty ? fileName : URL(string: url)?.lastPathComponent ?? id)
        return PlasoFileRecord(
            id: id,
            title: title,
            targetPath: item["targetPath"] as? String ?? "",
            status: item["status"] as? String ?? "",
            convertPages: item["convertPages"] as? Int ?? 0,
            url: url
        )
    }

    private static func toPreloadPickItem(_ record: PlasoFileRecord) -> PlasoPreloadPickItem? {
        guard record.status.lowercased() == "completed" else { return nil }
        guard !record.targetPath.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        let ext = fileExt(title: record.title, url: record.url)
        guard let layer = PlasoPreloadListSupport.mapExtToPreloadFileType(ext) else {
            return nil
        }
        return PlasoPreloadPickItem(title: record.title, targetPath: record.targetPath, layerType: layer)
    }

    private static func fileExt(title: String, url: String) -> String {
        let fromTitle = (title as NSString).pathExtension.lowercased()
        if !fromTitle.isEmpty { return fromTitle }
        return (URL(string: url)?.pathExtension ?? "").lowercased()
    }
}