import Foundation

/// Names used at setup and when resolving historical installations on another device.
public enum RecordingDeviceName {
    /// Apple’s CoreSimulator device profiles supply the compatible hardware identifiers
    /// for each product, including Wi-Fi and cellular variants of the same iPad.
    public static func modelLabel(for identifier: String) -> String {
        let label: LocalizedStringResource
        switch identifier {
            case "iPad13,18", "iPad13,19": label = .iPad10ThGeneration
            case "iPad6,11", "iPad6,12": label = .iPad5ThGeneration
            case "iPad7,5", "iPad7,6": label = .iPad6ThGeneration
            case "iPad7,11", "iPad7,12": label = .iPad7ThGeneration
            case "iPad11,6", "iPad11,7": label = .iPad8ThGeneration
            case "iPad12,1", "iPad12,2": label = .iPad9ThGeneration
            case "iPad15,7", "iPad15,8": label = .iPadA16
            case "iPad11,3", "iPad11,4": label = .iPadAir3RdGeneration
            case "iPad13,1", "iPad13,2": label = .iPadAir4ThGeneration
            case "iPad13,16", "iPad13,17": label = .iPadAir5ThGeneration
            case "iPad14,8", "iPad14,9": label = .iPadAir11InchM2
            case "iPad15,3", "iPad15,4": label = .iPadAir11InchM3
            case "iPad16,8", "iPad16,9": label = .iPadAir11InchM4
            case "iPad14,10", "iPad14,11": label = .iPadAir13InchM2
            case "iPad15,5", "iPad15,6": label = .iPadAir13InchM3
            case "iPad16,10", "iPad16,11": label = .iPadAir13InchM4
            case "iPad5,3", "iPad5,4": label = .iPadAir2
            case "iPad7,3", "iPad7,4": label = .iPadPro105Inch
            case "iPad8,1", "iPad8,2", "iPad8,3", "iPad8,4": label = .iPadPro11Inch1StGeneration
            case "iPad8,10", "iPad8,9": label = .iPadPro11Inch2NdGeneration
            case "iPad13,4", "iPad13,5", "iPad13,6", "iPad13,7": label = .iPadPro11Inch3RdGeneration
            case "iPad14,3", "iPad14,4": label = .iPadPro11Inch4ThGeneration
            case "iPad6,7", "iPad6,8": label = .iPadPro129Inch1StGeneration
            case "iPad7,1", "iPad7,2": label = .iPadPro129Inch2NdGeneration
            case "iPad8,5", "iPad8,6", "iPad8,7", "iPad8,8": label = .iPadPro129Inch3RdGeneration
            case "iPad8,11", "iPad8,12": label = .iPadPro129Inch4ThGeneration
            case "iPad13,10", "iPad13,11", "iPad13,8",
                 "iPad13,9": label = .iPadPro129Inch5ThGeneration
            case "iPad14,5", "iPad14,6": label = .iPadPro129Inch6ThGeneration
            case "iPad6,3", "iPad6,4": label = .iPadPro97Inch
            case "iPad16,3", "iPad16,4": label = .iPadPro11InchM4
            case "iPad17,1", "iPad17,2": label = .iPadPro11InchM5
            case "iPad16,5", "iPad16,6": label = .iPadPro13InchM4
            case "iPad17,3", "iPad17,4": label = .iPadPro13InchM5
            case "iPad11,1", "iPad11,2": label = .iPadMini5ThGeneration
            case "iPad14,1", "iPad14,2": label = .iPadMini6ThGeneration
            case "iPad16,1", "iPad16,2": label = .iPadMiniA17Pro
            case "iPad19,1", "iPad19,2": label = .iPadMiniA20Pro
            case "iPad5,1", "iPad5,2": label = .iPadMini4
            case "iPhone12,5": label = .iPhone11ProMax
            case "iPhone12,3": label = .iPhone11Pro
            case "iPhone12,1": label = .iPhone11
            case "iPhone13,4": label = .iPhone12ProMax
            case "iPhone13,3": label = .iPhone12Pro
            case "iPhone13,1": label = .iPhone12Mini
            case "iPhone13,2": label = .iPhone12
            case "iPhone14,3": label = .iPhone13ProMax
            case "iPhone14,2": label = .iPhone13Pro
            case "iPhone14,4": label = .iPhone13Mini
            case "iPhone14,5": label = .iPhone13
            case "iPhone14,8": label = .iPhone14Plus
            case "iPhone15,3": label = .iPhone14ProMax
            case "iPhone15,2": label = .iPhone14Pro
            case "iPhone14,7": label = .iPhone14
            case "iPhone15,5": label = .iPhone15Plus
            case "iPhone16,2": label = .iPhone15ProMax
            case "iPhone16,1": label = .iPhone15Pro
            case "iPhone15,4": label = .iPhone15
            case "iPhone17,4": label = .iPhone16Plus
            case "iPhone17,2": label = .iPhone16ProMax
            case "iPhone17,1": label = .iPhone16Pro
            case "iPhone17,3": label = .iPhone16
            case "iPhone17,5": label = .iPhone16E
            case "iPhone18,2": label = .iPhone17ProMax
            case "iPhone18,1": label = .iPhone17Pro
            case "iPhone18,3": label = .iPhone17
            case "iPhone18,5": label = .iPhone17E
            case "iPhone19,3", "iPhone19,7": label = .iPhone18ProMax
            case "iPhone19,2": label = .iPhone18Pro
            case "iPhone8,2": label = .iPhone6SPlus
            case "iPhone8,1": label = .iPhone6S
            case "iPhone9,2", "iPhone9,4": label = .iPhone7Plus
            case "iPhone9,1", "iPhone9,3": label = .iPhone7
            case "iPhone10,2", "iPhone10,5": label = .iPhone8Plus
            case "iPhone10,1", "iPhone10,4": label = .iPhone8
            case "iPhone18,4": label = .iPhoneAir
            case "iPhone19,4": label = .iPhoneDuo
            case "iPhone8,4": label = .iPhoneSe1StGeneration
            case "iPhone12,8": label = .iPhoneSe2NdGeneration
            case "iPhone14,6": label = .iPhoneSe3RdGeneration
            case "iPhone10,3", "iPhone10,6": label = .iPhoneX
            case "iPhone11,4", "iPhone11,6": label = .iPhoneXsMax
            case "iPhone11,2": label = .iPhoneXs
            case "iPhone11,8": label = .iPhoneXʀ
            default: return identifier
        }
        return String(localized: label)
    }

    static func nonblank(_ value: String?) -> String? {
        guard let value,
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return value
    }

    static func modelName(for identifier: String?, systemName: String) -> String {
        if let identifier = nonblank(identifier) {
            return modelLabel(for: identifier)
        }
        return nonblank(systemName) ?? String(localized: .recordingDeviceFallbackName)
    }

    /// Accepting the suggested name and clearing the name both select the model fallback.
    public static func normalizedNickname(_ nickname: String?, fallback: String) -> String? {
        guard let value = nickname?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty, value != fallback else { return nil }
        return value
    }

    public static func displayName(nickname: String?, fallback: String) -> String {
        normalizedNickname(nickname, fallback: fallback) ?? fallback
    }
}
