import Foundation
import CommonCrypto

// MARK: - 智云互联 车控协议加密层（逆向还原）
// 依据深挖报告还原的算法：
//   1. SCode 签名 = MD5(bundleID + ":" + timestamp[0..len-3] + ":" + sortedParams)
//      - timestamp 毫秒级(13位)字符串去掉末 3 位 -> 秒级(10位)
//      - params 为 "k=v&k=v"，按 key 字典序排序后 & 拼接
//   2. 车控 AES = AES-128-CBC，IV = "16-Bytes--String"
//   3. DES 密钥 = "androido"（8 字节，ECB）
//   4. globalId = base64(base64(hex(32字节设备指纹))) + "j" + base64(UUID)

enum TSPCrypto {

    static let aesCBCKey = "16-Bytes--String".data(using: .utf8)! // 占位：真实 key 由调用方传入
    static let aesIV     = "16-Bytes--String".data(using: .utf8)! // CBC IV（逆向确认）
    static let desKey    = "androido".data(using: .utf8)!         // DES 密钥（逆向确认）

    // MARK: MD5（十六进制小写）
    static func md5(_ data: Data) -> String {
        var digest = [UInt8](repeating: 0, count: Int(CC_MD5_DIGEST_LENGTH))
        data.withUnsafeBytes { buf in
            _ = CC_MD5(buf.baseAddress, CC_LONG(data.count), &digest)
        }
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func md5(_ string: String) -> String {
        md5(Data(string.utf8))
    }

    // MARK: SCode 签名
    /// params: "k=v&k=v"（传入前请按 key 字典序排序后拼接）
    /// timestamp: 毫秒级字符串（如 "1730000000000"）
    /// bundleID: 应用 bundle id
    static func createSCode(params: String, timestamp: String, bundleID: String) -> String {
        let trimmed: String
        if timestamp.count > 3 {
            trimmed = String(timestamp.prefix(timestamp.count - 3))
        } else {
            trimmed = timestamp
        }
        let plain = "\(bundleID):\(trimmed):\(params)"
        return md5(plain)
    }

    /// 将参数字典按 key 字典序排序后拼成 "k=v&k=v"
    static func sortedParams(_ params: [String: String]) -> String {
        let keys = params.keys.sorted()
        return keys.map { "\($0)=\(params[$0] ?? "")" }.joined(separator: "&")
    }

    // MARK: AES-128-CBC
    static func aesEncryptCBC(_ plain: Data, key: Data, iv: Data) -> Data? {
        crypt(plain, key: key, iv: iv, op: CCOperation(kCCEncrypt))
    }

    static func aesDecryptCBC(_ cipher: Data, key: Data, iv: Data) -> Data? {
        crypt(cipher, key: key, iv: iv, op: CCOperation(kCCDecrypt))
    }

    private static func crypt(_ data: Data, key: Data, iv: Data, op: CCOperation) -> Data? {
        let bufferSize = data.count + kCCBlockSizeAES128
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        var numBytesEncrypted = 0
        let status = key.withUnsafeBytes { keyBuf in
            iv.withUnsafeBytes { ivBuf in
                data.withUnsafeBytes { dataBuf in
                    CCCrypt(op,
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBuf.baseAddress, key.count,
                            ivBuf.baseAddress,
                            dataBuf.baseAddress, data.count,
                            &buffer, bufferSize,
                            &numBytesEncrypted)
                }
            }
        }
        guard status == kCCSuccess else { return nil }
        return Data(buffer.prefix(numBytesEncrypted))
    }

    // MARK: DES-ECB（Bugly 风格，保留备查）
    static func desEncryptECB(_ plain: Data, key: Data) -> Data? {
        let bufferSize = plain.count + kCCBlockSizeDES
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        var numBytesEncrypted = 0
        let status = key.withUnsafeBytes { keyBuf in
            plain.withUnsafeBytes { plainBuf in
                CCCrypt(CCOperation(kCCEncrypt),
                        CCAlgorithm(kCCAlgorithmDES),
                        CCOptions(kCCOptionPKCS7Padding | kCCOptionECBMode),
                        keyBuf.baseAddress, key.count,
                        nil,
                        plainBuf.baseAddress, plain.count,
                        &buffer, bufferSize,
                        &numBytesEncrypted)
            }
        }
        guard status == kCCSuccess else { return nil }
        return Data(buffer.prefix(numBytesEncrypted))
    }

    // MARK: globalId（双层 base64 + UUID）
    /// deviceFingerprint: 32 字节 hex（16 字节设备指纹的 hex 字符串）
    /// 还原逻辑：globalId = base64(base64(hex(32字节指纹))) + "j" + base64(UUID)
    static func makeGlobalId(deviceFingerprintHex: String, uuid: String = UUID().uuidString) -> String {
        // layer2: 直接对 hex 字符串做 base64（原文案中 hex 文本先 base64 再解出的 hex 再 base64 文本）
        let inner = Data(deviceFingerprintHex.utf8).base64EncodedString()
        let outer = Data(inner.utf8).base64EncodedString()
        let uuidB64 = Data(uuid.utf8).base64EncodedString()
        return "\(outer)j\(uuidB64)"
    }
}
