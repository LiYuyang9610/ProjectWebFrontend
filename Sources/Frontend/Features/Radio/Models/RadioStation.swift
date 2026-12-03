/// A station returned by radio-browser.info (only the fields the UI needs).
/// See the Station schema at https://api.radio-browser.info/
///
/// Decoding is lenient: missing or mistyped fields fall back to defaults, so one bad record
/// cannot fail decoding of the whole page.
struct RadioStation: Decodable, Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let streamURL: String
    let homepage: String
    let faviconURL: String
    let country: String
    let codec: String
    let bitrate: Int
    let tags: [String]
    let isHLS: Bool

    private enum CodingKeys: String, CodingKey {
        case stationuuid
        case name
        case url
        case urlResolved = "url_resolved"
        case homepage
        case favicon
        case country
        case codec
        case bitrate
        case tags
        case hls
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        func string(_ key: CodingKeys) -> String {
            let value = (try? container.decodeIfPresent(String.self, forKey: key)) ?? nil
            return (value ?? "").trimmed
        }
        func int(_ key: CodingKeys) -> Int {
            ((try? container.decodeIfPresent(Int.self, forKey: key)) ?? nil) ?? 0
        }

        let resolvedURL = string(.urlResolved)
        let name = string(.name)

        id = string(.stationuuid)
        self.name = name.isEmpty ? "Untitled station" : name
        streamURL = resolvedURL.isEmpty ? string(.url) : resolvedURL
        homepage = string(.homepage)
        faviconURL = string(.favicon)
        country = string(.country)
        codec = string(.codec)
        bitrate = int(.bitrate)
        isHLS = int(.hls) != 0
        tags = Self.parseTags(string(.tags))
    }

    /// Whether the station can be played. Only https:// streams count: on an HTTPS page the browser
    /// blocks (or fails to auto-upgrade) http:// media as mixed content.
    var isPlayable: Bool {
        !id.isEmpty && streamURL.hasPrefix("https://")
    }

    // MARK: - Display

    var displayTags: ArraySlice<String> {
        tags.prefix(3)
    }

    /// e.g. "Germany · MP3 · 128 kbps"
    var metaLine: String {
        var parts: [String] = []
        if !country.isEmpty { parts.append(country) }
        if !codec.isEmpty { parts.append(codec) }
        if bitrate > 0 { parts.append("\(bitrate) kbps") }
        if isHLS { parts.append("HLS") }
        return parts.joined(separator: " · ")
    }

    var hasArtwork: Bool {
        faviconURL.hasPrefix("https://") || faviconURL.hasPrefix("http://")
    }

    private static func parseTags(_ raw: String) -> [String] {
        var result: [String] = []
        for part in raw.split(separator: ",") {
            let tag = String(part).trimmed
            if !tag.isEmpty && !result.contains(tag) {
                result.append(tag)
            }
        }
        return result
    }
}

extension String {
    /// The string without leading and trailing whitespace.
    var trimmed: String {
        var slice = Substring(self)
        while let first = slice.first, first.isWhitespace { slice.removeFirst() }
        while let last = slice.last, last.isWhitespace { slice.removeLast() }
        return String(slice)
    }
}
