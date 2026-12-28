import SwiftUI

struct Epargne: View {
    @Environment(Store.self) private var store
    @Environment(Navigation.self) private var nav

    var body: some View {
        let c = store.calcul, x = store.donnees, der = x.comptes.flatMap(\.soldes.keys).max()
        Page(titre: "Épargne") {
            if x.comptes.isEmpty && x.banques.isEmpty {
                Vide(titre: "Aucune banque", texte: "Ajoute une banque, puis ses comptes : compte courant, Livret A ou autre.", icone: "banknote", bouton: "Ajouter une banque") { nav.feuille = .banque(nil) }
            } else {
                Carte {
                    Montant(valeur: c.epargne(), legende: der.map { "Épargne totale, saisie le \(Jour.long($0))\(Jour.jours($0, Jour.aujourdhui) > 31 ? ", à mettre à jour" : "")" } ?? "Aucun solde saisi")
                    if !x.comptes.isEmpty { Button { nav.feuille = .soldes(nil) } label: { Text("Mettre à jour").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).tint(.bouton).controlSize(.large) }
                }
                ForEach(c.parBanque, id: \.b?.id) { g in
                    Carte {
                        HStack {
                            if let b = g.b { Button { nav.feuille = .banque(b.id) } label: { Text(b.nom).font(.headline) }.buttonStyle(.plain).accessibilityHint("Modifier la banque") } else { Text("Sans banque").font(.headline) }
                            Spacer(); Text(Fmt.e2(g.t)).font(.headline).monospacedDigit()
                        }
                        ForEach(g.l) { k in
                            Divider()
                            Button { nav.feuille = .soldes(k.id) } label: {
                                Ligne(c.nomCourt(k), c.solde(k).map(Fmt.e2) ?? "—", detail: [k.type == c.nomCourt(k) ? nil : k.type, k.taux.map { "\(Fmt.champ($0)) % par an" }, c.dernierSolde(k).map { Jour.long($0.d) }].compactMap { $0 }.joined(separator: ", ")) { Pastille(c: k.couleur) }
                            }.buttonStyle(.plain)
                        }
                        if let b = g.b { Divider(); Button("Ajouter un compte", systemImage: "plus") { nav.feuille = .compte(nil, banque: b.id) }.font(.subheadline) }
                    }
                }
                Carte {
                    Button("Ajouter une banque", systemImage: "plus") { nav.feuille = .banque(nil) }
                }
            }
        }
        .toolbar {
            if !x.comptes.isEmpty {
                ToolbarItem(placement: .topBarLeading) {
                    Menu("Plus", systemImage: "ellipsis") { NavigationLink { HistoriqueSoldes() } label: { Label("Historique", systemImage: "clock") } }
                }
            }
        }
    }
}
private struct HistoriqueSoldes: View {
    @Environment(Store.self) private var store
    @Environment(Navigation.self) private var nav
    private struct L: Identifiable { var id: String, d: String, nom: String, detail: String, valeur: String, c: Int, f: Feuille }
    var body: some View {
        let c = store.calcul
        let l = store.donnees.comptes.flatMap { k -> [L] in
            let b = c.banque(k).map { $0.nom + ", " } ?? ""
            return k.soldes.map { L(id: k.id + $0.key, d: $0.key, nom: c.nomCourt(k), detail: b + Jour.long($0.key), valeur: Fmt.e2($0.value), c: k.couleur, f: .solde(k.id, $0.key)) }
                + c.liens(k).map { m in
                    let v = m.m.t == .versement
                    return L(id: k.id + m.id, d: m.m.d, nom: c.nomCourt(k), detail: "\(b)\(v ? "Versement vers" : "Retrait de") \(m.s.nom), \(Jour.long(m.m.d))", valeur: (v ? "−" : "+") + Fmt.e2(m.m.m), c: k.couleur, f: .mouvement(m.s.id, m.k))
                }
        }.sorted { ($0.d, $0.id) > ($1.d, $1.id) }
        List(l) { x in Button { nav.feuille = x.f } label: { Ligne(x.nom, x.valeur, detail: x.detail) { Pastille(c: x.c) } } }
            .navigationTitle("Historique").navigationBarTitleDisplayMode(.inline)
    }
}
