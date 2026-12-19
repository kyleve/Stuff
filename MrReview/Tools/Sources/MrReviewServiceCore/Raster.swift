import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Compressed length alone says little about what UIImage must allocate.
/// Inspect only image metadata and bound the full animation canvas.
enum Raster {
    static func validate(_ bytes: Data, mediaType: String) throws {
        let identifier: UTType
        switch mediaType {
            case "image/png" where bytes.starts(with: [
            137,
            80,
            78,
            71,
            13,
            10,
            26,
            10,
        ]): identifier = .png
            case "image/jpeg" where bytes.starts(with: [255, 216, 255]): identifier = .jpeg
            case "image/gif" where bytes.starts(with: "GIF8".utf8): identifier = .gif
            case "image/webp"
            where bytes.starts(with: "RIFF".utf8) && bytes.dropFirst(8)
            .starts(with: "WEBP".utf8):
                identifier = .webP
            case "image/heic" where bytes.dropFirst(4).starts(with: "ftyp".utf8): identifier = .heic
            default: throw Access.unsupported
        }
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(bytes as CFData, options),
              CGImageSourceGetType(source) as String? == identifier.identifier,
              CGImageSourceGetStatus(source) == .statusComplete else { throw Access.unsupported }
        let count = CGImageSourceGetCount(source)
        guard (1 ... 32).contains(count) else { throw Access.unsupported }
        var width = 0
        var height = 0
        for index in 0 ..< count {
            guard let properties = CGImageSourceCopyPropertiesAtIndex(
                      source,
                      index,
                      options,
                  ) as? [CFString: Any],
                  let w = properties[kCGImagePropertyPixelWidth] as? Int, (1 ... 8192).contains(w),
                  let h = properties[kCGImagePropertyPixelHeight] as? Int, (1 ... 8192).contains(h)
            else { throw Access.unsupported }
            width = max(width, w)
            height = max(height, h)
        }
        guard width * height * count <= 20_000_000 else { throw Access.unsupported }
    }
}
