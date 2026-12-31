//
//  FeatureConfigViewController.swift
//  PlasoSdkDemoForiOS
//
//  Created by 徐丹阳 on 2022/12/13.
//

import UIKit
import Eureka

class FeatureConfigViewController: BaseConfigViewController {
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        setupUI()
    }
    
    private func setupUI() {
        form
        +++ Section("水印功能")
        <<< SwitchRow("watermark_enabled") {
            $0.title = "开启水印"
            $0.value = false
        }
        <<< TextRow(RowTag.WATERMARK) {
            $0.title = "水印文字"
            $0.hidden = "$watermark_enabled == false"
            $0.placeholder = "请输入水印文字"
        }
        <<< IntRow(RowTag.WATERMARKSIZE) {
            $0.title = "水印大小"
            $0.hidden = "$watermark_enabled == false"
            $0.placeholder = "请输入水印大小"
        }
        <<< IntRow(RowTag.WATERMARKOPACITY) {
            $0.title = "水印透明度"
            $0.hidden = "$watermark_enabled == false"
            $0.placeholder = "请输入水印透明度"
        }
        <<< SwitchRow(RowTag.WATERMARKDYNAMIC) {
            $0.title = "动态水印"
            $0.value = false
            $0.hidden = "$watermark_enabled == false"
        }

        +++ Section("PPT")
        <<< ActionSheetRow<String>(RowTag.NEWPPT) {
            $0.title = "PPT类型"
            $0.selectorTitle = "选择PPT解析类型"
            $0.options = ["微软模式", "大西模式"]
            $0.value = "微软模式"
        }.onPresent { from, to in
            to.popoverPresentationController?.permittedArrowDirections = .up
        }

        +++ Section("功能")
        <<< ActionSheetRow<String>(RowTag.FILETYPE) {
            $0.title = "打开文件方式"
            $0.selectorTitle = "选择打开文件方式"
            $0.options = ["窗口模式", "图片模式"]
            $0.value = "窗口模式"
        }.onPresent { from, to in
            to.popoverPresentationController?.permittedArrowDirections = .up
        }
        <<< SwitchRow(RowTag.FILE_PRELOAD_ENABLED) {
            $0.title = "preload 预加载"
            $0.value = UserDefaults.standard.bool(forKey: RowTag.FILE_PRELOAD_ENABLED)
        }.onChange { row in
            UserDefaults.standard.set(row.value ?? false, forKey: RowTag.FILE_PRELOAD_ENABLED)
        }

        <<< TextAreaRow(RowTag.FILE_PRELOAD_JSON) {
            $0.title = "预加载清单 JSON"
            $0.placeholder = "[[targetPath, name, type], ...]"
            $0.textAreaHeight = .dynamic(initialTextViewHeight: 100)
            $0.value = UserDefaults.standard.string(forKey: RowTag.FILE_PRELOAD_JSON) ?? ""
            $0.hidden = Condition(stringLiteral: "$\(RowTag.FILE_PRELOAD_ENABLED) == false")
        }.onChange { row in
            UserDefaults.standard.set(row.value ?? "", forKey: RowTag.FILE_PRELOAD_JSON)
        }

        <<< LabelRow(RowTag.FILE_PRELOAD_CATALOG) {
            $0.title = "资料中心"
            $0.hidden = Condition(stringLiteral: "$\(RowTag.FILE_PRELOAD_ENABLED) == false")
        }.cellSetup { cell, _ in
            cell.accessoryType = .disclosureIndicator
            cell.selectionStyle = .gray
            cell.height = { isIphone() ? 50 : 60 }
        }.onCellSelection { [weak self] _, _ in
            self?.openPreloadCatalog()
        }

        // 独立开关，不依赖 preload：控制学生是否显示资料中心入口并支持插入文件
        <<< SwitchRow(RowTag.SUPPORT_STUDENT_CLOUD_BOX) {
            $0.title = "允许学生打开资料中心"
            $0.value = UserDefaults.standard.bool(forKey: RowTag.SUPPORT_STUDENT_CLOUD_BOX)
        }.onChange { row in
            UserDefaults.standard.set(row.value ?? false, forKey: RowTag.SUPPORT_STUDENT_CLOUD_BOX)
        }
        <<< SwitchRow(RowTag.SENDMESSAGEENABLED) {
            $0.title = "允许发送消息"
            $0.value = true
        }
        <<< SwitchRow(RowTag.UNDOENABLED) {
            $0.title = "支持撤销"
            $0.value = false
        }
        <<< SwitchRow(RowTag.HighLIGHTER) {
            $0.title = "支持荧光笔"
            $0.value = false
        }
        <<< TextRow(RowTag.CONFIGKEY) {
            $0.title = "ConfigKey"
            $0.placeholder = "请输入ConfigKey"
        }
        <<< SwitchRow(RowTag.INTERACTPPTENABLED) {
            $0.title = "可交互PPT"
            $0.value = true
        }
        <<< SwitchRow(RowTag.UPLOADLOGENABLED) {
            $0.title = "允许上传日志"
            $0.value = true
        }
        <<< SwitchRow(RowTag.ENABLELOWLATENCY) {
            $0.title = "极速课堂"
            $0.value = false
        }
        <<< SwitchRow(RowTag.ENABLESAVEDOCINDEX) {
            $0.title = "允许保存文档页数索引"
            $0.value = true
        }
        <<< SwitchRow(RowTag.ENABLESIGNINLOCATION) {
            $0.title = "允许签到时获取定位"
            $0.value = true
        }
        <<< SwitchRow(RowTag.MEMBER_TEACHER) {
            $0.title = "老师显示成员列表"
            $0.value = true
        }
        <<< SwitchRow(RowTag.MEMBER_ASSISTANT) {
            $0.title = "助教显示成员列表"
            $0.value = true
        }
        <<< SwitchRow(RowTag.LIVE) {
            $0.title = "直播"
            $0.value = false
        }
        <<< SwitchRow(RowTag.CommentLIVE) {
            $0.title = "评论直播"
            $0.value = false
        }
        <<< SwitchRow(RowTag.MOBILETEACHING) {
            $0.title = "移动授课"
            $0.value = false
        }
        <<< SwitchRow(RowTag.AUXILIARYCAMERA) {
            $0.title = "辅助摄像头"
            $0.value = true
            $0.hidden = "$MobileTeachingEnabled == false"
        }
        <<< SwitchRow(RowTag.LIVESIGNENABLED) {
            $0.title = "支持签到"
            $0.value = false
        }
        <<< SwitchRow(RowTag.LIVEOFFLINESIGNENABLED) {
            $0.title = "支持线下学生签到"
            $0.value = false
        }
        <<< SwitchRow(RowTag.ENABLERECALLMSG) {
            $0.title = "消息召回"
            $0.value = false
        }
        <<< TextRow(RowTag.RECORDINGPREPARETIP) {
            $0.title = "课堂录制准备中的提示，为空不展示"
            $0.placeholder = "输入提示内容"
        }
        <<< SwitchRow(RowTag.LIVECONNECT_ENABLE) {
            $0.title = "连麦进入"
            $0.value = false
        }
        <<< SwitchRow(RowTag.LIVECONNECT_CAMERA_ENABLE) {
            $0.title = "连麦开启摄像头"
            $0.value = false
        }
        <<< SwitchRow(RowTag.SHAREBOARDTOHISTORY) {
            $0.title = "分享板书至历史课堂"
            $0.value = true
        }
        
        +++ Section("工具栏")
        <<< SwitchRow(RowTag.TOOLBARENABLED) {
            $0.title = "支持工具栏选择"
            $0.value = true
        }
        <<< SwitchRow(RowTag.NEWTEACHINGAIDSENABLED) {
            $0.title = "新教具"
            $0.value = true
        }
        <<< SwitchRow(RowTag.NEWSMALLBOARD) {
            $0.title = "新小黑板"
            $0.value = true
        }
        <<< SwitchRow(RowTag.CLASSTEST) {
            $0.title = "添加随堂测"
            $0.value = true
        }
        <<< ActionSheetRow<String>(RowTag.NEWCLASSTEST) {
            $0.title = "支持新版随堂测"
            $0.selectorTitle = "选择新版随堂测类型"
            $0.options = ["不支持", "选择题", "填空题", "选择题+填空题"]
            $0.value = "不支持"
        }.onPresent { from, to in
            to.popoverPresentationController?.permittedArrowDirections = .up
        }
        <<< SwitchRow(RowTag.TIMERENABLED) {
            $0.title = "添加定时器"
            $0.value = true
            $0.hidden = Condition.function([RowTag.ENABLELOWLATENCY]) { form in
                (form.rowBy(tag: RowTag.ENABLELOWLATENCY) as? SwitchRow)?.value == true
            }
        }
        <<< SwitchRow(RowTag.SMALLBOARDENABLED) {
            $0.title = "添加小黑板"
            $0.value = true
        }
        <<< SwitchRow(RowTag.REDPACKAGE) {
            $0.title = "添加红包雨"
            $0.value = true
            $0.hidden = Condition.function([RowTag.ENABLELOWLATENCY]) { form in
                (form.rowBy(tag: RowTag.ENABLELOWLATENCY) as? SwitchRow)?.value == true
            }
        }
        <<< SwitchRow(RowTag.BROWSERENABLED) {
            $0.title = "添加浏览器"
            $0.value = true
        }
        <<< LabelRow(RowTag.BROWSERCUSTOMHOME) { row in
            row.title = "浏览器自定义列表"
            row.value = BrowserHomeCustomDataStore.shared.summary()
            row.hidden = "$BrowserEnabled == false"
        }.onCellSelection { [weak self] _, _ in
            self?.presentBrowserHomeEditor()
        }
        <<< SwitchRow(RowTag.RESPONDERENABLED) {
            $0.title = "添加抢答器"
            $0.value = true
            $0.hidden = Condition.function([RowTag.ENABLELOWLATENCY]) { form in
                (form.rowBy(tag: RowTag.ENABLELOWLATENCY) as? SwitchRow)?.value == true
            }
        }
        <<< SwitchRow(RowTag.DICEENABLED) {
            $0.title = "添加骰子"
            $0.value = true
            $0.hidden = Condition.function([RowTag.ENABLELOWLATENCY]) { form in
                (form.rowBy(tag: RowTag.ENABLELOWLATENCY) as? SwitchRow)?.value == true
            }
        }
        <<< SwitchRow(RowTag.VOTEENABLED) {
            $0.title = "添加投票"
            $0.value = false
        }
        <<< SwitchRow(RowTag.ENABLESTARSHOW) {
            $0.title = "是否展示积分排行榜"
            $0.value = false
        }
        <<< SwitchRow(RowTag.SHOWSTUDENTCLASSELAPSEDTIME) {
            $0.title = "学生端是否显示已开课文案"
            $0.value = false
        }
        <<< SwitchRow(RowTag.RESIDENTCAMERA) {
            $0.title = "常驻摄像头"
            $0.value = true
        }
        <<< SwitchRow(RowTag.SAVEBOARD) {
            $0.title = "保存板书"
            $0.value = true
        }
        <<< IntRow(RowTag.REDPACKAGELIMIT) {
            $0.title = "红包雨上限"
            $0.placeholder = "请输入红包雨个数上限"
        }
        <<< ActionSheetRow<String>(RowTag.OBJECTERASER) {
            $0.title = "对象擦类型"
            $0.selectorTitle = "选择对象擦类型"
            $0.options = ObjectEraserType.allCases.map { $0.displayText }
            $0.value = ObjectEraserType.pointErase.displayText
        }.onPresent { from, to in
            to.popoverPresentationController?.permittedArrowDirections = .up
        }
        <<< SwitchRow(RowTag.CLASSRECORDING) {
            $0.title = "开启云录制"
            $0.value = true
        }
        <<< SwitchRow(RowTag.HIDERECORDINGINDICATOR) {
            $0.title = "是否隐藏录制中文案"
            $0.value = false
        }
        
        +++ Section("")
        <<< TextRow(RowTag.INVITECODE) {
            $0.title = "邀请码"
            $0.placeholder = "请输入邀请码"
        }
        <<< TextRow(RowTag.INVITEURL) {
            $0.title = "邀请链接"
            $0.placeholder = "请输入邀请链接"
        }
        <<< TextRow(RowTag.PLATFORM) {
            $0.title = "平台方"
            $0.placeholder = "请输入平台方"
        }
        
        +++ Section("")
        <<< SwitchRow(RowTag.CUSTOMADDRESSENABLED) {
            $0.title = "自定义地址开关"
            $0.value = false
        }
        <<< TextRow(RowTag.CUSTOMADDRESS) {
            $0.title = "自定义地址"
            $0.value = "ws:192.168.3.56:9081"
            $0.hidden = "$CustomAddressEnabled == false"
        }
        
        +++ Section("其他")
        <<< SwitchRow(RowTag.CTLANSENABLED) {
            $0.title = "允许控制降噪(ANS)"
            $0.value = true
        }
    }
    
    override func configInfoParameter() -> [String : Any] {
        var dic: [String : Any] = [:]
        dic["vendorType"] = 2  // 声网 Agora
        dic["enableNewClassExam"] = newClassTestType()
        dic["d_enableObjectEraser"] = objectEraserType()
        dic["classRecording"] = classRecordingEnabled() ? 1 : 0
        return dic
    }
}

