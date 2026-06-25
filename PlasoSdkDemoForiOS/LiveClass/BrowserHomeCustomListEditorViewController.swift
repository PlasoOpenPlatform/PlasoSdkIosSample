//
//  BrowserHomeCustomListEditorViewController.swift
//  PlasoSdkDemoForiOS
//

import UIKit

final class BrowserHomeCustomListEditorViewController: UIViewController {
    private let categoryTableView = UITableView(frame: .zero, style: .plain)
    private let bookmarkTableView = UITableView(frame: .zero, style: .grouped)
    private let titleTextField = UITextField()
    private let urlTextField = UITextField()
    private let iconTextField = UITextField()
    private var rootBottomConstraint: NSLayoutConstraint?
    private var lists: [BrowserHomeCustomList]
    private var currentListIndex: Int?

    var onSave: (([BrowserHomeCustomList]) -> Void)?

    init(lists: [BrowserHomeCustomList]) {
        self.lists = lists
        self.currentListIndex = lists.isEmpty ? nil : 0
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        title = "浏览器自定义列表"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "取消", style: .plain, target: self, action: #selector(didTapCancel))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(didTapDone))

        setupLayout()
        refreshViews()
        registerKeyboardNotifications()
    }

    private func setupLayout() {
        categoryTableView.dataSource = self
        categoryTableView.delegate = self
        categoryTableView.register(UITableViewCell.self, forCellReuseIdentifier: "CategoryCell")

        bookmarkTableView.dataSource = self
        bookmarkTableView.delegate = self
        bookmarkTableView.register(UITableViewCell.self, forCellReuseIdentifier: "BookmarkCell")

        titleTextField.borderStyle = .roundedRect
        titleTextField.placeholder = "地址标题"
        urlTextField.borderStyle = .roundedRect
        urlTextField.placeholder = "地址链接（必须 https:// 开头）"
        iconTextField.borderStyle = .roundedRect
        iconTextField.placeholder = "图标地址（可空；若填写需 https:// 开头）"
        titleTextField.heightAnchor.constraint(equalToConstant: 44).isActive = true
        urlTextField.heightAnchor.constraint(equalToConstant: 44).isActive = true
        iconTextField.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let addListButton = makeButton(title: "添加列表", action: #selector(didTapAddList))
        let deleteListButton = makeButton(title: "删除列表", action: #selector(didTapDeleteList))
        let leftButtons = UIStackView(arrangedSubviews: [addListButton, deleteListButton])
        leftButtons.axis = .vertical
        leftButtons.spacing = 8
        addListButton.heightAnchor.constraint(equalToConstant: 40).isActive = true
        deleteListButton.heightAnchor.constraint(equalToConstant: 40).isActive = true

        let leftPanel = UIStackView(arrangedSubviews: [categoryTableView, leftButtons])
        leftPanel.axis = .vertical
        leftPanel.spacing = 8

        let addTagButton = makeButton(title: "添加标签", action: #selector(didTapAddAddress))
        addTagButton.heightAnchor.constraint(equalToConstant: 44).isActive = true
        let bottomInput = UIStackView(arrangedSubviews: [titleTextField, urlTextField, iconTextField, addTagButton])
        bottomInput.axis = .vertical
        bottomInput.spacing = 10

        let rightPanel = UIStackView(arrangedSubviews: [bookmarkTableView, bottomInput])
        rightPanel.axis = .vertical
        rightPanel.spacing = 8
        bookmarkTableView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        bookmarkTableView.setContentHuggingPriority(.defaultLow, for: .vertical)

        let root = UIStackView(arrangedSubviews: [leftPanel, rightPanel])
        root.axis = .horizontal
        root.spacing = 10

        view.addSubview(root)
        root.translatesAutoresizingMaskIntoConstraints = false

        let bottomConstraint = root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8)
        rootBottomConstraint = bottomConstraint
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            root.leftAnchor.constraint(equalTo: view.leftAnchor, constant: 8),
            root.rightAnchor.constraint(equalTo: view.rightAnchor, constant: -8),
            bottomConstraint,
            leftPanel.widthAnchor.constraint(equalToConstant: 220)
        ])
    }

    private func makeButton(title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    private func refreshViews() {
        categoryTableView.reloadData()
        bookmarkTableView.reloadData()
    }

    @objc private func didTapAddList() {
        let alert = UIAlertController(title: "添加列表", message: "请输入列表名称", preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "列表名称"
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "添加", style: .default, handler: { [weak self] _ in
            guard let self else { return }
            let rawName = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let name = rawName.isEmpty ? "自定义列表\(self.lists.count + 1)" : rawName
            self.lists.append(BrowserHomeCustomList(name: name, bookmarks: []))
            self.currentListIndex = self.lists.count - 1
            self.refreshViews()
        }))
        present(alert, animated: true)
    }

