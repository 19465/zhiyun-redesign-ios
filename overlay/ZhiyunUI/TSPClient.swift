import Foundation
import UIKit

// MARK: - 智云互联 TSP 协议客户端（逆向还原）
// 后端主网关：https://cloudrivechery.mychery.com/cheryT15/
// 车控指令：POST /cheryT15/app/command.do（application/x-www-form-urlencoded）
// serviceType：970 = 车控指令；911 = 车况；972 = 权限树；945 = 车速；961 = 诊断；950 = 车速

struct TSPEndpoint {
    static let base = "https://cloudrivechery.mychery.com/cheryT15"
    static let command = "\(base)/app/command.do"
    static let springUpload = "\(base)/app/springUpload"
    static let springUploads = "\(base)/app/springUploads"
    static let logUpload = "https://cloudrivechery.mychery.com/app-log-upload/uplog"
    static let assistant = "https://cloudriveapp.mychery.com/assistant/"
    static let digitalKey = "https://cloudriveapp.mychery.com:5081/DKtrans/business"
}

// MARK: - TSP 请求通用模型（SWRequestModel）
struct TSPRequestModel: Codable {
    var version: String
    var businessId: String
    var serviceType: String
    var globalId: String
    var requestId: String

    var asParams: [String: String] {
        [
            "version": version,
            "businessId": businessId,
            "serviceType": serviceType,
            "globalId": globalId,
            "requestId": requestId
        ]
    }
}

// MARK: - 车控指令 model（serviceType=970）
// 指令号（逆向确认）：1101 鸣笛闪灯寻车 / 1104 发动机启停 / 1105 空调 / 1106 后备箱尾门
// 其余：1103 车窗 / 1107 座椅 / 1108 天窗 / 1109 通风 / 1203 启动 / 1204 熄火
struct ControlInstruction: Codable {
    var instruction: String
    var passwordType: String?   // CONTROL_PASSWORD_TYPE: NUM/GES/FINGER/FACE/FREE
    var subType: String?        // CONTROL_SUB_TYPE 枚举字符串

    enum CodingKeys: String, CodingKey {
        case instruction, passwordType, subType
    }
}

// MARK: - TSP 响应通用模型
struct TSPResponse<T: Codable>: Codable {
    var resultCode: String
    var resultMsg: String
    var data: T
}

struct TSPEmptyData: Codable {}

// MARK: - 网络客户端
final class TSPClient {

    static let shared = TSPClient()

    private let bundleID = Bundle.main.bundleIdentifier ?? "com.chery.assistant"
    private let session = URLSession.shared

    /// 通用请求：自动附加 SCode 签名
    func request(serviceType: String,
                 businessId: String = "100",
                 params: [String: String] = [:],
                 completion: @escaping (Result<Data, Error>) -> Void) {

        let timestamp = "\(Int64(Date().timeIntervalSince1970 * 1000))"
        var body = TSPRequestModel(
            version: "0300",
            businessId: businessId,
            serviceType: serviceType,
            globalId: TSPCrypto.makeGlobalId(deviceFingerprintHex: deviceFingerprint()),
            requestId: UUID().uuidString
        ).asParams
        body.merge(SessionStore.shared.commonParams) { _, new in new }
        body.merge(params) { _, new in new }

        let scode = TSPCrypto.createSCode(
            params: TSPCrypto.sortedParams(body),
            timestamp: timestamp,
            bundleID: bundleID
        )
        body["scode"] = scode
        body["timestamp"] = timestamp

        var urlComponents = URLComponents(string: TSPEndpoint.command)!
        urlComponents.queryItems = body.map { URLQueryItem(name: $0.key, value: $0.value) }

        var req = URLRequest(url: urlComponents.url!)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        session.dataTask(with: req) { data, _, error in
            DispatchQueue.main.async {
                if let error = error {
                    completion(.failure(error))
                } else if let data = data {
                    completion(.success(data))
                } else {
                    completion(.failure(NSError(domain: "TSPClient", code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "空响应"])))
                }
            }
        }.resume()
    }

    /// 车控指令下发（serviceType=970）
    func sendCommand(instruction: String,
                     subType: String? = nil,
                     passwordType: String = "FREE",
                     completion: @escaping (Result<TSPResponse<TSPEmptyData>, Error>) -> Void) {

        var params: [String: String] = ["instruction": instruction, "passwordType": passwordType]
        if let subType = subType { params["subType"] = subType }

        request(serviceType: "970", params: params) { result in
            switch result {
            case .success(let data):
                do {
                    let resp = try JSONDecoder().decode(TSPResponse<TSPEmptyData>.self, from: data)
                    completion(.success(resp))
                } catch {
                    completion(.failure(error))
                }
            case .failure(let err):
                completion(.failure(err))
            }
        }
    }

    /// 设备指纹（32 字节 hex 占位：真实应为 16 字节设备 ID 的 hex）
    private func deviceFingerprint() -> String {
        // 用 identifierForVendor 的 UUID 去连字符后取前 32 hex，作为本地 fixture
        let uuid = (UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString)
            .replacingOccurrences(of: "-", with: "")
        return String(uuid.prefix(32))
    }
}