private extension FeatureConfigViewController {
    func openPreloadCatalog() {
        guard let liveConfig = parent as? LiveConfigViewController else {
            PlasoDemoDebugLog.result("Feature", success: false, detail: "openPreloadCatalog no LiveConfig parent")
            return
        }
        let meetingId = liveConfig.meetingIdForPreload()
        PlasoDemoDebugLog.action(
            "Feature",
            "openPreloadCatalog meetingId=\(meetingId) fileMode=\(fileDisplayMode())"
        )
        let catalog = PlasoPreloadCatalogViewController(
            meetingId: meetingId
        ) { [weak self] json in
            self?.applyFilePreloadJson(json)
        }
        liveConfig.navigationController?.pushViewController(catalog, animated: true)
    }

    func applyFilePreloadJson(_ json: String) {
        UserDefaults.standard.set(json, forKey: RowTag.FILE_PRELOAD_JSON)
        guard let row = form.rowBy(tag: RowTag.FILE_PRELOAD_JSON) as? TextAreaRow else { return }
        row.value = json
        row.updateCell()
        if let indexPath = row.indexPath {
            tableView?.reloadRows(at: [indexPath], with: .none)
        }
        PlasoDemoDebugLog.action("Feature", "applyFilePreloadJson len=\(json.count)")
    }
}

