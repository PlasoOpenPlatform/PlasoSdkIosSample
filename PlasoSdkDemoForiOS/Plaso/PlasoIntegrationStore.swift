import Foundation

/// 进课时写入：预加载开关 + TextView 清单 JSON（可手写或资料中心回填，与是否进过资料中心无关）。
final class PlasoIntegrationStore {
    static let shared = PlasoIntegrationStore()

    private(set) var sessionActive = false
    var meetingIdForSession = ""
    var enableFilePreload = false
    var preloadListJson = ""

    private init() {}

    func beginLiveSession(meetingId: String, enablePreload: Bool, preloadJson: String) {
        meetingIdForSession = meetingId
        enableFilePreload = enablePreload
        preloadListJson = preloadJson
        sessionActive = true
        PlasoDemoDebugLog.action(
            "Session",
            "beginLiveSession meetingId=\(meetingId) preload=\(enablePreload) json=\(preloadJson)"
        )
    }

    func endLiveSession() {
        PlasoDemoDebugLog.action("Session", "endLiveSession (was meetingId=\(meetingIdForSession))")
        sessionActive = false
    }
}