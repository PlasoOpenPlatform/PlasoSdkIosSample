import UIKit
import UniformTypeIdentifiers

/// Demo 资料中心：预解析文件列表、上传与多选回填。
final class PlasoPreloadCatalogViewController: UITableViewController, UIDocumentPickerDelegate {
    /// 与 PLASO_PREPARSE_CLIENT_GUIDE / 服务端一致：仅这些后缀可上传预解析。
    private static let allowedUploadExtensions: Set<String> = [
        "pdf", "ppt", "pptx", "doc", "docx", "xls", "xlsx",
    ]

    private let meetingId: String
    private let onConfirm: (String) -> Void

    private var records: [PlasoFileRecord] = []
    private var selectionMode = false
    private var selectedIds = Set<String>()
    private var isLoading = false
    private var isUploading = false

    private let footerBar = UIView()
    private let countLabel = UILabel()
    private let confirmButton = UIButton(type: .system)

    private let headerHintLabel: UILabel = {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        return label
    }()

    private let emptyStateLabel: UILabel = {
        let label = UILabel()
        label.text = "暂无文件\n可点左上角上传，或右上角刷新"
        label.font = .preferredFont(forTextStyle: .body)
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.numberOfLines = 0
        label.isHidden = true
        return label
    }()

    private lazy var selectBarButton = UIBarButtonItem(
        title: "选择",
        style: .plain,
        target: self,
        action: #selector(toggleSelectionMode)
    )

    private lazy var refreshBarButton = UIBarButtonItem(
        barButtonSystemItem: .refresh,
        target: self,
        action: #selector(refreshTapped)
    )

    private lazy var uploadBarButton = UIBarButtonItem(
        title: "上传",
        style: .plain,
        target: self,
        action: #selector(uploadTapped)
    )

    private lazy var loadingIndicator: UIActivityIndicatorView = {
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.hidesWhenStopped = true
        return spinner
    }()