extension FeatureConfigViewController {

    func filePreloadEnabled() -> Bool {
        form.rowBy(tag: RowTag.FILE_PRELOAD_ENABLED)?.baseValue as? Bool ?? false
    }

    func supportStudentCloudBox() -> Bool {
        form.rowBy(tag: RowTag.SUPPORT_STUDENT_CLOUD_BOX)?.baseValue as? Bool ?? false
    }

    /// 将 TextArea 未失焦的编辑内容同步到 row / UserDefaults（不依赖资料中心回填）。
    func flushPreloadJsonFromEditor() {
        tableView?.endEditing(true)
        guard let row = form.rowBy(tag: RowTag.FILE_PRELOAD_JSON) as? TextAreaRow else { return }
        row.updateCell()
        let text = row.value ?? ""
        row.value = text
        UserDefaults.standard.set(text, forKey: RowTag.FILE_PRELOAD_JSON)
    }

    func filePreloadListJson() -> String {
        flushPreloadJsonFromEditor()
        return form.rowBy(tag: RowTag.FILE_PRELOAD_JSON)?.baseValue as? String ?? ""
    }
    
    func fileDisplayMode() -> UpimeOpenFileMode {
        let type = form.rowBy(tag: RowTag.FILETYPE)?.baseValue as? String ?? ""
        return type == "图片模式" ? .picture : .window
    }
    
