import SwiftUI
import Charts

enum Duree: Int, CaseIterable, Identifiable {
    case six = 6, an = 12, cinq = 60, tout = 0
    var id: Int { rawValue }
    var nom: String { switch self { case .six: "6 mois"; case .an: "1 an"; case .cinq: "5 ans"; case .tout: "Tout" } }
    var mois: Int? { self == .tout ? nil : rawValue }
}
struct ChoixDuree: View {
    @Binding var duree: Duree
    var body: some View { Picker("Période", selection: $duree) { ForEach(Duree.allCases) { Text($0.nom).tag($0) } }.pickerStyle(.segmented) }
}
private func court(_ v: Double) -> String { abs(v) >= 10_000 ? "\((v / 1000).formatted(.number.precision(.fractionLength(0...1)).locale(Jour.fr))) k€" : Fmt.e0(v) }
private func plage(_ v: [Double], zero: Bool = false) -> ClosedRange<Double> {
    let lo = zero ? min(0, v.min() ?? 0) : v.min() ?? 0, hi = zero ? max(0, v.max() ?? 0) : v.max() ?? 1, m = max((hi - lo) * 0.08, 1)
    return (zero && lo == 0 ? 0 : lo - m)...(zero && hi == 0 ? 0 : hi + m)
}
private struct Bulle<C: View>: View {
    @ViewBuilder var contenu: C
    var body: some View { VStack(alignment: .leading, spacing: 1) { contenu }.font(.caption).padding(8).background(.background, in: .rect(cornerRadius: 10)).overlay { RoundedRectangle(cornerRadius: 10).stroke(.separator) } }
}
private struct PasAssez: View { var body: some View { Text("Pas encore assez de dates pour tracer une courbe.").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 160) } }
private extension View {
    func axes() -> some View {
        chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { v in AxisGridLine(); AxisValueLabel { if let x = v.as(Double.self) { Text(court(x)) } } } }
    }
}

/// Valorisation et argent placé. Verte au-dessus du placé, rouge en dessous.
struct Courbe: View {
    var points: [Point]
    /// Fait comme si l'argent retiré était resté.
    var brut: Bool
    @State private var choix: Date?
    private struct P { var d: Date, v: Double, n: Double }
    private struct Troncon: Identifiable { var id: Int, bas: Bool, p: [P] }

    private var pts: [P] { points.map { P(d: Jour.date($0.d), v: brut ? $0.s.neuf + $0.s.gain : $0.s.val, n: brut ? $0.s.neuf : $0.s.place) } }
    /// Coupe la courbe là où elle croise l'argent placé.
    private func troncons(_ l: [P]) -> [Troncon] {
        var r: [Troncon] = []
        for (i, p) in l.enumerated() {
            let bas = p.v < p.n - 0.005
            guard let t = r.last else { r.append(Troncon(id: 0, bas: bas, p: [p])); continue }
            if t.bas == bas { r[r.count - 1].p.append(p); continue }
            let o = l[i - 1], a = o.v - o.n, b = p.v - p.n, k = a == b ? 0 : min(1, max(0, a / (a - b)))
            let z = P(d: o.d.addingTimeInterval(p.d.timeIntervalSince(o.d) * k), v: o.v + (p.v - o.v) * k, n: 0)
            r[r.count - 1].p.append(z); r.append(Troncon(id: r.count, bas: bas, p: [z, p]))
        }
        return r
    }
    var body: some View {
        let l = pts, dom = plage(l.flatMap { [$0.v, $0.n] })
        if l.count < 2 { PasAssez() } else {
            Chart {
                ForEach(troncons(l)) { t in
                    ForEach(Array(t.p.enumerated()), id: \.offset) { _, p in
                        AreaMark(x: .value("Date", p.d), yStart: .value("Bas", dom.lowerBound), yEnd: .value("Valorisation", p.v), series: .value("Tronçon", "a\(t.id)")).foregroundStyle((t.bas ? Color.courbeRouge : .courbeVerte).opacity(0.12))
                        LineMark(x: .value("Date", p.d), y: .value("Valorisation", p.v), series: .value("Tronçon", "l\(t.id)")).foregroundStyle(t.bas ? Color.courbeRouge : .courbeVerte).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    }
                }
                ForEach(Array(l.enumerated()), id: \.offset) { _, p in
                    LineMark(x: .value("Date", p.d), y: .value("Placé", p.n), series: .value("Tronçon", "place")).foregroundStyle(Color.secondary).lineStyle(StrokeStyle(lineWidth: 2, dash: [3, 5]))
                }
                if let choix, let p = points.min(by: { abs(Jour.date($0.d).timeIntervalSince(choix)) < abs(Jour.date($1.d).timeIntervalSince(choix)) }) {
                    RuleMark(x: .value("Date", Jour.date(p.d))).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            Bulle {
                                Text(Jour.long(p.d)).bold()
                                Text("\(brut ? "Avec retraits" : "Valorisation") \(Fmt.e0(brut ? p.s.neuf + p.s.gain : p.s.val))")
                                Text("\(brut ? "Total versé" : "Placé") \(Fmt.e0(brut ? p.s.neuf : p.s.place))")
                                Text("Gain \(Fmt.gain(p.s.gain)) (\(Fmt.perf(p.s.perf)))").foregroundStyle(Color.signe(p.s.gain))
                            }
                        }
                }
            }.chartYScale(domain: dom).axes().chartXSelection(value: $choix).frame(height: 220)
                .accessibilityLabel("Valorisation et argent placé dans le temps")
        }
    }
}

