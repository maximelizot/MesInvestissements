import Foundation

/// Les dates sont des textes « 2026-12-25 » : elles se comparent directement et ne dépendent pas du fuseau.
enum Jour {
    static let fr = Locale(identifier: "fr_FR")
    static let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.locale = fr; return c }()

    static func texte(_ d: Date) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    static var aujourdhui: String { texte(Date()) }
    static func date(_ s: String) -> Date {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return .distantPast }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) ?? .distantPast
    }
    static func valide(_ s: String) -> Bool { s.wholeMatch(of: #/\d{4}-\d\d-\d\d/#) != nil }
    /// Le 31 devient le dernier jour des mois plus courts.
    static func plusMois(_ s: String, _ n: Int) -> String {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return s }
        let k = p[0] * 12 + p[1] - 1 + n, a = k / 12, m = k % 12 + 1
        let fin = m == 2 ? (a % 4 == 0 && a % 100 != 0 || a % 400 == 0 ? 29 : 28) : [4, 6, 9, 11].contains(m) ? 30 : 31
        func z(_ x: Int) -> String { x < 10 ? "0\(x)" : "\(x)" }
        return "\(a)-\(z(m))-\(z(min(p[2], fin)))"
    }
    static func veille(_ s: String) -> String { texte(cal.date(byAdding: .day, value: -1, to: date(s)) ?? date(s)) }
    static func jours(_ a: String, _ b: String) -> Int { cal.dateComponents([.day], from: date(a), to: date(b)).day ?? 0 }

    private static let style = Date.FormatStyle(locale: fr)
    /// 25 déc. 2026
    static func long(_ s: String) -> String {
        let t = date(s).formatted(style.day().month(.abbreviated).year())
        return t.hasPrefix("1 ") ? "1er " + t.dropFirst(2) : t
    }
    /// déc. 2026
    static func mois(_ s: String) -> String { date(s).formatted(style.month(.abbreviated).year()) }
    /// décembre 2026
    static func moisLong(_ s: String) -> String { date(s).formatted(style.month(.wide).year()) }
}

enum Fmt {
    private static func rond(_ x: Double, _ f: Double) -> Double { let r = (x * f).rounded() / f; return r == 0 ? 0 : r }
    private static func euros(_ x: Double, _ dec: Int, signe: Bool = false) -> String {
        let s = FloatingPointFormatStyle<Double>.Currency(code: "EUR", locale: Jour.fr).precision(.fractionLength(dec))
        return rond(x, dec == 0 ? 1 : 100).formatted(signe ? s.sign(strategy: .always(showZero: false)) : s)
    }
    static func e0(_ x: Double) -> String { euros(x, 0) }
    static func e2(_ x: Double) -> String { euros(x, 2) }
    static func gain(_ x: Double) -> String { euros(x, 0, signe: true) }
    /// Performance signée : +12,3 %
    static func perf(_ x: Double?) -> String {
        guard let x, x.isFinite else { return "—" }
        return rond(x, 1000).formatted(FloatingPointFormatStyle<Double>.Percent(locale: Jour.fr).precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
    }
    static func pct(_ x: Double, _ dec: Int = 0) -> String {
        x.formatted(FloatingPointFormatStyle<Double>.Percent(locale: Jour.fr).precision(.fractionLength(0...dec)))
    }
    static func part(_ v: Double, _ total: Double) -> String {
        guard total > 0, v > 0 else { return "0 %" }
        return v / total < 0.01 ? "< 1 %" : pct(v / total)
    }
    /// Pour préremplir un champ : 1250,5
    static func champ(_ x: Double) -> String { x.formatted(.number.grouping(.never).precision(.fractionLength(0...4)).locale(Jour.fr)) }
    static func pluriel(_ n: Int, _ mot: String) -> String { "\(n) \(mot)\(n > 1 ? "s" : "")" }

    /// « 1 250,50 », « 1.250,50 » ou « 1250.5 ». Vide : nil. Illisible : erreur.
    static func nombre(_ texte: String, _ champ: String) throws -> Double? {
        var s = texte.filter { !$0.isWhitespace && $0 != "€" && $0 != "%" }
        if s.isEmpty { return nil }
        if let v = s.lastIndex(of: ","), let p = s.lastIndex(of: ".") { s = s.replacingOccurrences(of: v > p ? "." : ",", with: "") }
        s = s.replacingOccurrences(of: ",", with: ".")
        guard s.wholeMatch(of: #/\d{1,12}(\.\d+)?/#) != nil, let x = Double(s) else { throw Invalide("\(champ) : écris un nombre comme 1 250,50.") }
        return x
    }
    static func montant(_ texte: String, _ champ: String) throws -> Double? { try nombre(texte, champ).map(cents) }
    static func montantRequis(_ texte: String, _ champ: String) throws -> Double {
        guard let x = try montant(texte, champ), x > 0 else { throw Invalide("\(champ) : indique un montant.") }
        return x
    }
}

struct Invalide: LocalizedError { let errorDescription: String?; init(_ t: String) { errorDescription = t } }
func cents(_ x: Double) -> Double { (x * 100 + 0.5).rounded(.down) / 100 }