    func sendMessageEnabled() -> Bool {
        return form.rowBy(tag: RowTag.SENDMESSAGEENABLED)?.baseValue as? Bool ?? true
    }
    
    func configKey() -> String {
        return form.rowBy(tag: RowTag.CONFIGKEY)?.baseValue as? String ?? ""
    }
    
    func newTeachingAidsEnabled() -> Bool {
        return form.rowBy(tag: RowTag.NEWTEACHINGAIDSENABLED)?.baseValue as? Bool ?? true
    }
    
    func interactPPTEnabled() -> Bool {
        return form.rowBy(tag: RowTag.INTERACTPPTENABLED)?.baseValue as? Bool ?? true
    }
    
    func uploadLogEnabled() -> Bool {
        return form.rowBy(tag: RowTag.UPLOADLOGENABLED)?.baseValue as? Bool ?? true
    }

    func enableLowLatencyClass() -> Bool {
        return form.rowBy(tag: RowTag.ENABLELOWLATENCY)?.baseValue as? Bool ?? false
    }
    
    func newSmallboardEnabled() -> Bool {
        return form.rowBy(tag: RowTag.NEWSMALLBOARD)?.baseValue as? Bool ?? true
    }
    
    func classTestEnabled() -> Bool {
        return form.rowBy(tag: RowTag.CLASSTEST)?.baseValue as? Bool ?? true
    }
    
