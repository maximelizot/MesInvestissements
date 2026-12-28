import SwiftUI

struct Immobilier: View {
    @Environment(Store.self) private var store
    @Environment(Navigation.self) private var nav
    var body: some View {
        let l = store.calcul.fiches
        Page(titre: "Immobilier") {
            if l.isEmpty { Vide(titre: "Aucun bien", texte: "Ajoute un bien et ses crédits.", icone: "house", bouton: "Ajouter un bien") { nav.feuille = .bien(nil) } } else {
                Carte { Montant(valeur: store.calcul.immobilierNet, legende: "Valeur nette") }
                ForEach(l) { f in
                    NavigationLink { BienVue(id: f.id) } label: {
                        Carte {
                            HStack { VStack(alignment: .leading) { Text(f.b.nom).font(.headline); if f.q < 1 { Text("\(Fmt.champ(f.b.part)) % du bien").font(.caption).foregroundStyle(.secondary) } }; Spacer(); Text(Fmt.e0(f.net)).font(.headline).monospacedDigit(); Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary) }
                            if let r = f.rendement?.net { Text("Loué, rendement net \(Fmt.pct(r, 1))").font(.caption).foregroundStyle(.secondary) }
                            if f.emprunte > 0 { ProgressView(value: min(1, max(0, f.remb / f.emprunte))).tint(.serie(2)); Text("\(Fmt.pct(f.remb / f.emprunte, 1)) du crédit remboursé").font(.caption).foregroundStyle(.secondary) }
                        }
                    }.buttonStyle(.plain)
                }
                Carte { Button("Ajouter un bien", systemImage: "plus") { nav.feuille = .bien(nil) } }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu("Plus", systemImage: "ellipsis") { NavigationLink { CapaciteEmprunt(store.simulation) } label: { Label("Capacité d’emprunt", systemImage: "function") } }
            }
        }
    }
}

struct BienVue: View {
    var id: String
    @Environment(Store.self) private var store
    @Environment(Navigation.self) private var nav
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let c = store.calcul
        List { if let b = store.donnees.biens.first(where: { $0.id == id }) { contenu(c.fiche(b)) } }
            .navigationTitle(store.donnees.biens.first { $0.id == id }?.nom ?? "").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Modifier") { nav.feuille = .bien(id) } }
            .onChange(of: store.donnees.biens.contains { $0.id == id }) { _, la in if !la { dismiss() } }
    }
    @ViewBuilder private func contenu(_ f: Fiche) -> some View {
        let b = f.b, net = f.val - f.reste
        Section {
            Montant(valeur: f.net, legende: f.q < 1 ? "Valeur nette de ta part (\(Fmt.champ(b.part)) %)" : "Valeur nette")
            Chiffres(l: [Chiffre(nom: "Valeur du bien", valeur: Fmt.e0(f.val))] + (f.prets.isEmpty ? [] : [Chiffre(nom: "Crédit restant", valeur: Fmt.e0(f.reste)), Chiffre(nom: "Mensualité", valeur: Fmt.e0(f.mensualite)), Chiffre(nom: "Coût du crédit", valeur: Fmt.e0(f.cout))]))
            if net > 0, !f.prets.isEmpty { Anneau(portions: [Portion(nom: "Valeur nette", couleur: 2, v: net * f.q), Portion(nom: "Autres propriétaires", couleur: 0, v: net * (1 - f.q)), Portion(nom: "Crédit restant", couleur: 8, v: f.reste)].filter { $0.v > 0.5 }) }
            Button("Estimer la valeur") { nav.feuille = .estimation(b.id, nil) }
        }
        if let l = b.loc, let r = f.rendement {
            Section {
                Chiffres(l: [Chiffre(nom: "Rendement brut", valeur: r.brut.map { Fmt.pct($0, 1) } ?? "—"), Chiffre(nom: "Net de charges", valeur: r.net.map { Fmt.pct($0, 1) } ?? "—"), Chiffre(nom: "Cash-flow par mois", valeur: Fmt.gain(r.cashflow))])
                if f.q < 1 { Ligne("Cash-flow de ta part", Fmt.gain(cents(r.cashflow * f.q)), detail: "\(Fmt.champ(b.part)) % du bien, par mois") }
                Ligne("Loyers par an", Fmt.e0(l.loyers), detail: "\(Fmt.e2(l.loyer)) sur \(Fmt.champ(l.mois)) mois"); Ligne("Charges par an", Fmt.e0(l.charges))
            } header: { Text("Location") } footer: { Text("Avant impôts. Le cash-flow est ce qui reste des loyers après les charges et la mensualité du crédit.") }
        }
        Section("Crédits") {
            ForEach(f.prets) { e in credit(e, b) }
            Button("Ajouter un crédit", systemImage: "plus") { nav.feuille = .credit(bien: b.id, nil) }
        }
        Section("Achat") {
            Ligne("Prix d’achat", Fmt.e0(b.prix), detail: Jour.long(b.date)); Ligne("Frais de notaire", Fmt.e0(b.notaire)); Ligne("Travaux", Fmt.e0(b.travaux))
            Ligne("Coût total de l’achat", Fmt.e0(f.coutAchat)); Ligne("Apport", Fmt.e0(b.apport))
        }
        if !b.valeurs.isEmpty {
            Section("Valeurs estimées") { ForEach(b.valeurs.sorted { $0.key > $1.key }, id: \.key) { d, v in Button { nav.feuille = .estimation(b.id, d) } label: { Ligne(Jour.long(d), Fmt.e0(v)) } } }
        }
    }
    /// Replié : ce qui reste et l'avancement. Déplié : tout le détail.
    private func credit(_ e: EtatPret, _ b: Bien) -> some View {
        let p = e.p
        return DisclosureGroup {
            if let x = e.prochaine {
                Ligne("Mensualité du \(Jour.long(x.d))", Fmt.e2(e.mensualite), detail: "Capital \(Fmt.e2(x.cap)), intérêts \(Fmt.e2(x.int)), assurance \(Fmt.e2(x.ass))")
            }
            NavigationLink { Echeancier(id: p.id) } label: { Label("Échéancier", systemImage: "calendar") }
            Ligne("Intérêts et assurance payés", Fmt.e0(e.paye)); Ligne("Intérêts et assurance à payer", Fmt.e0(e.avenir))
            if let t = p.tauxAss { Ligne("Taux d’assurance", "\(Fmt.champ(t)) %", detail: p.assr == true ? "Par an, sur le capital restant dû" : "Par an, sur le capital initial") }
            if let f = p.dossier { Ligne("Frais de dossier", Fmt.e0(f), detail: "Compris dans le coût du crédit") }
            ForEach(p.ra.sorted { ($0.value.d, $0.key) > ($1.value.d, $1.key) }, id: \.key) { k, r in
                Button { nav.feuille = .remboursement(p.id, k) } label: { Ligne("Remboursement anticipé", Fmt.e2(r.m), detail: Jour.long(r.d)) }
            }
            if e.prochaine != nil { Button("Ajouter un remboursement anticipé") { nav.feuille = .remboursement(p.id, nil) } }
            Button("Modifier le crédit") { nav.feuille = .credit(bien: b.id, p.id) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack { Text(p.nom).fontWeight(.medium); Spacer(minLength: 8); Text(e.prochaine == nil ? "Remboursé" : Fmt.e0(e.reste)).fontWeight(.semibold).monospacedDigit() }
                ProgressView(value: min(1, max(0, e.remb / p.montant))).tint(.serie(2))
                Text("\(Fmt.pct(e.remb / p.montant, 1)) remboursé sur \(Fmt.e0(p.montant))\(e.fin.map { ", fin en \(Jour.mois($0))" } ?? "")").font(.caption).foregroundStyle(.secondary)
            }.foregroundStyle(Color.primary).padding(.vertical, 4).accessibilityElement(children: .combine)
        }
    }
}

