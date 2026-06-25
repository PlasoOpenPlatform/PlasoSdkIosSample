//
//  PlasoCloudDiskTableViewController.swift
//  PlasoSdkDemoForiOS
//
//  Created by liyang on 2021/1/14.
//  Copyright © 2021 plaso. All rights reserved.
//

import UIKit
import Alamofire

// MARK: - Decodable Models
struct APIResponse: Decodable {
    let data: FileListData
}

struct FileListData: Decodable {
    let files: [FileItem]
}

struct FileItem: Decodable {
    let id: String
    let originalName: String
    let url: String
    let convertPages: Int?
}

@objc protocol PlasoCloudDiskTableViewControllerDelegate {
    @objc optional
    func cloudDiskTableViewControllerDidSelectFile(file: [String: AnyObject])
}

class PlasoCloudDiskTableViewController: UITableViewController {
    
    @objc var delegate: PlasoCloudDiskTableViewControllerDelegate?
    
    let segmentedControl = UISegmentedControl(items: ["未解析文件", "预解析文件"])
    
    var unparsedFileList = [
        [
            "title": "PPT解析第一版.pptx",
            "url": "https://wwwr.plaso.cn/static/cdn/sdk-drive-test/test.pptx",
            "fileType": "PPT",
        ],
        [
            "title": "PPT解析第二版.pptx",
            "url": "https://wwwr.plaso.cn/static/cdn/sdk-drive-test/test.pptx",
            "fileType": "PPT",
        ],
        [
            "title": "PDF.pdf",
            "url": "https://wwwr.plaso.cn/static/cdn/sdk-drive-test/test.pdf",
            "fileType": "PDF",
        ],
        [
            "title": "WORD.docx",
            "url": "https://wwwr.plaso.cn/static/cdn/sdk-drive-test/test.docx",
            "fileType": "Word",
        ],
        [
            "title": "EXCEL.xlsx",
            "url": "https://wwwr.plaso.cn/static/cdn/sdk-drive-test/test.xlsx",
            "fileType": "Excel",
        ],
        [
            "title": "图片.jpg",
            "url": "https://wwwr.plaso.cn/static/cdn/sdk-drive-test/test.jpg",
            "fileType": "Image",
        ],
        [
            "title": "GIF.gif",
            "url": "https://wwwr.plaso.cn/static/cdn/sdk-drive-test/test.gif",
            "fileType": "Image",
        ],
        [
            "title": "音频.mp3",
            "url": "https://wwwr.plaso.cn/static/cdn/sdk-drive-test/test.mp3",
            "fileType": "Audio",
        ],
        [
            "title": "红杯烧水.mp4",
            "url": "https://file.plaso.cn/upime/demo/file_center/strange.mp4",
            "fileType": "Video",
        ],
        [
            "title": "视频.mp4",
            "info": [
                "struct",
                [
                    "host": "https://wwwr.plaso.cn/",
                    "path": "static/cdn/sdk-drive-test/",
                    "fileName": "test.mp4",
                ],
            ],
            "fileType": "Video",
        ],
    ] as [[String: AnyObject]]
    var preparsedFileList = [[String: AnyObject]]()
    