    func newClassTestType() -> Int {
        let type = form.rowBy(tag: RowTag.NEWCLASSTEST)?.baseValue as? String ?? "不支持"
        switch type {
        case "选择题":
            return 1
        case "填空题":
            return 2
        case "选择题+填空题":
            return 3
        default:
            return 0
        }
    }
    
    func timerEnabled() -> Bool {
        return form.rowBy(tag: RowTag.TIMERENABLED)?.baseValue as? Bool ?? true
    }
    
    func smallboardEnabled() -> Bool {
        return form.rowBy(tag: RowTag.SMALLBOARDENABLED)?.baseValue as? Bool ?? true
    }
    
    func redPackageEnabled() -> Bool {
        return form.rowBy(tag: RowTag.REDPACKAGE)?.baseValue as? Bool ?? true
    }
    
    func browserEnabled() -> Bool {
        return form.rowBy(tag: RowTag.BROWSERENABLED)?.baseValue as? Bool ?? true
    }

    func browserCustomHomeCategories() -> [PlasoBrowserHomeCategoryModel] {
        BrowserHomeCustomDataStore.shared.sdkCategories()
    }
    
    func responderEnabled() -> Bool {
        return form.rowBy(tag: RowTag.RESPONDERENABLED)?.baseValue as? Bool ?? true
    }
    
    func diceEnabled() -> Bool {
        return form.rowBy(tag: RowTag.DICEENABLED)?.baseValue as? Bool ?? true
    }
    
    private func watermarkEnabled() -> Bool {
        return form.rowBy(tag: RowTag.WATERMARKENABLED)?.baseValue as? Bool ?? false
    }
    
    func wartermark() -> String {
        return watermarkEnabled() ? (form.rowBy(tag: RowTag.WATERMARK)?.baseValue as? String ?? "") : ""
    }
    
    func wartermarkSize() -> Double {
        return watermarkEnabled() ? Double(form.rowBy(tag: RowTag.WATERMARKSIZE)?.baseValue as? Int ?? 0) : 0
    }

    func wartermarkOpacity() -> Double {
        return watermarkEnabled() ? Double(form.rowBy(tag: RowTag.WATERMARKOPACITY)?.baseValue as? Int ?? 0) : 0
    }
    
    func watermarkDynamicEnabled() -> Bool {
        return watermarkEnabled() ? (form.rowBy(tag: RowTag.WATERMARKDYNAMIC)?.baseValue as? Bool ?? false) : false
    }
    
    func undoEnabled() -> Bool {
        return form.rowBy(tag: RowTag.UNDOENABLED)?.baseValue as? Bool ?? false
    }
    
    func highLighter() -> Bool {
        return form.rowBy(tag: RowTag.HighLIGHTER)?.baseValue as? Bool ?? false
    }
    
    func saveBoardEnabled() -> Bool {
        return form.rowBy(tag: RowTag.SAVEBOARD)?.baseValue as? Bool ?? true
    }
    
    func redPackageLimit() -> Int {
        return form.rowBy(tag: RowTag.REDPACKAGELIMIT)?.baseValue as? Int ?? 0
    }
    
    func objectEraserType() -> UInt {
        return ObjectEraserType.from(row: form.rowBy(tag: RowTag.OBJECTERASER))
    }
    
    func toolBarEnabled() -> Bool {
        return form.rowBy(tag: RowTag.TOOLBARENABLED)?.baseValue as? Bool ?? true
    }
    
    func residentCameraEnabled() -> Bool {
        return form.rowBy(tag: RowTag.RESIDENTCAMERA)?.baseValue as? Bool ?? true
    }
    
    func enableSaveDocIndex() -> Bool {
        return form.rowBy(tag: RowTag.ENABLESAVEDOCINDEX)?.baseValue as? Bool ?? true
    }
    
    func enableSignInLocation() -> Bool {
        return form.rowBy(tag: RowTag.ENABLESIGNINLOCATION)?.baseValue as? Bool ?? true
    }
    
    func enableVote() -> Bool {
        return form.rowBy(tag: RowTag.VOTEENABLED)?.baseValue as? Bool ?? false
    }
    
    func enableCtlANS() -> Bool {
        return form.rowBy(tag: RowTag.CTLANSENABLED)?.baseValue as? Bool ?? false
    }
    
    func shouldShowTeacherMember() -> Bool {
        return form.rowBy(tag: RowTag.MEMBER_TEACHER)?.baseValue as? Bool ?? true
    }
    
    func shouldShowAssistantMember() -> Bool {
        return form.rowBy(tag: RowTag.MEMBER_ASSISTANT)?.baseValue as? Bool ?? true
    }
    