struct Barres: View {
    var periodes: [Periode], parAn: Bool
    @State private var choix: Date?
    var body: some View {
        let u: Calendar.Component = parAn ? .year : .month
        if periodes.isEmpty { PasAssez() } else {
            Chart {
                ForEach(periodes) { p in
                    BarMark(x: .value("Période", Jour.date(p.debut), unit: u), y: .value("Gain", p.gain), width: .ratio(0.7)).foregroundStyle(p.gain < 0 ? Color.courbeRouge : .courbeVerte).cornerRadius(4)
                }
                RuleMark(y: .value("Zéro", 0)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1))
                if let choix, let p = periodes.first(where: { Jour.cal.isDate(Jour.date($0.debut), equalTo: choix, toGranularity: u) }) {
                    RuleMark(x: .value("Période", Jour.date(p.debut), unit: u)).foregroundStyle(.clear)
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            Bulle { Text(parAn ? p.nom : Jour.moisLong(p.debut)).bold(); Text("Gain \(Fmt.gain(p.gain)) (\(Fmt.perf(p.perf)))").foregroundStyle(Color.signe(p.gain)) }
                        }
                }
            }.chartYScale(domain: plage(periodes.map(\.gain), zero: true)).axes().chartXSelection(value: $choix).frame(height: 180)
                .accessibilityLabel("Gain ou perte par \(parAn ? "année" : "mois")")
        }
    }
}

struct Portion: Identifiable { var nom: String, couleur: Int, v: Double; var id: String { nom + "\(couleur)" } }
struct Anneau: View {
    var portions: [Portion]
    var body: some View {
        let l = portions.filter { $0.v > 0 }, t = l.reduce(0) { $0 + $1.v }
        if !l.isEmpty {
            HStack(spacing: 20) {
                Chart(Array(l.enumerated()), id: \.offset) { _, p in SectorMark(angle: .value(p.nom, p.v), innerRadius: .ratio(0.6), angularInset: l.count > 1 ? 1 : 0).foregroundStyle(Color.serie(p.couleur)) }
                    .frame(width: 110, height: 110).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(Array(l.enumerated()), id: \.offset) { _, p in
                        HStack(spacing: 8) { Pastille(c: p.couleur); Text(p.nom).lineLimit(2); Spacer(minLength: 4); Text(Fmt.part(p.v, t)).fontWeight(.medium).monospacedDigit() }.font(.subheadline).accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

/// Investissements, épargne et immobilier empilés, avec le total au-dessus.
struct Aires: View {
    var points: [PointPatrimoine]
    @State private var choix: Date?
    private static let parties: [(String, KeyPath<PointPatrimoine, Double>, Int)] = [("Investissements", \.inv, 0), ("Épargne", \.ep, 3), ("Immobilier", \.im, 2)]
    var body: some View {
        if points.count < 2 { PasAssez() } else {
            Chart {
                ForEach(0..<3, id: \.self) { i in
                    ForEach(points) { p in
                        let bas = Self.parties[..<i].reduce(0) { $0 + max(0, p[keyPath: $1.1]) }
                        AreaMark(x: .value("Date", Jour.date(p.d)), yStart: .value("Bas", bas), yEnd: .value("Haut", bas + max(0, p[keyPath: Self.parties[i].1])), series: .value("Partie", Self.parties[i].0)).foregroundStyle(Color.serie(Self.parties[i].2).opacity(0.55))
                    }
                }
                ForEach(points) { p in LineMark(x: .value("Date", Jour.date(p.d)), y: .value("Total", p.total), series: .value("Partie", "total")).foregroundStyle(Color.primary).lineStyle(StrokeStyle(lineWidth: 2.5, lineJoin: .round)) }
                if points.contains(where: { $0.inv > 0 }) {
                    ForEach(points) { p in LineMark(x: .value("Date", Jour.date(p.d)), y: .value("Placé", max(0, p.place)), series: .value("Partie", "place")).foregroundStyle(Color.primary.opacity(0.7)).lineStyle(StrokeStyle(lineWidth: 2, dash: [3, 5])) }
                }
                if let choix, let p = points.min(by: { abs(Jour.date($0.d).timeIntervalSince(choix)) < abs(Jour.date($1.d).timeIntervalSince(choix)) }) {
                    RuleMark(x: .value("Date", Jour.date(p.d))).foregroundStyle(.secondary)
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            Bulle {
                                Text(Jour.long(p.d)).bold(); Text("Patrimoine \(Fmt.e0(p.total))").bold()
                                ForEach(0..<3, id: \.self) { i in let v = p[keyPath: Self.parties[i].1]; if abs(v) >= 0.5 { Text("\(Self.parties[i].0) \(Fmt.e0(v))") } }
                                if p.inv > 0 { Text("Gain \(Fmt.gain(p.gain))").foregroundStyle(Color.signe(p.gain)) }
                            }
                        }
                }
            }.axes().chartXSelection(value: $choix).frame(height: 230).accessibilityLabel("Évolution du patrimoine")
        }
    }
}