    init(
        meetingId: String,
        onConfirm: @escaping (String) -> Void
    ) {
        self.meetingId = meetingId
        self.onConfirm = onConfirm
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        PlasoDemoDebugLog.action(
            "Catalog",
            "viewDidLoad meetingId=\(meetingId) baseURL=\(PlasoPreparseConfig.baseURL)"
        )
        title = "资料中心"
        navigationItem.leftBarButtonItem = uploadBarButton
        navigationItem.rightBarButtonItems = [selectBarButton, refreshBarButton]

        tableView.refreshControl = UIRefreshControl()
        tableView.refreshControl?.addTarget(self, action: #selector(refreshTapped), for: .valueChanged)

        setupTableHeader()
        setupFooterBar()
        setupEmptyState()
        updateHeaderHint()
        reloadCatalog(showErrors: true)
    }

    private func setupTableHeader() {
        let container = UIView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 44))
        headerHintLabel.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(headerHintLabel)
        NSLayoutConstraint.activate([
            headerHintLabel.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            headerHintLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            headerHintLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            headerHintLabel.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8),
        ])
        tableView.tableHeaderView = container
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // 列表 cell 会在 reload 后被加到 tableView 上层，需保证底栏始终在最上面
        view.bringSubviewToFront(footerBar)
        guard let header = tableView.tableHeaderView else { return }
        let width = tableView.bounds.width
        let fitting = header.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        if header.frame.height != fitting.height {
            header.frame.size.height = fitting.height
            tableView.tableHeaderView = header
        }
    }

    private func setupEmptyState() {
        emptyStateLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyStateLabel)
        NSLayoutConstraint.activate([
            emptyStateLabel.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            emptyStateLabel.centerYAnchor.constraint(equalTo: tableView.centerYAnchor, constant: -40),
            emptyStateLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            emptyStateLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),
        ])
    }

    private func setupFooterBar() {
        // 不透明背景，避免列表内容从底栏下透出
        footerBar.backgroundColor = UIColor.systemBackground
        footerBar.isOpaque = true
        footerBar.translatesAutoresizingMaskIntoConstraints = false
        footerBar.isHidden = true
        view.addSubview(footerBar)

        // 顶部分隔线
        let separator = UIView()
        separator.backgroundColor = UIColor.separator
        separator.translatesAutoresizingMaskIntoConstraints = false
        footerBar.addSubview(separator)

        countLabel.font = .systemFont(ofSize: 15)
        countLabel.text = "已选 0 个"
        countLabel.textColor = .label
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        footerBar.addSubview(countLabel)

        confirmButton.setTitle("确定", for: .normal)
        confirmButton.setTitleColor(.white, for: .normal)
        confirmButton.setTitleColor(UIColor.white.withAlphaComponent(0.6), for: .disabled)
        confirmButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        confirmButton.backgroundColor = .systemGray3
        confirmButton.layer.cornerRadius = 8
        confirmButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 24, bottom: 0, right: 24)
        confirmButton.addTarget(self, action: #selector(confirmTapped), for: .touchUpInside)
        confirmButton.isEnabled = false
        confirmButton.translatesAutoresizingMaskIntoConstraints = false
        confirmButton.setContentHuggingPriority(.required, for: .horizontal)
        confirmButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        footerBar.addSubview(confirmButton)

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            // 当前页是 UITableViewController：底栏必须贴 frameLayoutGuide（固定在可视区域），
            // 否则会跟随列表内容滚动；并延伸到底部安全区之下，背景不留空
            footerBar.leadingAnchor.constraint(equalTo: tableView.frameLayoutGuide.leadingAnchor),
            footerBar.trailingAnchor.constraint(equalTo: tableView.frameLayoutGuide.trailingAnchor),
            footerBar.bottomAnchor.constraint(equalTo: tableView.frameLayoutGuide.bottomAnchor),

            separator.leadingAnchor.constraint(equalTo: footerBar.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: footerBar.trailingAnchor),
            separator.topAnchor.constraint(equalTo: footerBar.topAnchor),
            separator.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            // 内容区固定 52 高，位于底部安全区之上；左侧个数、右侧确定，各自贴边
            countLabel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            countLabel.centerYAnchor.constraint(equalTo: confirmButton.centerYAnchor),
            countLabel.trailingAnchor.constraint(lessThanOrEqualTo: confirmButton.leadingAnchor, constant: -12),

            confirmButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            confirmButton.topAnchor.constraint(equalTo: footerBar.topAnchor, constant: 8),
            confirmButton.heightAnchor.constraint(equalToConstant: 36),
            confirmButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -8),
            confirmButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 88),
        ])
    }

    private func updateHeaderHint() {
        let mid = meetingId.trimmingCharacters(in: .whitespaces)
        let formats = Self.allowedUploadExtensions.sorted().map { ".\($0)" }.joined(separator: " ")
        let apiLine: String
        if mid.isEmpty {
            apiLine = "Plaso 课件库 · 上传仅存库"
        } else {
            apiLine = "Plaso 课件库 · 课堂 \(mid) · 选择确定后绑定"
        }
        headerHintLabel.text = "\(apiLine)\n上传仅支持预解析格式：\(formats)"
    }

    @objc private func refreshTapped() {
        PlasoDemoDebugLog.action("Catalog", "user refresh")
        reloadCatalog(showErrors: true)
    }

    @objc private func uploadTapped() {
        guard !isUploading else { return }
        PlasoDemoDebugLog.action("Catalog", "user upload tap")
        presentDocumentPicker()
    }

    private func presentDocumentPicker() {
        if #available(iOS 14.0, *) {
            let types = Self.allowedUploadUTTypes()
            let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
            picker.delegate = self
            picker.allowsMultipleSelection = false
            present(picker, animated: true)
        } else {
            let picker = UIDocumentPickerViewController(
                documentTypes: Self.allowedUploadDocumentTypesLegacy(),
                in: .import
            )
            picker.delegate = self
            present(picker, animated: true)
        }
    }

    @available(iOS 14.0, *)
    private static func allowedUploadUTTypes() -> [UTType] {
        var result: [UTType] = [.pdf]
        var seen = Set<String>()
        for ext in allowedUploadExtensions where ext != "pdf" {
            guard let type = UTType(filenameExtension: ext),
                  seen.insert(type.identifier).inserted else { continue }
            result.append(type)
        }
        return result
    }

    private static func allowedUploadDocumentTypesLegacy() -> [String] {
        [
            "com.adobe.pdf",
            "com.microsoft.powerpoint.ppt",
            "org.openxmlformats.presentationml.presentation",
            "com.microsoft.word.doc",
            "org.openxmlformats.wordprocessingml.document",
            "com.microsoft.excel.xls",
            "org.openxmlformats.spreadsheetml.sheet",
        ]
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        uploadPickedFile(at: url)
    }

    @available(iOS, deprecated: 11.0)
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentAt url: URL) {
        uploadPickedFile(at: url)
    }

    /// 立刻复制到 App 临时目录，避免 Inbox / 文件提供方路径在弹窗或缩略图异常后不可读。
    private func stageFileForUpload(from pickedURL: URL) throws -> (stagingURL: URL, displayName: String) {
        let displayName = pickedURL.lastPathComponent
        let accessed = pickedURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { pickedURL.stopAccessingSecurityScopedResource() }
        }
        let ext = (displayName as NSString).pathExtension
        let safeExt = ext.isEmpty ? "bin" : ext
        let stagingURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("plaso-upload-\(UUID().uuidString)", isDirectory: false)
            .appendingPathExtension(safeExt)
        if FileManager.default.fileExists(atPath: stagingURL.path) {
            try FileManager.default.removeItem(at: stagingURL)
        }
        try FileManager.default.copyItem(at: pickedURL, to: stagingURL)
        PlasoDemoDebugLog.action(
            "Catalog",
            "stageFile picked=\(pickedURL.path) -> staging=\(stagingURL.path) displayName=\(displayName)"
        )
        return (stagingURL, displayName)
    }

    private func uploadPickedFile(at url: URL) {
        PlasoDemoDebugLog.action("Catalog", "document picked url=\(url.path)")
        let ext = url.pathExtension.lowercased()
        guard Self.allowedUploadExtensions.contains(ext) else {
            PlasoDemoDebugLog.result(
                "Catalog",
                success: false,
                detail: "rejected extension .\(ext), allowed=\(Self.allowedUploadExtensions.sorted())"
            )
            showAlert(
                title: "不支持的文件类型",
                message: "仅支持：\(Self.allowedUploadExtensions.sorted().map { ".\($0)" }.joined(separator: " "))"
            )
            return
        }
        let staged: (stagingURL: URL, displayName: String)
        do {
            staged = try stageFileForUpload(from: url)
        } catch {
            PlasoDemoDebugLog.result("Catalog", success: false, detail: "stageFile \(error.localizedDescription)")
            showAlert(title: "无法读取文件", message: error.localizedDescription)
            return
        }
        performUpload(
            fileURL: staged.stagingURL,
            fileName: staged.displayName,
            deleteStagingWhenDone: true
        )
    }

    private func performUpload(
        fileURL: URL,
        fileName: String,
        deleteStagingWhenDone: Bool
    ) {
        PlasoDemoDebugLog.action(
            "Catalog",
            "performUpload file=\(fileName) path=\(fileURL.path)"
        )
        setUploading(true)
        PlasoPreparseClient.uploadFile(fileURL: fileURL, fileName: fileName) { [weak self] result in
            guard let self else { return }
            let cleanup = {
                if deleteStagingWhenDone {
                    try? FileManager.default.removeItem(at: fileURL)
                }
            }
            switch result {
            case .failure(let error):
                cleanup()
                DispatchQueue.main.async {
                    self.setUploading(false)
                    self.showAlert(title: "上传失败", message: error.localizedDescription)
                }
            case .success(let fileId):
                cleanup()
                DispatchQueue.main.async {
                    self.setUploading(false)
                    self.showToast("已上传")
                    PlasoDemoDebugLog.result("Catalog", success: true, detail: "upload fileId=\(fileId)")
                    self.reloadCatalog(showErrors: true)
                }
            }
        }
    }

    private func setUploading(_ uploading: Bool) {
        isUploading = uploading
        uploadBarButton.isEnabled = !uploading
        if uploading {
            navigationItem.titleView = loadingIndicator
            loadingIndicator.startAnimating()
        } else {
            loadingIndicator.stopAnimating()
            navigationItem.titleView = nil
        }
    }

    private func setLoading(_ loading: Bool) {
        isLoading = loading
        refreshBarButton.isEnabled = !loading
        if loading {
            if tableView.refreshControl?.isRefreshing != true {
                tableView.refreshControl?.beginRefreshing()
            }
        } else {
            tableView.refreshControl?.endRefreshing()
        }
    }

    private func reloadCatalog(showErrors: Bool) {
        guard !isLoading else { return }
        PlasoDemoDebugLog.action("Catalog", "reloadCatalog showErrors=\(showErrors)")
        setLoading(true)
        let apply: (Result<[PlasoFileRecord], Error>) -> Void = { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.setLoading(false)
                switch result {
                case .success(let list):
                    self.records = list
                    self.tableView.reloadData()
                    self.emptyStateLabel.isHidden = !list.isEmpty
                    PlasoDemoDebugLog.result("Catalog", success: true, detail: "reload records=\(list.count)")
                case .failure(let error):
                    self.records = []
                    self.tableView.reloadData()
                    self.emptyStateLabel.isHidden = false
                    PlasoDemoDebugLog.result("Catalog", success: false, detail: "reload \(error.localizedDescription)")
                    if showErrors {
                        self.showAlert(title: "加载失败", message: error.localizedDescription)
                    }
                }
            }
        }
        PlasoPreparseClient.fetchPlasoFileList(completion: apply)
    }

    @objc private func toggleSelectionMode() {
        selectionMode.toggle()
        PlasoDemoDebugLog.action("Catalog", "selectionMode=\(selectionMode)")
        selectBarButton.title = selectionMode ? "取消" : "选择"
        if !selectionMode {
            selectedIds.removeAll()
        }
        updateFooter()
        tableView.reloadData()
    }

    private func recordKey(_ record: PlasoFileRecord) -> String {
        record.id.isEmpty ? record.targetPath : record.id
    }

    private func isSelectable(_ record: PlasoFileRecord) -> Bool {
        guard record.status.lowercased() == "completed" else { return false }
        guard !record.targetPath.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        return pickItem(for: record) != nil
    }

    private func pickItem(for record: PlasoFileRecord) -> PlasoPreloadPickItem? {
        let ext = (record.title as NSString).pathExtension.lowercased()
        guard let layer = PlasoPreloadListSupport.mapExtToPreloadFileType(ext) else {
            return nil
        }
        return PlasoPreloadPickItem(title: record.title, targetPath: record.targetPath, layerType: layer)
    }

    private func updateFooter() {
        let count = selectedIds.count
        countLabel.text = "已选 \(count) 个"
        confirmButton.isEnabled = selectionMode && count > 0
        confirmButton.backgroundColor = confirmButton.isEnabled ? view.tintColor : .systemGray3
        footerBar.isHidden = !selectionMode
        let bottom = selectionMode ? 52 : 0
        tableView.contentInset.bottom = CGFloat(bottom)
        var indicatorInsets = tableView.verticalScrollIndicatorInsets
        indicatorInsets.bottom = CGFloat(bottom)
        tableView.verticalScrollIndicatorInsets = indicatorInsets
    }

    @objc private func confirmTapped() {
        let selected = records.filter { selectedIds.contains(recordKey($0)) }
        let items = selected.compactMap { pickItem(for: $0) }
        guard !items.isEmpty else {
            showAlert(title: "无法生成清单", message: "所选文件未完成解析或不支持预加载类型。")
            return
        }
        let entries = PlasoPreloadListSupport.buildEntriesFromPickItems(items)
        let json = PlasoPreloadListSupport.formatListForEditor(entries)
        let mid = meetingId.trimmingCharacters(in: .whitespaces)
        let fileIds = selected.map(\.id).filter { !$0.isEmpty }
        guard !mid.isEmpty, !fileIds.isEmpty else {
            finishConfirm(json: json, bindFailureCount: 0, bindAttemptCount: 0)
            return
        }

        confirmButton.isEnabled = false
        PlasoDemoDebugLog.action("Catalog", "confirm bind meetingId=\(mid) fileIds=\(fileIds)")
        var bindFailureCount = 0
        let group = DispatchGroup()
        for fileId in fileIds {
            group.enter()
            PlasoPreparseClient.bindMeetingFile(meetingId: mid, fileId: fileId) { result in
                if case .failure = result {
                    bindFailureCount += 1
                }
                group.leave()
            }
        }
        group.notify(queue: .main) { [weak self] in
            guard let self else { return }
            self.updateFooter()
            self.finishConfirm(json: json, bindFailureCount: bindFailureCount, bindAttemptCount: fileIds.count)
        }
    }

    private func finishConfirm(json: String, bindFailureCount: Int, bindAttemptCount: Int) {
        PlasoDemoDebugLog.action("Catalog", "confirm json=\(json) bindFail=\(bindFailureCount)/\(bindAttemptCount)")
        let dismissAndApply = { [weak self] in
            guard let self else { return }
            let applyJson = self.onConfirm
            CATransaction.begin()
            CATransaction.setCompletionBlock {
                applyJson(json)
            }
            self.navigationController?.popViewController(animated: true)
            CATransaction.commit()
        }
        if bindFailureCount > 0 {
            showAlert(
                title: "部分绑定失败",
                message: "\(bindFailureCount)/\(bindAttemptCount) 个文件未绑定课堂，预加载 JSON 仍会回填。"
            ) {
                dismissAndApply()
            }
            return
        }
        dismissAndApply()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        records.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: "plaso.catalog.cell")
        let record = records[indexPath.row]
        let selectable = isSelectable(record)
        cell.textLabel?.text = record.title
        cell.textLabel?.numberOfLines = 2
        var detailParts: [String] = [statusText(record.status)]
        if record.convertPages > 0 {
            detailParts.append("\(record.convertPages) 页")
        }
        if !record.id.isEmpty {
            detailParts.append("id: \(record.id)")
        }
        if !record.targetPath.isEmpty {
            detailParts.append(record.targetPath)
        }
        cell.detailTextLabel?.text = detailParts.joined(separator: " · ")
        cell.detailTextLabel?.numberOfLines = 3
        cell.detailTextLabel?.textColor = selectable ? .secondaryLabel : .tertiaryLabel
        cell.selectionStyle = (selectionMode && selectable) ? .default : .none
        if selectionMode {
            cell.accessoryType = selectedIds.contains(recordKey(record)) ? .checkmark : .none
            cell.tintColor = selectable ? view.tintColor : .tertiaryLabel
            cell.isUserInteractionEnabled = selectable
            cell.contentView.alpha = selectable ? 1 : 0.45
        } else {
            cell.accessoryType = .none
            cell.isUserInteractionEnabled = true
            cell.contentView.alpha = 1
        }
        return cell
    }

    private func statusText(_ status: String) -> String {
        switch status.lowercased() {
        case "completed": return "已完成"
        case "processing", "converting": return "解析中"
        case "failed", "error": return "失败"
        default: return status.isEmpty ? "未知" : status
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard selectionMode else { return }
        let record = records[indexPath.row]
        guard isSelectable(record) else { return }
        let key = recordKey(record)
        if selectedIds.contains(key) {
            selectedIds.remove(key)
        } else {
            selectedIds.insert(key)
        }
        updateFooter()
        tableView.reloadRows(at: [indexPath], with: .none)
    }

    override func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        guard !selectionMode else { return nil }
        let record = records[indexPath.row]
        guard !record.id.isEmpty else { return nil }

        let deleteAction = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
            self?.confirmDeleteFile(record: record, finish: done)
        }
        deleteAction.image = UIImage(systemName: "trash")

        var actions: [UIContextualAction] = [deleteAction]
        let mid = meetingId.trimmingCharacters(in: .whitespaces)
        if !mid.isEmpty {
            let unbind = UIContextualAction(style: .normal, title: "解绑") { [weak self] _, _, done in
                self?.confirmUnbind(record: record, finish: done)
            }
            unbind.backgroundColor = .systemOrange
            unbind.image = UIImage(systemName: "link.badge.minus")
            actions.append(unbind)
        }

        let config = UISwipeActionsConfiguration(actions: actions)
        config.performsFirstActionWithFullSwipe = false
        return config
    }

    private func confirmUnbind(record: PlasoFileRecord, finish: @escaping (Bool) -> Void) {
        let mid = meetingId.trimmingCharacters(in: .whitespaces)
        guard !mid.isEmpty else {
            finish(false)
            return
        }
        let alert = UIAlertController(
            title: "解除课堂绑定",
            message: "DELETE /api/meetings/\(mid)/files/\(record.id)\n不删除 Plaso 文件记录。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in finish(false) })
        alert.addAction(UIAlertAction(title: "解绑", style: .destructive) { [weak self] _ in
            PlasoDemoDebugLog.action("Catalog", "unbind fileId=\(record.id) meetingId=\(mid)")
            PlasoPreparseClient.unbindMeetingFile(meetingId: mid, fileId: record.id) { result in
                DispatchQueue.main.async {
                    guard let self else {
                        finish(false)
                        return
                    }
                    switch result {
                    case .success:
                        self.showToast("已解除绑定")
                    case .failure(let error):
                        self.showAlert(title: "解绑失败", message: error.localizedDescription)
                    }
                    finish(true)
                }
            }
        })
        present(alert, animated: true)
    }

    private func confirmDeleteFile(record: PlasoFileRecord, finish: @escaping (Bool) -> Void) {
        let alert = UIAlertController(
            title: "删除文件",
            message: "将调用 DELETE /api/files/\(record.id) 删除预解析记录。\n「解绑」仅删课堂绑定，见左滑橙色按钮。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in finish(false) })
        alert.addAction(UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
            self?.performDeleteFile(record: record, finish: finish)
        })
        present(alert, animated: true)
    }

    private func performDeleteFile(record: PlasoFileRecord, finish: @escaping (Bool) -> Void) {
        let key = recordKey(record)
        selectedIds.remove(key)
        updateFooter()

        PlasoDemoDebugLog.action("Catalog", "delete fileId=\(record.id) title=\(record.title)")
        PlasoPreparseClient.deleteFileRecord(fileId: record.id) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else {
                    finish(false)
                    return
                }
                switch result {
                case .success:
                    self.showToast("已删除")
                    self.reloadCatalog(showErrors: false)
                    finish(true)
                case .failure(let error):
                    self.showAlert(title: "删除失败", message: error.localizedDescription)
                    finish(true)
                }
            }
        }
    }

    private func showAlert(title: String, message: String, okHandler: (() -> Void)? = nil) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in okHandler?() })
        present(alert, animated: true)
    }

    private func showToast(_ message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            alert.dismiss(animated: true)
        }
    }
}