    func enableStarShow() -> Bool {
        return form.rowBy(tag: RowTag.ENABLESTARSHOW)?.baseValue as? Bool ?? false
    }

    func showStudentClassElapsedTime() -> Bool {
        return form.rowBy(tag: RowTag.SHOWSTUDENTCLASSELAPSEDTIME)?.baseValue as? Bool ?? false
    }
    
    func hideRecordingIndicator() -> Bool {
        return form.rowBy(tag: RowTag.HIDERECORDINGINDICATOR)?.baseValue as? Bool ?? false
    }

    func classRecordingEnabled() -> Bool {
        return form.rowBy(tag: RowTag.CLASSRECORDING)?.baseValue as? Bool ?? true
    }

    func liveEnabled() -> Bool {
        return form.rowBy(tag: RowTag.LIVE)?.baseValue as? Bool ?? false
    }
    
    func commentLiveEnabled() -> Bool {
        return form.rowBy(tag: RowTag.CommentLIVE)?.baseValue as? Bool ?? false
    }
    
    func mobileTeachingEnabled() -> Bool {
        return form.rowBy(tag: RowTag.MOBILETEACHING)?.baseValue as? Bool ?? false
    }
    
    func auxiliaryCameraEnabled() -> Bool {
        return form.rowBy(tag: RowTag.AUXILIARYCAMERA)?.baseValue as? Bool ?? true
    }
    
    func liveSignEnabled() -> Bool {
        return form.rowBy(tag: RowTag.LIVESIGNENABLED)?.baseValue as? Bool ?? false
    }
    
    func liveOfflineSignEnabled() -> Bool {
        return form.rowBy(tag: RowTag.LIVEOFFLINESIGNENABLED)?.baseValue as? Bool ?? false
    }
    
    func enableRecallMsg() -> Bool {
        return form.rowBy(tag: RowTag.ENABLERECALLMSG)?.baseValue as? Bool ?? false
    }

    func recordingPreparationTip() -> String? {
        return form.rowBy(tag: RowTag.RECORDINGPREPARETIP)?.baseValue as? String
    }
    
    func liveconnectEntry() -> Bool {
        return form.rowBy(tag: RowTag.LIVECONNECT_ENABLE)?.baseValue as? Bool ?? false
    }
    
    func liveconnectCamera() -> Bool {
        return form.rowBy(tag: RowTag.LIVECONNECT_CAMERA_ENABLE)?.baseValue as? Bool ?? false
    }
    
    func shareBoardToHistoryEnabled() -> Bool {
        return form.rowBy(tag: RowTag.SHAREBOARDTOHISTORY)?.baseValue as? Bool ?? true
    }
    
    func inviteCode() -> String {
        return form.rowBy(tag: RowTag.INVITECODE)?.baseValue as? String ?? ""
    }
    
    func inviteURL() -> String {
        return form.rowBy(tag: RowTag.INVITEURL)?.baseValue as? String ?? ""
    }
    
    func platform() -> String {
        return form.rowBy(tag: RowTag.PLATFORM)?.baseValue as? String ?? ""
    }
    
    func customAddress() -> String {
        let enabled = form.rowBy(tag: RowTag.CUSTOMADDRESSENABLED)?.baseValue as? Bool ?? false
        return enabled ? (form.rowBy(tag: RowTag.CUSTOMADDRESS)?.baseValue as? String ?? "") : ""
    }
    
    func pptType() -> UpimeFileType {
        let ppt = form.rowBy(tag: RowTag.NEWPPT)?.baseValue as? String ?? ""
        switch ppt {
        case "大西模式":
            return UpimeFileType.NEW_PPT
        default:
            return UpimeFileType.PPT
        }
    }

    func refreshBrowserCustomHomeSummary() {
        guard let row = form.rowBy(tag: RowTag.BROWSERCUSTOMHOME) as? LabelRow else {
            return
        }
        row.value = BrowserHomeCustomDataStore.shared.summary()
        row.updateCell()
    }

    private func presentBrowserHomeEditor() {
        let editor = BrowserHomeCustomListEditorViewController(lists: BrowserHomeCustomDataStore.shared.loadLists())
        editor.onSave = { [weak self] lists in
            BrowserHomeCustomDataStore.shared.saveLists(lists)
            self?.refreshBrowserCustomHomeSummary()
        }
        let nav = UINavigationController(rootViewController: editor)
        present(nav, animated: true)
    }
}