    lazy var addButtonItem: UIBarButtonItem = {
        return UIBarButtonItem(barButtonSystemItem: UIBarButtonItem.SystemItem.add, target: self, action: #selector(addBarButtonClicked))
    }()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        segmentedControl.selectedSegmentIndex = 0
        segmentedControl.addTarget(self, action: #selector(segmentedControlValueChanged), for: .valueChanged)
        self.navigationItem.titleView = segmentedControl
        
        self.tableView.register(UITableViewCell.self, forCellReuseIdentifier: "CloudDiskCell")
        
        fetchParsedData()
        updateAddButtonVisibility()
    }
    
    func fetchParsedData() {
        let url = "\(AppConfig.preParseAPIHost)/api/files/list?status=completed&limit=10000&offset=0"
        let headers: HTTPHeaders = ["Accept": "application/json"]
        
        AF.request(url, headers: headers).responseDecodable(of: APIResponse.self) { [weak self] response in
            guard let self = self else { return }
            
            switch response.result {
            case .success(let apiResponse):
                let fileItems = apiResponse.data.files
                self.preparsedFileList = fileItems.map { fileItem in
                    return [
                        "id": fileItem.id as AnyObject,
                        "title": fileItem.originalName as AnyObject,
                        "url": fileItem.url as AnyObject,
                        "fileType": self.fileType(from: fileItem.url, parsed: true) as AnyObject,
                        "totalPages": fileItem.convertPages as AnyObject,
                        "parsed": true as AnyObject
                    ]
                }
                
                DispatchQueue.main.async {
                    if self.segmentedControl.selectedSegmentIndex == 1 {
                        self.tableView.reloadData()
                    }
                }
                
            case .failure(let error):
                print("Error: \(error)")
            }
        }
    }
    
    func fileType(from url: String, parsed: Bool = false) -> String {
        if url.hasSuffix(".mp4") || url.hasSuffix(".m3u8") {
            return "Video"
        } else if url.hasSuffix(".mp3") {
            return "Audio"
        } else if url.hasSuffix(".pdf") {
            return "PDF"
        } else if url.hasSuffix(".ppt") || url.hasSuffix(".pptx") {
            return parsed ? "IPPT" : "PPT"
        } else if url.hasSuffix(".doc") || url.hasSuffix(".docx") {
            return "Word"
        } else if url.hasSuffix(".xls") || url.hasSuffix(".xlsx") {
            return "Excel"
        } else if url.hasSuffix(".gif") || url.hasSuffix(".jpg") || url.hasSuffix(".png") {
            return "Image"
        }
        return "None"
    }
    
    @objc func segmentedControlValueChanged() {
        tableView.reloadData()
        updateAddButtonVisibility()
    }
    
    func updateAddButtonVisibility() {
        if segmentedControl.selectedSegmentIndex == 0 {
            self.navigationItem.rightBarButtonItem = addButtonItem
        } else {
            self.navigationItem.rightBarButtonItem = nil
        }
    }
    
    @objc func addBarButtonClicked() {
        let addVC = PlasoCloudDiskAddViewController()
        addVC.delegate = delegate
        let nav = UINavigationController(rootViewController: addVC)
        present(nav, animated: true, completion: nil)
    }
    
    // MARK: - Table view data source
    
    override func numberOfSections(in tableView: UITableView) -> Int {
        return 1
    }
    
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if segmentedControl.selectedSegmentIndex == 0 {
            return unparsedFileList.count
        } else {
            return preparsedFileList.count
        }
    }
    
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "CloudDiskCell", for: indexPath)
        let file: [String: AnyObject]
        if segmentedControl.selectedSegmentIndex == 0 {
            file = unparsedFileList[indexPath.row]
        } else {
            file = preparsedFileList[indexPath.row]
        }
        cell.textLabel?.text = file["title"] as? String ?? ""
        return cell
    }
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let file: [String: AnyObject]
        if segmentedControl.selectedSegmentIndex == 0 {
            file = unparsedFileList[indexPath.row]
        } else {
            file = preparsedFileList[indexPath.row]
        }
        delegate?.cloudDiskTableViewControllerDidSelectFile?(file: file)
    }
}

class PlasoCloudDiskAddViewController: UIViewController {
    
    @objc var delegate: PlasoCloudDiskTableViewControllerDelegate?
    
    let titleList = [
        "None",
        "PPT",
        "Image",
        "PDF",
        "Word",
        "Excel",
        "Audio",
        "Video",
    ]
    
    let titleTextField : UITextField = {
        let textField = UITextField()
        textField.borderStyle = .roundedRect
        textField.placeholder = "文件标题"
        return textField
    }()
    
    let urlTextField : UITextField = {
        let textField = UITextField()
        textField.borderStyle = .roundedRect
        textField.placeholder = "文件URL"
        return textField
    }()
    
    var fileTypeSegmentedControl : UISegmentedControl!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        self.title = "添加文件"
        self.view.backgroundColor = UIColor.white
        
        self.navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: UIBarButtonItem.SystemItem.cancel, target: self, action: #selector(cancelBarButtonClicked))
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: UIBarButtonItem.SystemItem.done, target: self, action: #selector(addBarButtonClicked))
        
        configSubView()
    }
    
    func configSubView() {
        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 10
        view.addSubview(stackView)
        
        stackView.translatesAutoresizingMaskIntoConstraints = false
        if #available(iOS 11.0, *) {
            stackView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10).isActive = true
            stackView.leftAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leftAnchor, constant: 10).isActive = true
            stackView.rightAnchor.constraint(equalTo: view.safeAreaLayoutGuide.rightAnchor, constant: -10).isActive = true
        } else {
            stackView.topAnchor.constraint(equalTo: view.topAnchor, constant: 10).isActive = true
            stackView.leftAnchor.constraint(equalTo: view.leftAnchor, constant: 10).isActive = true
            stackView.rightAnchor.constraint(equalTo: view.rightAnchor, constant: -10).isActive = true
        }
        
        stackView.addArrangedSubview(titleTextField)
        stackView.addArrangedSubview(urlTextField)
        
        fileTypeSegmentedControl = UISegmentedControl(items: titleList)
        fileTypeSegmentedControl.selectedSegmentIndex = 0
        stackView.addArrangedSubview(fileTypeSegmentedControl)
    }
    
    @objc func cancelBarButtonClicked() {
        dismiss(animated: true, completion: nil)
    }
    
    @objc func addBarButtonClicked() {
        let fileInfo = [
            "title": titleTextField.text ?? "",
            "url": urlTextField.text ?? "",
            "fileType": fileTypeSegmentedControl.titleForSegment(at: fileTypeSegmentedControl.selectedSegmentIndex) ?? "None",
        ] as!  [String: AnyObject]
        dismiss(animated: true, completion: nil)
        delegate?.cloudDiskTableViewControllerDidSelectFile?(file: fileInfo)
    }
}
