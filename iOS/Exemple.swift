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
        x.comptes = [Compte(id: "cc", nom: "Compte courant", type: "Compte courant", couleur: 0, ordre: 0, banque: "b", soldes: [j(12): 1800, j(4): 1500]), Compte(id: "la", nom: "Livret A", type: "Livret A", couleur: 3, ordre: 1, banque: "b", soldes: [j(12): 6000, j(0): 8200.5])]
        x.biens = [Bien(id: "i", nom: "Appartement", prix: 210_000, date: j(30), notaire: 16_000, travaux: 5000, apport: 30_000, part: 50, valeurs: [j(2): 222_000])]
        x.prets = [Pret(id: "p", bien: "i", nom: "Prêt principal", montant: 196_000, taux: 3.2, mois: 300, debut: j(29), ass: 18, ra: ["r": Remboursement(d: j(6), m: 4000)], ordre: 0)]
        return x
    }
}
#endif