    @objc private func didTapDeleteList() {
        guard let index = currentListIndex, lists.indices.contains(index) else {
            showAlert(message: "请先选中一个列表")
            return
        }
        lists.remove(at: index)
        if lists.isEmpty {
            currentListIndex = nil
        } else {
            currentListIndex = min(index, lists.count - 1)
        }
        refreshViews()
    }

    @objc private func didTapAddAddress() {
        guard let index = currentListIndex, lists.indices.contains(index) else {
            showAlert(message: "请先添加并选中一个列表")
            return
        }

        let title = titleTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let url = urlTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let icon = iconTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !title.isEmpty, !url.isEmpty else {
            showAlert(message: "请填写地址标题和链接")
            return
        }
        guard url.lowercased().hasPrefix("https://") else {
            showAlert(message: "地址链接必须以 https:// 开头")
            return
        }
        if !icon.isEmpty && !icon.lowercased().hasPrefix("https://") {
            showAlert(message: "图标地址需以 https:// 开头，或留空自动生成")
            return
        }

        lists[index].bookmarks.append(BrowserHomeCustomBookmark(title: title, url: url, icon: icon))
        titleTextField.text = ""
        urlTextField.text = ""
        iconTextField.text = ""
        refreshViews()
    }

    @objc private func didTapCancel() {
        dismiss(animated: true)
    }

    @objc private func didTapDone() {
        onSave?(lists)
        dismiss(animated: true)
    }

    private func showAlert(message: String) {
        let alert = UIAlertController(title: "提示", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "知道了", style: .default))
        present(alert, animated: true)
    }

    private func registerKeyboardNotifications() {
        NotificationCenter.default.addObserver(self, selector: #selector(handleKeyboardWillShow(_:)), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleKeyboardWillHide(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    @objc private func handleKeyboardWillShow(_ notification: Notification) {
        guard let info = notification.userInfo,
              let frameValue = info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue else {
            return
        }
        let keyboardHeight = frameValue.cgRectValue.height
        rootBottomConstraint?.constant = -(keyboardHeight + 8)
        if let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber {
            UIView.animate(withDuration: duration.doubleValue) {
                self.view.layoutIfNeeded()
            }
        } else {
            view.layoutIfNeeded()
        }
    }

    @objc private func handleKeyboardWillHide(_ notification: Notification) {
        rootBottomConstraint?.constant = -8
        if let info = notification.userInfo,
           let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber {
            UIView.animate(withDuration: duration.doubleValue) {
                self.view.layoutIfNeeded()
            }
        } else {
            view.layoutIfNeeded()
        }
    }
}

extension BrowserHomeCustomListEditorViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int { 1 }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if tableView == categoryTableView {
            return lists.count
        }
        guard let index = currentListIndex, lists.indices.contains(index) else {
            return 0
        }
        return lists[index].bookmarks.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if tableView == categoryTableView {
            return "自定义列表"
        }
        guard let index = currentListIndex, lists.indices.contains(index) else {
            return "地址列表"
        }
        return "\(lists[index].name) 的地址"
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if tableView == categoryTableView {
            let cell = tableView.dequeueReusableCell(withIdentifier: "CategoryCell", for: indexPath)
            let list = lists[indexPath.row]
            cell.textLabel?.text = "\(list.name) (\(list.bookmarks.count))"
            cell.accessoryType = indexPath.row == currentListIndex ? .checkmark : .none
            return cell
        }

        let cell = tableView.dequeueReusableCell(withIdentifier: "BookmarkCell", for: indexPath)
        if let index = currentListIndex, lists.indices.contains(index) {
            let bookmark = lists[index].bookmarks[indexPath.row]
            cell.textLabel?.numberOfLines = 2
            cell.textLabel?.text = "\(bookmark.title)\n\(bookmark.url)"
        }
        cell.selectionStyle = .none
        return cell
    }

    func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        tableView == bookmarkTableView
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard tableView == categoryTableView else { return }
        currentListIndex = indexPath.row
        refreshViews()
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard tableView == bookmarkTableView else { return }
        guard editingStyle == .delete else { return }
        guard let index = currentListIndex, lists.indices.contains(index) else { return }
        lists[index].bookmarks.remove(at: indexPath.row)
        refreshViews()
    }
}
