import Foundation

enum PlasoPreparseConfig {
    /// 与 Demo 现有预解析服务保持一致，统一从 AppConfig 读取
    static let baseURL = AppConfig.preParseAPIHost
}
