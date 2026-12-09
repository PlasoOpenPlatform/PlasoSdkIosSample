import UIKit
import PlasoStyleUpime

/// 课内资料中心：Plaso 预解析列表，选中后插入白板
class PlasoCloudDiskPlasoViewController: UITableViewController {
    weak var liveEditor: (UIViewController & UpimeEditorProtocol)?

    private var records: [PlasoFileRecord] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Plaso 预解析课件"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .refresh,
            target: self,
            action: #selector(refreshList)
        )
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        refreshList()
    }

    @objc private func refreshList() {
        PlasoPreparseClient.fetchPlasoFileList { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success(let list):
                    self.records = list.filter { $0.status.lowercased() == "completed" }
                    self.tableView.reloadData()
                case .failure(let error):
                    self.records = []
                    self.tableView.reloadData()
                    let alert = UIAlertController(title: "加载失败", message: error.localizedDescription, preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: "确定", style: .default))
                    self.present(alert, animated: true)
                }
            }
        }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        records.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        cell.textLabel?.text = records[indexPath.row].title
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let record = records[indexPath.row]
        guard !record.targetPath.isEmpty else {
            showToast("缺少 targetPath")
            return
        }
        guard let editor = liveEditor else {
            showToast("课堂未就绪")
            return
        }
        let fileType = upimeFileType(for: record)
        let ok = editor.insertPreParsedDocument(
            withTargetPath: record.targetPath,
            name: record.title,
            fileType: fileType
        )
        if !ok {
            showToast("插入课件失败")
            return
        }
        dismiss(animated: true)
    }

    private func upimeFileType(for record: PlasoFileRecord) -> UpimeFileType {
        let ext = (record.title as NSString).pathExtension.lowercased()
        if ext == "pdf" { return .PDF }
        if ext == "doc" || ext == "docx" { return .WORD }
        if ext == "xls" || ext == "xlsx" { return .EXCEL }
        return .ISPRING_PPT
    }

    private func showToast(_ message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            alert.dismiss(animated: true)
        }
    }
}