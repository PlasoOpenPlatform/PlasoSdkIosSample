//
//  MainViewController.swift
//  PlasoSdkDemoForiOS
//
//  Created by 徐丹阳 on 2022/12/12.
//

import UIKit
import Material
import PlasoStyleUpime
import Alamofire

/// Plaso 通道预解析 URL 查询接口响应（与 CloudDiskPreParseHelper 内的私有类型区分）
private struct PlasoParsedUrlResp: Decodable {
    let success: Bool
    let url: String?
}

let AppGroupID = "group.com.plaso.plasostudentipad.group"
let ExtensionName = "PlasoSDKScreenShare"

class LiveConfigViewController: UIViewController {
        
    private let authorizationConfigVC = AuthorizationConfigViewController()
    private let basicConfigVC = BasicConfigViewController()
    private let rtcConfigVC = RTCConfigViewController()
    private let featureConfigVC = FeatureConfigViewController()
    private var viewControllers: [BaseConfigViewController] = []
    private let contentView: UIView = UIView()
    weak var liveVC: (UIViewController & UpimeLiveProtocol)?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        setupUI()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        toolbarController?.toolbar.titleLabel.text = "课堂配置"
    }
    
    private func setupUI() {
        let headerView = TopBarView.init(titles: ["鉴权", "基本配置", "RTC", "特性"])
        headerView.setupButtonHandle { [self] title in
            for vc in viewControllers {
                vc.view.isHidden = true
                var showView: UIView?
                if title == "鉴权" {
                    showView = authorizationConfigVC.view
                } else if title == "基本配置" {
                    showView = basicConfigVC.view
                } else if title == "RTC" {
                    showView = rtcConfigVC.view
                } else if title == "特性" {
                    showView = featureConfigVC.view
                }
                showView?.isHidden = false
                if showView != nil {
                    contentView.bringSubviewToFront(showView!)
                }
            }
        }
        
        self.view.addSubview(headerView)
        headerView.translatesAutoresizingMaskIntoConstraints = false
        headerView.heightAnchor.constraint(equalToConstant: 60).isActive = true
        headerView.leftAnchor.constraint(equalTo: view.leftAnchor).isActive = true
        headerView.rightAnchor.constraint(equalTo: view.rightAnchor).isActive = true
        headerView.topAnchor.constraint(equalTo: view.topAnchor).isActive = true
                
        let footerView = FooterView.init("启动课堂")
        view.addSubview(footerView)
        footerView.translatesAutoresizingMaskIntoConstraints = false
        footerView.leftAnchor.constraint(equalTo: view.leftAnchor).isActive = true
        footerView.rightAnchor.constraint(equalTo: view.rightAnchor).isActive = true
        footerView.bottomAnchor.constraint(equalTo: view.bottomAnchor).isActive = true
        if #available(iOS 11.0, *) {
            footerView.topAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.bottomAnchor, constant: -50).isActive = true
        } else {
            footerView.heightAnchor.constraint(equalToConstant: 50).isActive = true
        }
        
        footerView.setupButtonHandle { [self] in
            startLiveClass()
        }
        
        view.addSubview(contentView)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.leftAnchor.constraint(equalTo: view.leftAnchor).isActive = true
        contentView.topAnchor.constraint(equalTo: headerView.bottomAnchor).isActive = true
        contentView.bottomAnchor.constraint(equalTo: footerView.topAnchor).isActive = true
        contentView.rightAnchor.constraint(equalTo: view.rightAnchor).isActive = true
        
        viewControllers = [authorizationConfigVC, basicConfigVC, rtcConfigVC, featureConfigVC]
        for vc in viewControllers.reversed() {
            addChild(vc)
            contentView.addSubview(vc.view)
            vc.view.translatesAutoresizingMaskIntoConstraints = false
            vc.view.leftAnchor.constraint(equalTo: contentView.leftAnchor).isActive = true
            vc.view.rightAnchor.constraint(equalTo: contentView.rightAnchor).isActive = true
            vc.view.topAnchor.constraint(equalTo: contentView.topAnchor).isActive = true
            vc.view.bottomAnchor.constraint(equalTo: contentView.bottomAnchor).isActive = true
        }
        
    }

    func meetingIdForPreload() -> String {
        basicConfigVC.form.rowBy(tag: RowTag.MEETINGID)?.baseValue as? String ?? ""
    }

    private func startLiveClass() {
        let preloadEnabled = featureConfigVC.filePreloadEnabled()
        let preloadJson = featureConfigVC.filePreloadListJson().trimmingCharacters(in: .whitespacesAndNewlines)

        if preloadEnabled {
            if !preloadJson.isEmpty && PlasoPreloadListSupport.parseManualListJson(preloadJson) == nil {
                PlasoDemoDebugLog.result("Live", success: false, detail: "startLiveClass invalid preload JSON")
                let alert = UIAlertController(
                    title: "预加载 JSON 无效",
                    message: "请修正 TextView 中的清单格式，或从资料中心重新选择。",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "确定", style: .default))
                present(alert, animated: true)
                return
            }
            PlasoIntegrationStore.shared.beginLiveSession(
                meetingId: meetingIdForPreload(),
                enablePreload: true,
                preloadJson: preloadJson
            )
        } else {
            PlasoIntegrationStore.shared.endLiveSession()
        }

        let query = generateQuery()
        let liveVC = PlasoStyleUpimeClient.createLive(withQuery: query)
        self.liveVC = liveVC
        liveVC.openFileMode = featureConfigVC.fileDisplayMode()
        liveVC.delegate = self
        liveVC.plasoDelegate = self;
        liveVC.browserCategoriesDelegate = self
        liveVC.supportCloudBox = true
        liveVC.supportLocalFile = true
        liveVC.supportStudentCloudBox = featureConfigVC.supportStudentCloudBox()
        liveVC.enableVideoMark = true
        liveVC.uploadLogEnabled = featureConfigVC.uploadLogEnabled()
        liveVC.enableSendMessage = featureConfigVC.sendMessageEnabled()
        liveVC.configKey = featureConfigVC.configKey()
        if featureConfigVC.newTeachingAidsEnabled() {
            liveVC.teachToolTypes = PureUpimeTeachToolType(rawValue: PureUpimeTeachToolType.TRIANGLE.rawValue | PureUpimeTeachToolType.RECT.rawValue | PureUpimeTeachToolType.ELLIPSE.rawValue | PureUpimeTeachToolType.LINE.rawValue | PureUpimeTeachToolType.CIRCLE.rawValue | PureUpimeTeachToolType.DASHEDLINE.rawValue | PureUpimeTeachToolType.SQUARE.rawValue | PureUpimeTeachToolType.ARROW.rawValue | PureUpimeTeachToolType.FANSHAPED.rawValue | PureUpimeTeachToolType.PARALLELOGRAM.rawValue)!
        }

        liveVC.enableInteractPPT = featureConfigVC.interactPPTEnabled()
        liveVC.useNewSmallboard = featureConfigVC.newSmallboardEnabled()
        liveVC.enableLiveSign = featureConfigVC.liveSignEnabled()
        liveVC.enableLiveOfflineSign = featureConfigVC.liveOfflineSignEnabled()
        liveVC.recordingPreparationTip = featureConfigVC.recordingPreparationTip()
        liveVC.hideRecordingIndicator = featureConfigVC.hideRecordingIndicator()
        var toolBoxTypes = PureUpimeToolBoxType.none;
        if (featureConfigVC.classTestEnabled()) {
            toolBoxTypes = PureUpimeToolBoxType.classTest
        }
        if (featureConfigVC.timerEnabled()) {
            toolBoxTypes = PureUpimeToolBoxType(rawValue: toolBoxTypes.rawValue | PureUpimeToolBoxType.timer.rawValue)!
        }
        if (featureConfigVC.smallboardEnabled()) {
            toolBoxTypes = PureUpimeToolBoxType(rawValue: toolBoxTypes.rawValue | PureUpimeToolBoxType.smallBoard.rawValue)!
        }
        if (featureConfigVC.redPackageEnabled()) {
            toolBoxTypes = PureUpimeToolBoxType(rawValue: toolBoxTypes.rawValue | PureUpimeToolBoxType.redPacket.rawValue)!
        }
        if (featureConfigVC.responderEnabled()) {
            toolBoxTypes = PureUpimeToolBoxType(rawValue: toolBoxTypes.rawValue | PureUpimeToolBoxType.responder.rawValue)!
        }
        if (featureConfigVC.diceEnabled()) {
            toolBoxTypes = PureUpimeToolBoxType(rawValue: toolBoxTypes.rawValue | PureUpimeToolBoxType.dice.rawValue)!
        }
        liveVC.toolBoxTypes = toolBoxTypes

        if let env = UserDefaults.standard.string(forKey: UserDefaultsKey.PLASOENV) {
            liveVC.host = "https://\(env.lowercased()).plaso.cn"
            liveVC.fallbackHosts = ["https://\(env.lowercased())-t.plaso.cn"]
        } else {
            liveVC.host = "https://www.plaso.cn"
        }
        
        let watermark = featureConfigVC.wartermark()
        if watermark.count > 0 {
            liveVC.waterMark = watermark
        }
        
        if featureConfigVC.wartermarkSize() > 0 {
            liveVC.waterMarkSize = featureConfigVC.wartermarkSize()
        }
        
        if featureConfigVC.wartermarkOpacity() > 0 {
            liveVC.waterMarkOpacity = featureConfigVC.wartermarkOpacity()
        }
        
        liveVC.waterMarkDynamic = featureConfigVC.watermarkDynamicEnabled()
        liveVC.supportUndo = featureConfigVC.undoEnabled()
        liveVC.supportHighlighter = featureConfigVC.highLighter()

        if let remindTime = basicConfigVC.remindTime() {
            liveVC.endRemindTime = Int(remindTime.timeIntervalSince1970)
        }

        let redPackageLimit = featureConfigVC.redPackageLimit()
        if redPackageLimit > 0 {
            liveVC.redPacketLimit = Int32(redPackageLimit)
        }

        let permission = basicConfigVC.meetingPermission()
        if permission > 0 {
            liveVC.defaultPermission = Int32(permission)
        }
        
        liveVC.supportSelect = featureConfigVC.toolBarEnabled()
        liveVC.mobileTeaching = featureConfigVC.mobileTeachingEnabled()
        liveVC.auxiliaryCamera = featureConfigVC.mobileTeachingEnabled() ? featureConfigVC.auxiliaryCameraEnabled() : false
        liveVC.pptType = Int32(featureConfigVC.pptType().rawValue)

        let inviteCode = featureConfigVC.inviteCode()
        let inviteURL = featureConfigVC.inviteURL()
        if !inviteCode.isEmpty, !inviteURL.isEmpty {
            let invite = UpimeInviteCode()
            invite.inviteCode = inviteCode
            invite.inviteURLString = inviteURL
            liveVC.inviteCode = invite
        }

        let platform = featureConfigVC.platform()
        if !platform.isEmpty {
            liveVC.platform = platform
        }

        liveVC.residentCamera = featureConfigVC.residentCameraEnabled()

        let to = WebviewObject()
        to.type = 2
        //to.message = "lalal"
        //to.url = "https://www.qq.com"

        let to2 = WebviewObject()
        to2.type = 1
        to2.message = "lalal"
        //to2.url = "https://www.sina.com"

        liveVC.webviewList = [to,to2]
        
        liveVC.liveConnect = featureConfigVC.liveconnectEntry()
        liveVC.shouldOpenCamera = featureConfigVC.liveconnectCamera()
        liveVC.enableSaveDocIndex = featureConfigVC.enableSaveDocIndex()
        liveVC.enableSignInLocation = featureConfigVC.enableSignInLocation()
        liveVC.enableVote = featureConfigVC.enableVote()
        liveVC.enableBrowser = featureConfigVC.browserEnabled()
        liveVC.enableStarShow = featureConfigVC.enableStarShow()
        liveVC.showStudentClassElapsedTime = featureConfigVC.showStudentClassElapsedTime()
        liveVC.enableRecallMsg = featureConfigVC.enableRecallMsg()
        liveVC.enableCtlANS = featureConfigVC.enableCtlANS()
        liveVC.shouldShowTeacherMember = featureConfigVC.shouldShowTeacherMember()
        liveVC.shouldShowAssistantMember = featureConfigVC.shouldShowAssistantMember()
        liveVC.enableSaveBoard = featureConfigVC.saveBoardEnabled()
        liveVC.canShareBoardToHistory = featureConfigVC.shareBoardToHistoryEnabled()
        
        let groupInfo = UpimeIsolatedGroup()
        groupInfo.groupIDs = ["1","2"]
        groupInfo.groupUserCount = 5
        groupInfo.classUserCount = 10
        liveVC.isolatedGroup = groupInfo
        
        DispatchQueue.main.async {
            self.present(liveVC, animated: true, completion: nil)
        }
    }
    
    private func generateQuery() -> String {
        /*
         var MEDIA_TYPE={
             AUDIO    : 1 << 0,//音频互动课堂
             VIDEO    : 1 << 1,//视频互动课堂
             LIVE     : 1 << 2,//直播
             NOUPIME  : 1 << 3,//桌面
             SEPARATED: 1 << 4,//线下头像窗口分离课堂;
             PLATFORM: 1<< 5,//推流至第三方
             MEETING: 1 << 6,//会议直播，数据来源三方推送
             SERIES : 1 << 7,//系列，表示多场次的直播
             STORAGE: 1 << 8, // 存储

             WISDOM: 18,//智慧课堂，使用VIDEO | SEPARATED
             // 废弃
             LIVE_AUDIO : 5,//建议不使用，位|运算实现 1|4
             LIVE_VIDEO : 6,//建议不使用 2|4
             REAL_CAMERA : 15,//建议不使用 1|4
         }
         */
        let beginTime = Int(Date().timeIntervalSince1970)
        var parameters: [String : Any] = [:]
        parameters["beginTime"] = beginTime
        parameters["groupUserCount"] = 3
        parameters["validTime"] = 10800
        parameters["d_lowLatencyClass"] = featureConfigVC.enableLowLatencyClass() ? 1 : 0
        if featureConfigVC.liveEnabled() {
            parameters["videoStream"] = 6
            if featureConfigVC.commentLiveEnabled() {
                parameters["classOption"] = 16
            }
        }

        for vc in viewControllers {
            let dic = vc.configInfoParameter()
            parameters.appendDic(dic)
        }

        if PlasoIntegrationStore.shared.sessionActive && PlasoIntegrationStore.shared.enableFilePreload {
            parameters["d_preload"] = 1
        }
        
        print(parameters)
        var query  = Tool.sign(params: parameters)

        let customAddress = featureConfigVC.customAddress()
        if customAddress.count > 0 {
            if customAddress.firstIndex(of: "?") != nil {
                query = customAddress + "&" + query
            } else {
                query = customAddress + "?" + query
            }
        }

        return query
    }

}

