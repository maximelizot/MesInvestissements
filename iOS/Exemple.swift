#if DEBUG
import Foundation

extension Donnees {
    /// Données inventées, pour essayer l'app avec l'argument de lancement -demo.
    static var exemple: Donnees {
        var x = Donnees(); let auj = Jour.aujourdhui
        func j(_ n: Int) -> String { Jour.plusMois(auj, -n) }
        var pea = Support(id: "pea", nom: "PEA", type: "PEA", couleur: 0, ordre: 0), cry = Support(id: "cry", nom: "Crypto", type: "Crypto", couleur: 1, ordre: 1), cro = Support(id: "cro", nom: "Financement participatif", type: "Financement participatif", couleur: 2, ordre: 2)
        for n in 0..<18 {
            let k = Double(18 - n)
            pea.mouvements["p\(n)"] = Mouvement(d: j(n), t: .versement, m: 400, n: ""); pea.valeurs[j(n)] = 5000 + k * 430 + sin(k) * 300
            cry.valeurs[j(n)] = 2000 + sin(k / 2.5) * 900
        }
        pea.mouvements["p"] = Mouvement(d: j(17), t: .versement, m: 4800); cry.mouvements["c"] = Mouvement(d: j(17), t: .versement, m: 2200)
        cro.mouvements = ["a": Mouvement(d: j(17), t: .versement, m: 3000), "b": Mouvement(d: j(3), t: .retrait, m: 500, c: "cc", ct: 1), "t": Mouvement(d: j(2), t: .impot, m: 60)]; cro.valeurs = [j(17): 3000, j(1): 2950]
        x.supports = [pea, cry, cro]
        x.banques = [Banque(id: "b", nom: "Ma banque", ordre: 0)]
        x.comptes = [Compte(id: "cc", nom: "Compte courant", type: "Compte courant", couleur: 0, ordre: 0, banque: "b", soldes: [j(12): 1800, j(4): 1500]), Compte(id: "la", nom: "Livret A", type: "Livret A", couleur: 3, ordre: 1, banque: "b", taux: 2, soldes: [j(12): 6000, j(0): 8200.5])]
        x.biens = [Bien(id: "i", nom: "Appartement", prix: 210_000, date: j(30), notaire: 16_000, travaux: 5000, apport: 30_000, part: 50, valeurs: [j(2): 222_000]),
                   Bien(id: "s", nom: "Studio loué", prix: 90_000, date: j(40), notaire: 7200, travaux: 2800, apport: 20_000, ordre: 1, loc: Location(loyer: 520, mois: 11, tf: 700, copro: 400, ass: 120, entretien: 300))]
        x.prets = [Pret(id: "p", bien: "i", nom: "Prêt principal", montant: 196_000, taux: 3.2, mois: 300, debut: j(29), ass: 18, ra: ["r": Remboursement(d: j(6), m: 4000)], ordre: 0),
                   Pret(id: "ps", bien: "s", nom: "Prêt studio", montant: 80_000, taux: 2.5, mois: 240, debut: j(39), ass: 10, ordre: 1)]
        return x
    }
}
extension SaisieEmprunt {
    static var exemple: SaisieEmprunt {
        var s = SaisieEmprunt(); s.emprunteurs[0].net = "2800"; s.emprunteurs[0].apport = "8000"
        s.emprunteurs.append(Emprunteur(id: "b", nom: "Camille", net: "2400", revenus: [LigneSaisie(id: "r", nom: "Prime", montant: "150")], charges: [LigneSaisie(id: "c", nom: "Crédit auto", montant: "180")], apport: "10000"))
        s.loyer = "750"; s.chargesAn = "1800"
        return s
    }
}
#endif
