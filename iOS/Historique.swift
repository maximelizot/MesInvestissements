import SwiftUI

struct Historique: View {
    var sel: String?
    @Environment(Store.self) private var store
    @Environment(Navigation.self) private var nav
    @State private var vue = 0

    var body: some View {
        let c = store.calcul
        List {
            Section {
                Picker("Vue", selection: $vue) { Text("Mois").tag(0); Text("Années").tag(1); Text("Saisies").tag(2); Text("Mouvements").tag(3) }.pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            }
            switch vue {
            case 0: periodes(c.mois(sel).reversed())
            case 1: periodes(c.annees(sel).reversed())
            case 2:
                let l = c.valorisations(sel)
                Section {
                    if l.isEmpty { rien }
                    ForEach(l) { x in Button { nav.feuille = .valorisation(x.s.id, x.d) } label: { Ligne(x.s.nom, Fmt.e2(x.v), detail: Jour.long(x.d)) { Pastille(c: x.s.couleur) } } }
                }
            default:
                let l = c.mouvements(sel)
                Section {
                    if l.isEmpty { rien }
                    ForEach(l) { x in
                        Button { nav.feuille = .mouvement(x.s.id, x.k) } label: {
                            Ligne(x.m.t.nom, (x.m.t == .versement ? "+" : "−") + Fmt.e2(x.m.m), detail: detail(x, c)) { Pastille(c: x.s.couleur) }
                        }
                    }
                }
            }
        }.navigationTitle(sel.flatMap { id in c.S.first { $0.s.id == id }?.s.nom } ?? "Historique").navigationBarTitleDisplayMode(.inline)
    }
    private var rien: some View { Text("Rien pour l’instant.").foregroundStyle(.secondary) }
    private func detail(_ x: LigneMvt, _ c: Calcul) -> String {
        var l = [x.s.nom, Jour.long(x.m.d)]
        if let k = store.donnees.comptes.first(where: { $0.id == x.m.c }) { l.append((x.m.t == .versement ? "depuis " : "vers ") + c.nomLong(k)) }
        if let n = x.m.n, !n.isEmpty { l.append(n) }
        return l.joined(separator: ", ")
    }
    private func periodes(_ l: [Periode]) -> some View {
        Section {
            if l.isEmpty { rien }
            ForEach(l) { p in
                VStack(alignment: .leading, spacing: 4) {
                    HStack { Text(p.nom).fontWeight(.medium); Spacer(); Text(Fmt.gain(p.gain)).fontWeight(.medium).foregroundStyle(Color.signe(p.gain)); if p.perf != nil { Text(Fmt.perf(p.perf)).foregroundStyle(.secondary) } }.monospacedDigit()
                    Text((["Versé \(Fmt.e0(p.verse))", "retiré \(Fmt.e0(p.retire))"] + (p.impots > 0 ? ["impôts \(Fmt.e0(p.impots))"] : []) + ["valorisation \(Fmt.e0(p.val))"]).joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
                }.accessibilityElement(children: .combine)
            }
        }
    }
}
