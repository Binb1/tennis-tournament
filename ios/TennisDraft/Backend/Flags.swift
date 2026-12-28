import Foundation

/// Country flags (src/lib/flags.ts): the API gives 3-letter codes, IOC style (GER, SUI) or ISO 3166 (DEU, CHE).
nonisolated enum Flag {
    private static let iso2: [String: String] = [
        "ALG": "DZ", "AND": "AD", "ARG": "AR", "ARM": "AM", "AUS": "AU", "AUT": "AT", "AZE": "AZ", "BAH": "BS",
        "BAR": "BB", "BEL": "BE", "BIH": "BA", "BLR": "BY", "BOL": "BO", "BRA": "BR", "BUL": "BG", "CAN": "CA",
        "CHI": "CL", "CHN": "CN", "COL": "CO", "CRC": "CR", "CRO": "HR", "CYP": "CY", "CZE": "CZ", "DEN": "DK",
        "DOM": "DO", "ECU": "EC", "EGY": "EG", "ESA": "SV", "ESP": "ES", "EST": "EE", "FIN": "FI", "FRA": "FR",
        "GBR": "GB", "GEO": "GE", "GER": "DE", "GRE": "GR", "GUA": "GT", "HKG": "HK", "HUN": "HU", "INA": "ID",
        "IND": "IN", "IRI": "IR", "IRL": "IE", "ISR": "IL", "ITA": "IT", "JAM": "JM", "JPN": "JP", "KAZ": "KZ",
        "KOR": "KR", "KSA": "SA", "LAT": "LV", "LBN": "LB", "LIB": "LB", "LTU": "LT", "LUX": "LU", "MAR": "MA",
        "MAS": "MY", "MDA": "MD", "MEX": "MX", "MKD": "MK", "MLT": "MT", "MNE": "ME", "MON": "MC", "NED": "NL",
        "NGR": "NG", "NOR": "NO", "NZL": "NZ", "PAK": "PK", "PAR": "PY", "PER": "PE", "PHI": "PH", "POL": "PL",
        "POR": "PT", "PUR": "PR", "QAT": "QA", "ROU": "RO", "RSA": "ZA", "RUS": "RU", "SLO": "SI", "SRB": "RS",
        "SUI": "CH", "SVK": "SK", "SWE": "SE", "THA": "TH", "TPE": "TW", "TUN": "TN", "TUR": "TR", "UAE": "AE",
        "UKR": "UA", "URU": "UY", "USA": "US", "UZB": "UZ", "VEN": "VE", "VIE": "VN", "ZIM": "ZW", "BHS": "BS",
        "BRB": "BB", "BGR": "BG", "CHL": "CL", "CRI": "CR", "DNK": "DK", "DZA": "DZ", "DEU": "DE", "GTM": "GT",
        "HRV": "HR", "IDN": "ID", "IRN": "IR", "LVA": "LV", "MYS": "MY", "MCO": "MC", "NLD": "NL", "NGA": "NG",
        "PRY": "PY", "PHL": "PH", "PRT": "PT", "PRI": "PR", "ROM": "RO", "SAU": "SA", "SLV": "SV", "SVN": "SI",
        "CHE": "CH", "TWN": "TW", "ARE": "AE", "URY": "UY", "VNM": "VN", "ZAF": "ZA", "ZWE": "ZW", "GRC": "GR",
        "MNG": "MN", "LKA": "LK", "SGP": "SG",
    ]

    /// The emoji flag of a 3-letter code, or nil when the code is unknown.
    static func emoji(_ code: String?) -> String? {
        guard let code else { return nil }
        let c = code.trimmingCharacters(in: .whitespaces).uppercased()
        let two = c.count == 2 && c.allSatisfy(\.isLetter) ? c : iso2[c]
        guard let two else { return nil }
        return String(String.UnicodeScalarView(two.unicodeScalars.compactMap { UnicodeScalar(0x1F1E6 + $0.value - 65) }))
    }
}
