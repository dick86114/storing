import Foundation

/// 单遍 HTML 实体解码器，避免二次解码（如 `&amp;lt;` 只解一次为 `&lt;`）。
public enum HTMLEntityDecoder: Sendable {
    private static let namedEntities: [String: String] = [
        "amp": "&",
        "lt": "<",
        "gt": ">",
        "quot": "\"",
        "apos": "'",
        "nbsp": " ",
        "mdash": "—",
        "ndash": "–",
        "hellip": "…",
        "lsquo": "‘",
        "rsquo": "’",
        "ldquo": "“",
        "rdquo": "”",
        "middot": "·",
        "copy": "©",
        "reg": "®",
        "trade": "™",
    ]

    public static func decode(_ text: String) -> String {
        guard text.contains("&") else { return text }

        var output = String()
        output.reserveCapacity(text.count)

        let scalars = text.unicodeScalars
        var index = scalars.startIndex

        while index < scalars.endIndex {
            let scalar = scalars[index]
            guard scalar == "&" else {
                output.unicodeScalars.append(scalar)
                index = scalars.index(after: index)
                continue
            }

            let nameStart = scalars.index(after: index)
            var scan = nameStart
            var count = 0
            var semicolonIndex: String.UnicodeScalarView.Index?

            while scan < scalars.endIndex, count < 12 {
                let current = scalars[scan]
                if current == ";" {
                    semicolonIndex = scan
                    break
                }
                if current == "&" || current.properties.isWhitespace {
                    break
                }
                scan = scalars.index(after: scan)
                count += 1
            }

            if let semicolonIndex {
                let entityBody = String(scalars[nameStart..<semicolonIndex])
                if let decoded = decodeEntity(entityBody) {
                    output.append(decoded)
                    index = scalars.index(after: semicolonIndex)
                    continue
                }
            }

            output.unicodeScalars.append(scalar)
            index = scalars.index(after: index)
        }

        return output
    }

    private static func decodeEntity(_ body: String) -> String? {
        guard !body.isEmpty else { return nil }
        if body.hasPrefix("#") {
            let digitsStart = body.index(after: body.startIndex)
            let remainder = body[digitsStart...]
            guard !remainder.isEmpty else { return nil }

            let codePoint: UInt32?
            if remainder.hasPrefix("x") || remainder.hasPrefix("X") {
                let hexPart = remainder.dropFirst()
                codePoint = !hexPart.isEmpty ? UInt32(hexPart, radix: 16) : nil
            } else {
                codePoint = UInt32(remainder, radix: 10)
            }

            guard let codePoint, codePoint > 0, let scalar = UnicodeScalar(codePoint) else {
                return nil
            }
            return String(scalar)
        }

        return namedEntities[body.lowercased()]
    }
}

public extension String {
    var decodingHTMLEntities: String {
        HTMLEntityDecoder.decode(self)
    }
}