extension LiveConfigViewController: PlasoFlutterDelegate {
    func plasoFlutterDisposed() {
        DispatchQueue.main.async {
            PlasoStyleUpimeClient.dispose();
        }
    }
}

extension LiveConfigViewController: TextFieldDelegate, UpimeLiveDelegate, UpimeEditorDelegate, PlasoCloudDiskTableViewControllerDelegate, UpimeBrowserCategoriesDelegate {
    
    //-------------------------UpimeEditorDelegate-----------------------------
    /*! @brief 获取签名字符串
     *
     * 当 SDK 在进行一些访问服务器调用的操作时，需要对 http 调用进行签名，出于数据安
     全的考虑，不要 SDK Client 传入 AccessKey 和 SecretKey，只需要 SDK Client 实现该方法，将传入的 Query 参数进行签名，通过 SignCallback 返回即可。保证了 SDK Client 对 Key 的安全性。Query 签名要求请参考签名说明
     *
     * @param upimeEditorVC 当前的ViewController
     * @param params 签名所需的参数
     * @param completion 完成签名后，调用该 Block 将结果返回 SDK
     */
    func upimeEditorVC(_ upimeEditorVC: UIViewController & UpimeEditorProtocol, getSignQueryByParams params: [AnyHashable : Any], completion: @escaping (String?) -> Void) {
        print("params is \(params)")
        var infoDic = params
        infoDic["appId"] = UserDefaults.standard.string(forKey: UserDefaultsKey.PLASOAPPID) ?? ""
        infoDic["validBegin"] = Int(Date().timeIntervalSince1970)
        infoDic["validTime"] = 120
        guard let info = infoDic as? [String: Any] else {
            completion(nil)
            return
        }
        let sign = Tool.sign(params: info)
        completion(sign)
    }
    
