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
                            if f.emprunte > 0 { ProgressView(value: min(1, max(0, f.remb / f.emprunte))).tint(.serie(2)); Text("\(Fmt.pct(f.remb / f.emprunte, 1)) du crédit remboursé").font(.caption).foregroundStyle(.secondary) }
                        }
                    }.buttonStyle(.plain)
                }
                Carte { Button("Ajouter un bien", systemImage: "plus") { nav.feuille = .bien(nil) } }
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
        ForEach(f.prets) { e in
            let p = e.p
            Section(p.nom) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Fmt.e0(e.reste)).font(.title2.weight(.semibold)).monospacedDigit()
                    ProgressView(value: min(1, max(0, e.remb / p.montant))).tint(.serie(2))
                    Text("\(Fmt.pct(e.remb / p.montant, 1)) remboursé sur \(Fmt.e0(p.montant))\(e.fin.map { ", fin en \(Jour.mois($0))" } ?? "")").font(.caption).foregroundStyle(.secondary)
                }
                if let x = e.prochaine {
                    Ligne("Mensualité du \(Jour.long(x.d))", Fmt.e2(e.mensualite), detail: "Capital \(Fmt.e2(x.cap)), intérêts \(Fmt.e2(x.int)), assurance \(Fmt.e2(x.ass))")
                } else { Text("Prêt remboursé").fontWeight(.medium) }
                Ligne("Intérêts et assurance payés", Fmt.e0(e.paye)); Ligne("Intérêts et assurance à payer", Fmt.e0(e.avenir))
                ForEach(p.ra.sorted { ($0.value.d, $0.key) > ($1.value.d, $1.key) }, id: \.key) { k, r in
                    Button { nav.feuille = .remboursement(p.id, k) } label: { Ligne("Remboursement anticipé", Fmt.e2(r.m), detail: Jour.long(r.d)) }
                }
                if e.prochaine != nil { Button("Ajouter un remboursement anticipé") { nav.feuille = .remboursement(p.id, nil) } }
            }
        }
        Section("Achat") {
            Ligne("Prix d’achat", Fmt.e0(b.prix), detail: Jour.long(b.date)); Ligne("Frais de notaire", Fmt.e0(b.notaire)); Ligne("Travaux", Fmt.e0(b.travaux))
            Ligne("Coût total de l’achat", Fmt.e0(cents(b.prix + b.notaire + b.travaux))); Ligne("Apport", Fmt.e0(b.apport))
        }
        if !b.valeurs.isEmpty {
            Section("Valeurs estimées") { ForEach(b.valeurs.sorted { $0.key > $1.key }, id: \.key) { d, v in Button { nav.feuille = .estimation(b.id, d) } label: { Ligne(Jour.long(d), Fmt.e0(v)) } } }
        }
    }
}
