import CoreGraphics
import Foundation
import ImageIO

/// Snapshot coordinates are measured in decoded pixels, independent of the
/// display scale. Premultiplication removes invisible RGB under zero alpha.
struct SnapshotPixels: Sendable {
    enum Failure: LocalizedError {
        case unsupported
        case tooLarge
        case conversion

        var errorDescription: String? {
            switch self {
                case .unsupported: "Only static raster snapshots can be compared."
                case .tooLarge: "This image exceeds the snapshot size limit."
                case .conversion: "Couldn’t decode the image as sRGB."
            }
        }
    }

    let width: Int
    let height: Int
    let rgba: Data
    static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    static let format = CGBitmapInfo.byteOrder16Little.rawValue | CGImageAlphaInfo.premultipliedLast
        .rawValue

    static func count(width: Int, height: Int) throws -> Int {
        guard width > 0, height > 0, width <= 16384, height <= 16384,
              width * height <= 16_000_000
        else {
            throw Failure.tooLarge
        }
        return width * height
    }

    init(_ data: Data) throws {
        guard data.count <= 32 * 1024 * 1024 else { throw Failure.tooLarge }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) == 1,
              let format = CGImageSourceGetType(source) as String?,
              [
                  "public.png",
                  "public.jpeg",
                  "com.compuserve.gif",
                  "public.heic",
                  "org.webmproject.webp",
              ].contains(format),
              let properties = CGImageSourceCopyPropertiesAtIndex(
                  source,
                  0,
                  nil,
              ) as? [CFString: Any],
              let w = properties[kCGImagePropertyPixelWidth] as? Int,
              let h = properties[kCGImagePropertyPixelHeight] as? Int,
              (properties[kCGImagePropertyOrientation] as? Int ?? 1) == 1
        else { throw Failure.unsupported }
        let count = try Self.count(width: w, height: h)
        guard let image = CGImageSourceCreateImageAtIndex(
                  source,
                  0,
                  [kCGImageSourceShouldCache: false] as CFDictionary,
              ), image.width == w,
              image.height == h,
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
        else { throw Failure.conversion }
        // At alpha 1/255, two distinct 8-bit colors can round to the
        // same 8-bit premultiplied value. Keep 16 bits for comparison.
        var bytes = Data(count: count * 8)
        try bytes.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: w,
                height: h,
                bitsPerComponent: 16,
                bytesPerRow: w * 8,
                space: Self.space,
                bitmapInfo: Self.format,
            ) else { throw Failure.conversion }
            context.setBlendMode(.copy)
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        self.init(width: w, height: h, rgba: bytes)
    }

    init(width: Int, height: Int, rgba: Data) {
        self.width = width
        self.height = height
        self.rgba = rgba
    }

    func image() throws -> CGImage {
        try Self.image(rgba, width: width, height: height, bits: 16, format: Self.format)
    }

    private static func image(
        _ bytes: Data,
        width: Int,
        height: Int,
        bits: Int,
        format: UInt32,
    ) throws -> CGImage {
        guard let provider = CGDataProvider(data: bytes as CFData),
              let image = CGImage(
                  width: width,
                  height: height,
                  bitsPerComponent: bits,
                  bitsPerPixel: bits * 4,
                  bytesPerRow: width * bits / 2,
                  space: space,
                  bitmapInfo: .init(rawValue: format),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: false,
                  intent: .defaultIntent,
              )
        else { throw Failure.conversion }
        return image
    }

    struct Difference: Sendable {
        let image: CGImage
        let changed: Int
        let matchingTranslucent: Bool
        let onlyBefore: Int
        let onlyAfter: Int
    }

    func difference(from old: Self) throws -> Difference {
        let w = max(width, old.width), h = max(height, old.height)
        let count = try Self.count(width: w, height: h)
        var output = [UInt8](repeating: 0, count: count * 4)
        var changed = 0, before = 0, after = 0
        var matchingTranslucent = false
        try old.rgba.withUnsafeBytes { (previous: UnsafeRawBufferPointer) in
            try rgba.withUnsafeBytes { (current: UnsafeRawBufferPointer) in
                for y in 0 ..< h {
                    try Task.checkCancellation()
                    for x in 0 ..< w {
                        let out = (y * w + x) * 4
                        let a = (y * old.width + x) * 8, b = (y * width + x) * 8
                        let hasA = x < old.width && y < old.height
                        let hasB = x < width && y < height
                        guard hasA || hasB else { continue }
                        output[out + 3] = 255
                        if hasA != hasB {
                            if hasA {
                                before += 1
                            } else {
                                after += 1
                            }
                            let stripe = ((hasA ? x + y : x - y) & 7) < 4
                            output[out] = stripe ? 245 : 50
                            output[out + 1] = stripe ? 189 : 45
                            output[out + 2] = stripe ? 53 : 38
                        } else if previous
                            .loadUnaligned(fromByteOffset: a, as: UInt64.self) != current
                            .loadUnaligned(
                                fromByteOffset: b,
                                as: UInt64.self,
                            )
                        {
                            changed += 1
                            output[out] = 255
                            output[out + 1] = 60
                            output[out + 2] = 156
                        } else {
                            // ImageIO can deliver already-premultiplied 8-bit
                            // input on iOS. Matching decoded colors can then
                            // conceal a source difference at partial opacity.
                            let alpha = current.loadUnaligned(
                                fromByteOffset: b + 6,
                                as: UInt16.self,
                            )
                            if alpha > 0, alpha < UInt16.max {
                                matchingTranslucent = true
                            }
                            // Use the high byte of each little-endian channel for the dim
                            // reference.
                            let grey =
                                UInt8((Int(current[b + 1]) + Int(current[b + 3]) +
                                        Int(current[b + 5])) / 12)
                            output[out] = grey
                            output[out + 1] = grey
                            output[out + 2] = grey
                        }
                    }
                }
            }
        }
        let maskFormat = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast
            .rawValue
        return try Difference(
            image: Self.image(Data(output), width: w, height: h, bits: 8, format: maskFormat),
            changed: changed,
            matchingTranslucent: matchingTranslucent,
            onlyBefore: before,
            onlyAfter: after,
        )
    }
}
