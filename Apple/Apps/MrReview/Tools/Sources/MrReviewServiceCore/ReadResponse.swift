import Foundation
import HTTPTypes
import Hummingbird
import MrReviewAPI
import zlib

/// Only successful authenticated reads reach conditional handling. A validator
/// can save a transfer but cannot bypass source, device or build checks.
struct ReadResponse {
    let bytes: Data
    let type: String
    var next: String?
    var discussionOrder: DiscussionOrder?

    func response(to request: HTTPRequest) -> Response {
        var headers: HTTPFields = [.contentType: type, .cacheControl: "no-store"]
        headers[HTTPField.Name("X-Content-Type-Options")!] = "nosniff"
        headers[HTTPField.Name("X-Mr-Review-Build")!] = ReviewBuild.id
        headers[HTTPField.Name("X-Mr-Review-Next")!] = next
        headers[HTTPField.Name(DiscussionOrder.header)!] = discussionOrder?.headerValue
        var data = bytes
        if request.method == .get {
            // Weak comparison allows gzip and identity to share a validator.
            // The continuation is part of the representation, even on empty pages.
            let tag = "W/\"" + digest(bytes) + "-" + digest(Data((next ?? "").utf8)) + "\""
            headers[.cacheControl] = "private, no-cache"
            headers[.vary] = "Authorization, Accept-Encoding, X-Mr-Review-Build, X-Mr-Review-Service, X-Mr-Review-Device"
            headers[HTTPField.Name("ETag")!] = tag
            if let validators = request.headerFields[.ifNoneMatch],
               validators.split(separator: ",").contains(where: {
                   let value = $0.trimmingCharacters(in: .whitespaces)
                   return value == "*" || value == tag || value == String(tag.dropFirst(2))
               })
            {
                return Response(status: .notModified, headers: headers)
            }
            if type == "application/json", bytes.count >= 1024,
               Self.acceptsGzip(request.headerFields[.acceptEncoding]),
               let compressed = Self.gzip(bytes), compressed.count < bytes.count
            {
                data = compressed
                headers[.contentEncoding] = "gzip"
            }
        }
        return Response(status: .ok, headers: headers, body: .init(byteBuffer: .init(bytes: data)))
    }

    private static func acceptsGzip(_ value: String?) -> Bool {
        for coding in (value ?? "").lowercased().split(separator: ",") {
            let parts = coding.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.first == "gzip" else { continue }
            return parts.dropFirst().allSatisfy { field in
                guard field.hasPrefix("q="),
                      let q = Double(field.dropFirst(2)) else { return false }
                return q > 0 && q <= 1
            }
        }
        return false
    }

    private static func gzip(_ bytes: Data) -> Data? {
        var stream = z_stream()
        guard deflateInit2_(
            &stream,
            Z_BEST_SPEED,
            Z_DEFLATED,
            MAX_WBITS + 16,
            8,
            Z_DEFAULT_STRATEGY,
            ZLIB_VERSION,
            Int32(MemoryLayout<z_stream>.size),
        ) ==
            Z_OK
        else { return nil }
        defer { deflateEnd(&stream) }
        // Stop if the encoded body would be larger. The original is already bounded.
        var output = Data(count: bytes.count)
        let status = bytes.withUnsafeBytes { (input: UnsafeRawBufferPointer) in
            output.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) in
                stream
                    .next_in = UnsafeMutablePointer(mutating: input.bindMemory(to: Bytef.self)
                        .baseAddress)
                stream.avail_in = uInt(input.count)
                stream.next_out = buffer.bindMemory(to: Bytef.self).baseAddress
                stream.avail_out = uInt(buffer.count)
                return deflate(&stream, Z_FINISH)
            }
        }
        guard status == Z_STREAM_END else { return nil }
        output.count = Int(stream.total_out)
        return output
    }
}
