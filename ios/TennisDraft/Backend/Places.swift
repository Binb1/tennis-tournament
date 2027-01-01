import Foundation

/// The seven parts of the season, in order: each has the colour of the courts it is played on (src/components/season/places.ts).
nonisolated enum CourtPart: CaseIterable, Sendable {
    case australia, sunshine, clay, grass, summer, asia, indoor

    /// From the tournament's style, else from the day it starts: the calendar has the same shape every year.
    init(_ tournament: Tournament) {
        switch tournament.theme {
        case "ao": self = .australia
        case "indianwells", "miami": self = .sunshine
        case "montecarlo", "madrid", "rome", "clay": self = .clay
        case "wimbledon": self = .grass
        case "canada", "cincinnati", "usopen": self = .summer
        case "shanghai": self = .asia
        case "paris": self = .indoor
        default:
            let day = tournament.startsAt.map { Calendar.current.dateComponents([.month, .day], from: $0) }.map { $0.month! * 100 + $0.day! } ?? 700
            self = switch day {
            case ..<130: .australia
            case ..<325: .sunshine
            case ..<605: .clay
            case ..<710: .grass
            case ..<914: .summer
            case ..<1016: .asia
            default: .indoor
            }
        }
    }
}

/// Where a tournament is: a name short enough for a small card ("Rome"), and its point on the globe.
nonisolated struct Place: Hashable, Sendable {
    let longitude, latitude: Double
    private let names: [String: String]

    private init(_ longitude: Double, _ latitude: Double, _ name: String, fr: String? = nil, es: String? = nil) {
        (self.longitude, self.latitude) = (longitude, latitude)
        names = ["en": name, "fr": fr ?? name, "es": es ?? name]
    }

    var name: String { names[Bundle.main.preferredLocalizations.first ?? "en"] ?? names["en"]! }

    /// By its style, else by its official name without the year. nil: not in the table, or a test tournament, which can borrow any style.
    static func of(_ tournament: Tournament, name: String) -> Place? {
        (tournament.test ? nil : tournament.theme.flatMap { all[$0] }) ?? all[name]
    }

    private static let all: [String: Place] = [
        "ao": Place(145.0, -37.8, "Australian Open"),
        "clay": Place(2.3, 48.85, "Roland-Garros"),
        "wimbledon": Place(-0.21, 51.43, "Wimbledon"),
        "usopen": Place(-73.8, 40.7, "US Open"),
        "indianwells": Place(-116.3, 33.7, "Indian Wells"),
        "miami": Place(-80.2, 25.9, "Miami"),
        "montecarlo": Place(7.4, 43.7, "Monte-Carlo", es: "Montecarlo"),
        "madrid": Place(-3.7, 40.4, "Madrid"),
        "rome": Place(12.5, 41.9, "Rome", es: "Roma"),
        "canada": Place(-79.4, 43.7, "Canada", es: "Canadá"),
        "cincinnati": Place(-84.3, 39.3, "Cincinnati"),
        "shanghai": Place(121.5, 31.2, "Shanghai", es: "Shanghái"),
        "paris": Place(2.23, 48.9, "Paris", es: "París"),
        "Brisbane International": Place(153.0, -27.5, "Brisbane"),
        "Hong Kong Tennis Open": Place(114.2, 22.3, "Hong Kong"),
        "Adelaide International": Place(138.6, -34.9, "Adelaide", fr: "Adélaïde", es: "Adelaida"),
        "ASB Classic": Place(174.8, -36.9, "Auckland"),
        "Open Occitanie": Place(3.9, 43.6, "Montpellier"),
        "Dallas Open": Place(-96.8, 32.8, "Dallas"),
        "ABN AMRO Open": Place(4.5, 51.9, "Rotterdam", es: "Róterdam"),
        "Argentina Open": Place(-58.4, -34.6, "Buenos Aires"),
        "Qatar Open": Place(51.5, 25.3, "Doha"),
        "Rio Open": Place(-43.2, -22.9, "Rio", es: "Río"),
        "Delray Beach Open": Place(-80.1, 26.5, "Delray Beach"),
        "Abierto Mexicano Telcel": Place(-99.9, 16.9, "Acapulco"),
        "Dubai Tennis Championships": Place(55.3, 25.2, "Dubai", fr: "Dubaï", es: "Dubái"),
        "Chile Open": Place(-70.7, -33.4, "Santiago"),
        "Tiriac Open": Place(26.1, 44.4, "Bucharest", fr: "Bucarest", es: "Bucarest"),
        "U.S. Men's Clay Court Championship": Place(-95.4, 29.8, "Houston"),
        "Grand Prix Hassan II": Place(-8.0, 31.6, "Marrakech"),
        "Barcelona Open": Place(2.2, 41.4, "Barcelona", fr: "Barcelone"),
        "BMW Open": Place(11.6, 48.1, "Munich", es: "Múnich"),
        "Hamburg Open": Place(10.0, 53.6, "Hamburg", fr: "Hambourg", es: "Hamburgo"),
        "Geneva Open": Place(6.1, 46.2, "Geneva", fr: "Genève", es: "Ginebra"),
        "Libema Open": Place(5.3, 51.7, "Den Bosch", fr: "Bois-le-Duc"),
        "Boss Open": Place(9.2, 48.8, "Stuttgart"),
        "Terra Wortmann Open": Place(8.4, 52.1, "Halle"),
        "Queen's Club Championships": Place(-0.21, 51.49, "Queen's"),
        "Mallorca Championships": Place(2.5, 39.5, "Mallorca", fr: "Majorque"),
        "Eastbourne Open": Place(0.3, 50.8, "Eastbourne"),
        "Nordea Open": Place(12.9, 56.4, "Båstad"),
        "Swiss Open Gstaad": Place(7.3, 46.5, "Gstaad"),
        "Croatia Open Umag": Place(13.5, 45.4, "Umag"),
        "Generali Open Kitzbühel": Place(12.4, 47.4, "Kitzbühel"),
        "Estoril Open": Place(-9.4, 38.7, "Estoril"),
        "DC Open": Place(-77.0, 38.9, "Washington"),
        "Los Cabos Open": Place(-109.9, 22.9, "Los Cabos"),
        "Winston-Salem Open": Place(-80.2, 36.1, "Winston-Salem"),
        "Chengdu Open": Place(104.1, 30.7, "Chengdu"),
        "Hangzhou Open": Place(120.2, 30.3, "Hangzhou"),
        "Japan Open": Place(139.7, 35.7, "Tokyo", es: "Tokio"),
        "China Open": Place(116.4, 39.9, "Beijing", fr: "Pékin", es: "Pekín"),
        "Almaty Open": Place(76.9, 43.2, "Almaty"),
        "Stockholm Open": Place(18.1, 59.3, "Stockholm", es: "Estocolmo"),
        "Grand Prix Auvergne-Rhône-Alpes": Place(4.8, 45.8, "Lyon"),
        "Swiss Indoors Basel": Place(7.6, 47.6, "Basel", fr: "Bâle", es: "Basilea"),
        "Erste Bank Open": Place(16.4, 48.2, "Vienna", fr: "Vienne", es: "Viena"),
        "European Open": Place(4.35, 50.85, "Brussels", fr: "Bruxelles", es: "Bruselas"),
    ]
}
