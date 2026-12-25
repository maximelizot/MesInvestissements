import SwiftUI

struct Investissements: View {
    @Environment(Store.self) private var store
    @Environment(Navigation.self) private var nav
    @AppStorage("duree") private var duree = Duree.an
    @AppStorage("brut") private var brut = false
    @State private var choisi: String?

    var body: some View {
        let c = store.calcul, sel = choisi.flatMap { id in c.S.contains { $0.s.id == id } ? id : nil }
        Page(titre: "Investissements") {
            if c.S.isEmpty {
                Vide(titre: "Aucun support", texte: "Ajoute un placement (PEA, crypto, assurance vie…) ou importe une sauvegarde depuis les réglages.", icone: "chart.line.uptrend.xyaxis", bouton: "Ajouter un support") { nav.feuille = .support(nil) }
            } else {
                contenu(c, sel)
            }
        }
        .toolbar {
            if !c.S.isEmpty {
                ToolbarItem(placement: .topBarLeading) {
                    Menu("Plus", systemImage: "ellipsis") {
                        NavigationLink { Historique(sel: sel) } label: { Label("Historique", systemImage: "clock") }
                        NavigationLink { Explication(sel: sel) } label: { Label("Comment c’est calculé", systemImage: "function") }
                    }
                }
            }
        }
    }

    @ViewBuilder private func contenu(_ c: Calcul, _ sel: String?) -> some View {
        let t = c.somme(sel), ordre = c.parValeur, ancien = !t.saisie.isEmpty && Jour.jours(t.saisie, Jour.aujourdhui) > 31
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                Puce(titre: "Total", choisi: sel == nil) { choisi = nil }
                ForEach(ordre, id: \.s.id) { x in Puce(titre: x.s.nom, choisi: sel == x.s.id) { choisi = x.s.id } }
            }.padding(.horizontal)
        }.padding(.horizontal, -16)
        RappelSauvegarde()
        Carte {
            Montant(valeur: t.val, legende: t.saisie.isEmpty ? "Aucune valorisation saisie" : "Valorisation, saisie le \(Jour.long(t.saisie))\(ancien ? ", à mettre à jour" : "")")
            HStack {
                Button { nav.feuille = .maj(sel) } label: { Text("Mettre à jour").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).tint(.bouton)
                Button { nav.feuille = .mouvement(sel, nil) } label: { Text("Mouvement").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
            }.controlSize(.large).lineLimit(1).minimumScaleFactor(0.8)
            Divider()
            Chiffres(l: chiffres(c, t, sel))
            if let x = c.annualise(sel), let d = c.dates(sel).first {
                Text("\(Text(Fmt.perf(x)).fontWeight(.semibold).foregroundStyle(x >= 0 ? Color.hausse : .baisse)) par an depuis \(Jour.mois(d))").font(.subheadline).foregroundStyle(.secondary)
            }
            if let sel { Button("Modifier le support") { nav.feuille = .support(sel) }.font(.subheadline) }
        }
        Carte("Évolution") {
            ChoixDuree(duree: $duree)
            Courbe(points: c.serie(sel, duree.mois), brut: brut).id("\(sel ?? "")\(duree.rawValue)")
            Toggle("Retraits inclus", isOn: $brut).font(.subheadline)
        }
        Carte("Gains par \(duree.rawValue == 0 || duree == .cinq ? "année" : "mois")") { barres(c, sel) }
        Carte("Mes supports") {
            Anneau(portions: ordre.map { Portion(nom: $0.s.nom, couleur: $0.s.couleur, v: $0.v) })
            ForEach(ordre, id: \.s.id) { x in
                let a = c.somme(x.s.id)
                Divider()
                Button { choisi = x.s.id } label: {
                    HStack(spacing: 10) {
                        Pastille(c: x.s.couleur)
                        VStack(alignment: .leading, spacing: 1) { Text(x.s.nom).fontWeight(.medium); Text("Versé \(Fmt.e0(a.verse))\(a.retire > 0 ? ", retiré \(Fmt.e0(a.retire))" : "")").font(.caption).foregroundStyle(.secondary) }.multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        VStack(alignment: .trailing, spacing: 1) { Text(Fmt.e0(a.val)).fontWeight(.medium); Text("\(Fmt.gain(a.gain)) (\(Fmt.perf(a.perf)))").font(.caption).foregroundStyle(Color.signe(a.gain)) }.monospacedDigit()
                    }.contentShape(.rect).accessibilityElement(children: .combine)
                }.buttonStyle(.plain)
            }
            Divider()
            Button("Ajouter un support", systemImage: "plus") { nav.feuille = .support(nil) }
        }
        Carte {
            NavigationLink { Historique(sel: sel) } label: { Ligne("Historique", "", detail: "Années, mois, mouvements, mises à jour") { Image(systemName: "clock") } }
            Divider()
            NavigationLink { Explication(sel: sel) } label: { Ligne("Comment c’est calculé", "", detail: "Le détail de chaque chiffre") { Image(systemName: "function") } }
        }
    }
    private func chiffres(_ c: Calcul, _ t: Somme, _ sel: String?) -> [Chiffre] {
        var l = [Chiffre(nom: "Total versé", valeur: Fmt.e0(t.neuf)), Chiffre(nom: "Retiré", valeur: Fmt.e0(t.retire))]
        if let b = t.bourse, t.retire > 0 { l.append(Chiffre(nom: "Non réinvesti", valeur: Fmt.e0(b.reste))) }
        if let sel, let r = c.bourse(Calcul.toujours).par[sel], r > 0 { l.append(Chiffre(nom: "Dont réinvesti", valeur: Fmt.e0(r))) }
        l.append(Chiffre(nom: "Placé", valeur: Fmt.e0(t.place)))
        if t.impots > 0 { l.append(Chiffre(nom: "Impôts", valeur: Fmt.e0(t.impots))) }
        return l + [Chiffre(nom: "Gain", valeur: Fmt.gain(t.gain), couleur: .signe(t.gain)), Chiffre(nom: "Gain (%)", valeur: Fmt.perf(t.perf), couleur: .signe(t.gain))]
    }
    private func barres(_ c: Calcul, _ sel: String?) -> some View {
        let an = duree == .tout || duree == .cinq
        let p = an ? Array(c.annees(sel).dropFirst()) : c.mois(sel)
        return Barres(periodes: duree == .tout ? p : Array(p.suffix(an ? 5 : duree.rawValue)), parAn: an)
    }
}
