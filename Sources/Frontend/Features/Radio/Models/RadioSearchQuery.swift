/// Station search criteria. An empty string means "any".
struct RadioSearchQuery: Equatable, Sendable {
    var name: String = ""
    var countryCode: String = ""
    var tag: String = ""

    var isEmpty: Bool {
        name.isEmpty && countryCode.isEmpty && tag.isEmpty
    }
}

/// A filter option (dropdown entry / genre chip).
struct RadioFilterOption: Equatable, Sendable {
    let value: String
    let label: String
}

/// Predefined filter options. Countries use ISO 3166-1 alpha-2 codes; genres use radio-browser's
/// lowercase English tags.
enum RadioCatalog {
    static let countries: [RadioFilterOption] = [
        RadioFilterOption(value: "", label: "All countries"),
        RadioFilterOption(value: "CN", label: "China"),
        RadioFilterOption(value: "HK", label: "Hong Kong"),
        RadioFilterOption(value: "TW", label: "Taiwan"),
        RadioFilterOption(value: "JP", label: "Japan"),
        RadioFilterOption(value: "KR", label: "South Korea"),
        RadioFilterOption(value: "SG", label: "Singapore"),
        RadioFilterOption(value: "US", label: "United States"),
        RadioFilterOption(value: "GB", label: "United Kingdom"),
        RadioFilterOption(value: "DE", label: "Germany"),
        RadioFilterOption(value: "FR", label: "France"),
        RadioFilterOption(value: "CA", label: "Canada"),
        RadioFilterOption(value: "AU", label: "Australia"),
    ]

    static let tags: [RadioFilterOption] = [
        RadioFilterOption(value: "pop", label: "Pop"),
        RadioFilterOption(value: "rock", label: "Rock"),
        RadioFilterOption(value: "jazz", label: "Jazz"),
        RadioFilterOption(value: "classical", label: "Classical"),
        RadioFilterOption(value: "electronic", label: "Electronic"),
        RadioFilterOption(value: "chillout", label: "Chillout"),
        RadioFilterOption(value: "lofi", label: "Lo-Fi"),
        RadioFilterOption(value: "news", label: "News"),
        RadioFilterOption(value: "talk", label: "Talk"),
    ]
}