    func upimeVC(_ upimeVC: UIViewController & UpimeProtocol, getExtFileName info: [Any], result: @escaping (String) -> Void) {
        CloudDiskPreParseHelper.resolveGetExtFileName(from: info, result: result)
    }
    
    func upimeVC(_ upimeVC: UIViewController & UpimeProtocol, getPreloadFiles result: @escaping ([Any]?) -> Void) {
        guard PlasoIntegrationStore.shared.sessionActive && PlasoIntegrationStore.shared.enableFilePreload else {
            PlasoDemoDebugLog.action("Live", "getPreloadFiles -> nil (preload off)")
            result(nil)
            return
        }
        let raw = PlasoIntegrationStore.shared.preloadListJson.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            PlasoDemoDebugLog.action("Live", "getPreloadFiles -> nil (empty JSON)")
            result(nil)
            return
        }
        guard let parsed = PlasoPreloadListSupport.parseManualListJson(raw) else {
            PlasoDemoDebugLog.result("Live", success: false, detail: "getPreloadFiles parse JSON failed raw=\(raw)")
            result(nil)
            return
        }
        let list = PlasoPreloadListSupport.normalizeForSdk(parsed)
        PlasoDemoDebugLog.action("Live", "getPreloadFiles -> \(list.isEmpty ? "nil" : String(describing: list))")
        result(list.isEmpty ? nil : list)
    }

    func upimeVC(_ upimeVC: UIViewController & UpimeProtocol, getPreParseFileName info: [Any], suffix: String, result: @escaping (String) -> Void) {
        guard PlasoIntegrationStore.shared.sessionActive else {
            // 非 Plaso 会话：沿用对外 Demo 原有的预解析实现
            CloudDiskPreParseHelper.resolveGetPreParseFileName(info: info, suffix: suffix, result: result)
            return
        }
        guard info.count > 1, let extFileId = info[1] as? [String: Any] else {
            return
        }

        func extractId(from value: Any?) -> String? {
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

        guard let id = extractId(from: extFileId) else {
            PlasoDemoDebugLog.result("Live", success: false, detail: "getPreParseFileName no file id info=\(info)")
            return
        }

        let fileName = "_i\(suffix)"
        let plasoChannel = true // 上面 guard 已保证 Plaso 会话
        let httpPath = PlasoPreparseClient.buildParsedUrl(fileId: id, suffix: fileName)
        PlasoDemoDebugLog.action(
            "Live",
            "getPreParseFileName plaso=\(plasoChannel) fileId=\(id) suffix=\(fileName) url=\(httpPath)"
        )

        let headers: HTTPHeaders = ["Accept": "application/json"]
        let requestId = String(UUID().uuidString.prefix(8))
        let start = Date()
        PlasoDemoDebugLog.httpRequest(requestId: requestId, method: "GET", url: httpPath)

        AF.request(httpPath, headers: headers).responseDecodable(of: PlasoParsedUrlResp.self) { response in
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            let bodyData = response.data
            PlasoDemoDebugLog.httpResponse(
                requestId: requestId,
                url: httpPath,
                status: response.response?.statusCode,
                bytes: bodyData?.count ?? 0,
                body: bodyData,
                error: response.error,
                elapsedMs: ms
            )
            switch response.result {
            case .success(let parsedResponse):
                if parsedResponse.success, let realUrl = parsedResponse.url {
                    PlasoDemoDebugLog.result("Live", success: true, detail: "parsed-url resolved=\(realUrl)")
                    DispatchQueue.main.async {
                        result(realUrl)
                    }
                } else {
                    PlasoDemoDebugLog.result(
                        "Live",
                        success: false,
                        detail: "parsed-url success=\(parsedResponse.success) url=\(parsedResponse.url ?? "nil")"
                    )
                }
            case .failure(let error):
                PlasoDemoDebugLog.result("Live", success: false, detail: "parsed-url decode/transport \(error.localizedDescription)")
            }
        }
    }
    
    
    func liveVC(_ liveVC: UIViewController & UpimeLiveProtocol, startScanCode scene: String, params: String, success: @escaping (String, String) -> Void, failed: @escaping (String, String) -> Void) {
        
        print("startScanCode scene:\(scene) params:\(params)")
        let controller = UIViewController()
        controller.view.backgroundColor = .yellow
        
        
        liveVC.present(controller, animated: true) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                controller.dismiss(animated: true) {
                    print("模拟关闭")
                    success(scene,"testcode")
                }
            }
        }
    }
    
    /// 获取可打开的网页地址
    func liveVC(_ liveVC: UIViewController & UpimeLiveProtocol, getWebviewUrl type: Int32, result: @escaping (String) -> Void) {
        
        let urls = ["https://dev.plaso.cn/static/yxt/?appType=teachingMaterial&token=ptt3-1-ptt3wls-8bd3c8c3dc7f417988bed2ce19baeed8-5.17.700-ANDROID-plaso&androidVersion=5.17.700&platform=plaso"]//"https://www.qq.com",
        let url = urls.randomElement()
        print("open url: \(url!)")
        result(url!)
    }

    @objc func liveVC(_ liveVC: UIViewController & UpimeLiveProtocol, onFetchCategories result: @escaping (Any?) -> Void) {
        guard !BrowserHomeCustomDataStore.shared.loadLists().isEmpty else {
            result(PlasoBrowserHomeFetchPayload.skipped().encode())
            return
        }
        let categories = featureConfigVC.browserCustomHomeCategories()
        result(PlasoBrowserHomeFetchPayload.successPayload(withCategories: categories, favorites: []).encode())
    }

    func liveVC(_ liveVC: UIViewController & UpimeLiveProtocol, onLiveClassReadyWithEvent event: [AnyHashable: Any]?) {
        liveVC.updateProhibitedWords(["违禁词1", "违禁词2"])
    }
    
    
    //-------------------------UpimeEditorDelegate----------------------------------
    
    func upimeShowCloudDisk(_ upimeEditorVC: UIViewController & UpimeEditorProtocol) {
        if let vc = upimeEditorVC.presentedViewController {
            vc.dismiss(animated: true, completion: nil)
        }
        presentCloudDisk(from: upimeEditorVC)
    }
    
    func upimeShowCloudDisk(_ upimeEditorVC: UIViewController & UpimeEditorProtocol, checkAi: Bool) {
        if let vc = upimeEditorVC.presentedViewController {
            vc.dismiss(animated: true, completion: nil)
        }
        presentCloudDisk(from: upimeEditorVC)
    }

    private func presentCloudDisk(from upimeEditorVC: UIViewController & UpimeEditorProtocol) {
        if PlasoIntegrationStore.shared.sessionActive, let liveVC = self.liveVC {
            let cdVC = PlasoCloudDiskPlasoViewController()
            cdVC.liveEditor = liveVC
            let nav = UINavigationController(rootViewController: cdVC)
            upimeEditorVC.present(nav, animated: true)
            return
        }
        let cdVC = PlasoCloudDiskTableViewController.init()
        cdVC.delegate = self
        let nav = UINavigationController.init(rootViewController: cdVC)
        upimeEditorVC.present(nav, animated: true, completion: nil)
    }
    
    func upimeVC(onClosed upimeVC: UIViewController & UpimeProtocol, meetingID: String, code: Int) {
        PlasoIntegrationStore.shared.endLiveSession()
        upimeVC.dismiss(animated: true, completion: nil)
    }
    
    //----------------------CloudDiskViewControllerDelegate----------------------------
    
    func cloudDiskTableViewControllerDidSelectFile(file: [String : AnyObject]) {
        CloudDiskPreParseHelper.prepareUpimeFileForInsert(
            from: file,
            openFileMode: featureConfigVC.fileDisplayMode(),
            pptTypeForPPT: { [weak self] in
                self?.featureConfigVC.pptType() ?? .PPT
            }
        ) { [weak self] upimeFile in
            CloudDiskPreParseHelper.dismissCloudDiskThenInsert(on: self?.liveVC, upimeFile: upimeFile) { file in
                self?.liveVC?.insert(file)
            }
        }
    }
    
    func liveVCShouldSendLog(_ liveVC: UIViewController & UpimeLiveProtocol) -> Bool {
        print("Callback bug report")
        return true
    }
    
    //----------------------UITextFieldDelegate----------------------------
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        self.view.endEditing(true)
    }
    
    
    
}


