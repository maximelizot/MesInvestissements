import SwiftUI

struct Explication: View {
    var sel: String?
    @Environment(Store.self) private var store
    private struct L: Identifiable { var titre: String, valeur: String, formule: String, detail = ""; var id: String { titre } }
    var body: some View {
        List {
            Section { Text("Exemples avec les montants de \(sel.flatMap { id in store.donnees.supports.first { $0.id == id }?.nom } ?? "l’ensemble de tes supports").").font(.subheadline).foregroundStyle(.secondary) }
            ForEach(lignes) { l in
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(l.titre).font(.headline); Text(l.valeur).font(.title2.weight(.semibold)).monospacedDigit(); Text(l.formule).font(.subheadline.weight(.medium))
                        if !l.detail.isEmpty { Text(l.detail).font(.subheadline).foregroundStyle(.secondary) }
                    }.padding(.vertical, 4)
                }
            }
        }.listSectionSpacing(.compact).navigationTitle("Comment c’est calculé").navigationBarTitleDisplayMode(.inline)
    }
    private var lignes: [L] {
        let c = store.calcul, t = c.somme(sel), e = Fmt.e2, D = c.dates(sel), ch = c.choix(sel), T = c.somme(nil), mvs = c.mouvements(sel)
        func nb(_ s: Sens) -> Int { mvs.filter { $0.m.t == s }.count }
        var r: [L] = []
        let b = t.bourse, repris = b?.repris ?? 0
        r.append(L(titre: "Total versé", valeur: Fmt.e0(t.neuf), formule: repris > 0 ? "Versements − part prise sur tes retraits\n\(e(t.verse)) − \(e(repris)) = \(e(t.neuf))" : "La somme de tous tes versements (\(Fmt.pluriel(nb(.versement), "versement"))).",
                   detail: (b != nil ? "C’est l’argent sorti de ta poche. Un versement puise d’abord dans tes retraits non réinvestis, et seul le surplus s’ajoute ici. Le total peut donc être plus petit que la somme des plateformes. " : "") + "Ce que tu avais déjà versé avant de commencer le suivi compte comme un premier versement."))
        r.append(L(titre: "Retiré", valeur: Fmt.e0(t.retire), formule: t.retire > 0 ? "La somme de tous tes retraits (\(Fmt.pluriel(nb(.retrait), "retrait")))." : "Tu n’as encore rien retiré.", detail: "Un retrait est l’argent que tu as reçu sur ton compte bancaire."))
        if let b { r.append(L(titre: "Retraits non réinvestis", valeur: Fmt.e0(b.reste), formule: "Retiré − réinvesti − impôts\n\(e(t.retire)) − \(e(b.repris)) − \(e(b.imp)) = \(e(b.reste))", detail: "Chaque retrait s’y ajoute. Chaque versement et chaque impôt y puise d’abord, sans jamais descendre sous 0 €. À date égale, le retrait passe en premier. Ce calcul ne concerne que le total.")) }
        r.append(L(titre: "Placé", valeur: Fmt.e0(t.place), formule: repris > 0 ? "Total versé + réinvesti − retiré\n\(e(t.neuf)) + \(e(repris)) − \(e(t.retire)) = \(e(t.place))" : "Total versé − retiré\n\(e(t.verse)) − \(e(t.retire)) = \(e(t.place))", detail: "C’est l’argent sorti de ta poche qui n’est pas encore revenu. La ligne pointillée du graphique suit ce montant, et la courbe passe au rouge quand la valorisation est en dessous."))
        r.append(L(titre: "Valorisation", valeur: Fmt.e0(t.val), formule: sel != nil ? "La dernière valorisation que tu as saisie." : "La somme des dernières valorisations saisies pour chaque support.", detail: "Elle comprend tout ce qu’il y a sur la plateforme. Un versement ou un retrait fait après la dernière saisie s’ajoute ou se déduit automatiquement."))
        r.append(L(titre: "Impôts", valeur: Fmt.e0(t.impots), formule: t.impots > 0 ? "La somme des impôts que tu as notés (\(Fmt.pluriel(nb(.impot), "ligne")))." : "Tu n’as noté aucun impôt.", detail: "Ce sont les impôts payés depuis ton compte courant. Ils baissent le gain à la date du paiement. Un prélèvement déjà déduit du retrait n’est pas à noter."))
        if let b {
            let hors = cents(t.impots - b.imp)
            r.append(L(titre: "Gain", valeur: Fmt.gain(t.gain), formule: "Valorisation + retraits non réinvestis − total versé\(hors > 0 ? " − impôts non couverts par les retraits" : "")\n\(e(t.val)) + \(e(b.reste)) − \(e(t.neuf))\(hors > 0 ? " − \(e(hors))" : "") = \(e(t.gain))", detail: "Les retraits comptent, car cet argent est bien à toi même s’il n’est plus sur la plateforme."))
        } else {
            r.append(L(titre: "Gain", valeur: Fmt.gain(t.gain), formule: "Valorisation + retiré − total versé − impôts\n\(e(t.val)) + \(e(t.retire)) − \(e(t.verse)) − \(e(t.impots)) = \(e(t.gain))", detail: "Les retraits comptent, car cet argent est bien à toi même s’il n’est plus sur la plateforme."))
        }
        r.append(L(titre: "Gain (%)", valeur: Fmt.perf(t.perf), formule: t.perf == nil ? "Gain ÷ total versé. Pas encore de versement." : "Gain ÷ total versé\n\(e(t.gain)) ÷ \(e(t.neuf)) = \(Fmt.perf(t.perf))", detail: "Il compare ton gain à tout l’argent que tu as mis. Un retrait ne le change pas\(b != nil ? ", et le réinvestir non plus" : "")."))
        let an = c.annualise(sel)
        r.append(L(titre: "Gain par an", valeur: Fmt.perf(an), formule: an == nil ? "Il s’affiche à partir de six mois de suivi." : "Le taux annuel qui fait passer de la valorisation de départ à la dernière valorisation, en plaçant chaque mouvement à sa date.", detail: an == nil ? "" : "Il part de la première valorisation connue (\(D.first.map(Jour.long) ?? "")). Le gain réalisé avant cette date n’est pas compté, ce qui explique qu’il diffère du gain (%)."))
        let ms = c.mois(sel)
        if let m = ms.last, let d0 = D.first {
            let avant = ms.count > 1 ? ms[ms.count - 2].val : c.somme(sel, d0).val, nom = Jour.moisLong(m.debut)
            r.append(L(titre: "Gain par mois", valeur: Fmt.gain(m.gain), formule: "Valorisation en fin de mois − valorisation du mois précédent − versé + retiré − impôts\n\(nom) : \(e(m.val)) − \(e(avant)) − \(e(m.verse)) + \(e(m.retire)) − \(e(m.impots)) = \(e(m.gain))", detail: "Un mois sans valorisation saisie reprend la dernière connue : la variation apparaît alors au mois de la saisie suivante."))
            r.append(L(titre: "Gain par mois ou par année en %", valeur: Fmt.perf(m.perf), formule: "Gain de la période ÷ (valorisation de départ + versé pendant la période)\n\(nom) : \(e(m.gain)) ÷ \(e(m.base)) = \(Fmt.perf(m.perf))", detail: "C’est le pourcentage affiché quand tu touches une barre."))
        }
        r.append(L(titre: "Vue « Retraits inclus »", valeur: Fmt.e0(t.neuf + t.gain), formule: "Total versé + gain\n\(e(t.neuf)) + \(e(t.gain)) = \(e(t.neuf + t.gain))", detail: "Cette vue de la courbe fait comme si l’argent retiré était resté : un retrait ne la fait plus chuter. Le gain est le même dans les deux vues."))
        if sel != nil, let s = ch.first, T.val > 0 { r.append(L(titre: "Répartition", valeur: Fmt.pct(t.val / T.val), formule: "Valorisation du support ÷ valorisation totale\n\(s.s.nom) : \(e(t.val)) ÷ \(e(T.val))")) }
        guard sel == nil else { return r }
        let f = c.fiches, ep = c.epargne(), im = c.immobilierNet
        if !f.isEmpty {
            r.append(L(titre: "Immobilier : valeur nette", valeur: Fmt.e0(im), formule: "(Valeur du bien − crédit restant) × part détenue" + f.map { "\n\($0.b.nom) : (\(e($0.val)) − \(e($0.reste))) × \(Fmt.champ($0.b.part)) % = \(e($0.net))" }.joined(), detail: "La valeur est ta dernière estimation, ou le prix d’achat si tu n’en as pas saisi. Les frais de notaire n’y comptent pas."))
            for x in f {
                guard let y = x.rendement, let brut = y.brut, let net = y.net else { continue }
                r.append(L(titre: "Location : \(x.b.nom)", valeur: Fmt.pct(net, 1), formule: "Rendement brut = loyers par an ÷ prix d’achat\n\(e(y.loyers)) ÷ \(e(y.prix)) = \(Fmt.pct(brut, 1))\n\nRendement net de charges = (loyers − charges par an) ÷ coût total de l’achat\n(\(e(y.loyers)) − \(e(y.charges))) ÷ \(e(y.cout)) = \(Fmt.pct(net, 1))\n\nCash-flow = (loyers − charges par an) ÷ 12 − mensualité\n(\(e(y.loyers)) − \(e(y.charges))) ÷ 12 − \(e(y.mensualite)) = \(e(y.cashflow))", detail: "Avant impôts, pour le bien entier. Le coût total comprend les frais de notaire et les travaux."))
            }
            if f.contains(where: { !$0.prets.isEmpty }) { r.append(L(titre: "Crédit", valeur: Fmt.e0(cents(f.reduce(0) { $0 + $1.reste })), formule: "Intérêts du mois = capital restant × taux ÷ 12\nCapital du mois = mensualité hors assurance − intérêts", detail: "Le capital restant baisse tout seul à chaque échéance passée. Le tableau de ta banque peut différer de quelques centimes, ou un peu plus si la première échéance ne couvre pas exactement un mois.")) }
        }
        if !store.donnees.comptes.isEmpty || !f.isEmpty { r.append(L(titre: "Patrimoine", valeur: Fmt.e0(c.patrimoine), formule: "Valorisation + soldes des comptes\(f.isEmpty ? "" : " + valeur nette de l’immobilier")\n\(e(t.val)) + \(e(ep))\(f.isEmpty ? "" : " + \(e(im))") = \(e(c.patrimoine))", detail: "L’argent retiré de tes investissements n’y est pas ajouté à part : il est déjà sur un de tes comptes, ou dépensé.")) }
        return r
    }
}
