import SwiftUI

struct PatrimoineVue: View {
    @Environment(Store.self) private var store
    @Environment(Navigation.self) private var nav
    @AppStorage("duree") private var duree = Duree.an
    var body: some View {
        let c = store.calcul, t = c.somme(nil), ep = c.epargne(), im = c.immobilierNet, biens = !store.donnees.biens.isEmpty
        Page(titre: "Patrimoine") {
            if store.donnees.vide {
                Vide(titre: "Rien à afficher", texte: "Ton patrimoine réunit tes investissements, ton épargne et ton immobilier. Tu peux aussi importer une sauvegarde.", icone: "chart.pie", bouton: "Importer une sauvegarde") { nav.feuille = .reglages }
            } else {
                Carte {
                    Montant(valeur: c.patrimoine, legende: biens ? "Hors immobilier : \(Fmt.e0(t.val + ep))" : "Patrimoine total")
                    Anneau(portions: [Portion(nom: "Investissements", couleur: 0, v: t.val), Portion(nom: "Épargne", couleur: 3, v: ep), Portion(nom: "Immobilier", couleur: 2, v: im)])
                }
                Carte("Évolution") { ChoixDuree(duree: $duree); Aires(points: c.seriePatrimoine(duree.mois)).id(duree) }
                bloc("Investissements", t.val, 0, t.val > 0 || t.verse > 0 ? "Gain \(Fmt.gain(t.gain)) (\(Fmt.perf(t.perf)))" : nil, c.parValeur.map { ($0.s.nom, $0.v) })
                bloc("Épargne", ep, 1, nil, c.parBanque.map { ($0.b?.nom ?? "Sans banque", $0.t) })
                if biens { bloc("Immobilier", im, 2, nil, c.fiches.map { ($0.b.nom, $0.net) }) }
            }
        }
    }
    private func bloc(_ titre: String, _ v: Double, _ onglet: Int, _ sous: String?, _ l: [(String, Double)]) -> some View {
        Carte {
            Button { nav.onglet = onglet } label: {
                HStack { VStack(alignment: .leading) { Text(titre).font(.headline); if let sous { Text(sous).font(.caption).foregroundStyle(.secondary) } }; Spacer(); Text(Fmt.e0(v)).font(.headline).monospacedDigit(); Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary) }.contentShape(.rect)
            }.buttonStyle(.plain)
            ForEach(Array(l.enumerated()), id: \.offset) { _, x in Divider(); Ligne(x.0, Fmt.e0(x.1)) }
        }
    }
}