/// Toutes les échéances d'un crédit, passées et à venir.
private struct Echeancier: View {
    var id: String
    @Environment(Store.self) private var store
    @State private var parAn = false
    private struct An: Identifiable { var id: String, l: [(n: Int, e: Echeance)] }
    var body: some View {
        let p = store.donnees.prets.first { $0.id == id }, L = p.map(store.calcul.echeancier) ?? [], auj = Jour.aujourdhui
        let ans = Dictionary(grouping: L.enumerated().map { (n: $0.offset, e: $0.element) }) { String($0.e.d.prefix(4)) }.map { An(id: $0.key, l: $0.value) }.sorted { $0.id < $1.id }
        let suivante = L.firstIndex { $0.d > auj }
        ScrollViewReader { r in
            List {
                if parAn {
                    Section { ForEach(ans) { a in Ligne(a.id, Fmt.e2(total(a.l.map(\.e))), detail: detail(a.l.map(\.e))) } }
                } else {
                    ForEach(ans) { a in
                        Section(a.id) {
                            ForEach(a.l, id: \.n) { x in
                                Ligne(x.e.anticipe ? "Remboursement anticipé, \(Jour.long(x.e.d))" : Jour.long(x.e.d), Fmt.e2(total([x.e])), detail: (x.n == suivante ? "Prochaine échéance\n" : "") + detail([x.e]))
                                    .opacity(x.e.d <= auj ? 0.5 : 1).id(x.n)
                            }
                        }
                    }
                }
            }
            .safeAreaInset(edge: .top) {
                Picker("Vue", selection: $parAn) { Text("Par mois").tag(false); Text("Par année").tag(true) }.pickerStyle(.segmented).padding(.horizontal).padding(.vertical, 8).background(.bar)
            }
            .task { if let suivante, suivante > 3 { r.scrollTo(suivante, anchor: .center) } }
        }
        .navigationTitle(p.map { "Échéancier, \($0.nom)" } ?? "Échéancier").navigationBarTitleDisplayMode(.inline)
    }
    private func total(_ l: [Echeance]) -> Double { cents(l.reduce(0) { $0 + $1.cap + $1.int + $1.ass }) }
    private func detail(_ l: [Echeance]) -> String {
        func s(_ k: KeyPath<Echeance, Double>) -> String { Fmt.e2(cents(l.reduce(0) { $0 + $1[keyPath: k] })) }
        return "Capital \(s(\.cap)), intérêts \(s(\.int)), assurance \(s(\.ass))\nReste à rembourser : \(Fmt.e2(l.last?.reste ?? 0))"
    }
}
