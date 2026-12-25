import Foundation
import Testing
@testable import MesInvestissements

private func donnees(_ m: [String: Mouvement] = [:], _ v: [String: Double] = [:]) -> Donnees { var x = Donnees(); x.supports = [Support(id: "a", nom: "A", type: "PEA", valeurs: v, mouvements: m)]; return x }

struct LogicTests {
    @Test func saisie() throws {
        #expect(try Fmt.nombre("1 250,50 €", "x") == 1250.5); #expect(try Fmt.nombre("1.250,50", "x") == 1250.5); #expect(try Fmt.nombre("1,250.50", "x") == 1250.5)
        #expect(try Fmt.nombre(" ", "x") == nil); #expect(throws: Invalide.self) { try Fmt.nombre("-5", "x") }; #expect(throws: Invalide.self) { try Fmt.nombre("abc", "x") }
    }
    @Test func dates() {
        #expect(Jour.plusMois("2026-01-31", 1) == "2026-02-28"); #expect(Jour.plusMois("2024-01-31", 1) == "2024-02-29"); #expect(Jour.plusMois("2026-01-15", -1) == "2025-12-15")
        #expect(Jour.veille("2026-03-01") == "2026-02-28"); #expect(Jour.long("2026-12-01") == "1er déc. 2026")
    }
    @Test func gainEtReinvestissement() {
        var x = donnees(["1": Mouvement(d: "2026-01-01", t: .versement, m: 1000), "2": Mouvement(d: "2026-03-01", t: .retrait, m: 300)], ["2026-02-01": 1200])
        x.supports.append(Support(id: "b", nom: "B", type: "Crypto", ordre: 100, mouvements: ["3": Mouvement(d: "2026-04-01", t: .versement, m: 500)]))
        let c = Calcul(x), t = c.somme(nil)
        #expect(t.val == 1400); #expect(t.gain == 200); #expect(t.neuf == 1200); #expect(t.bourse?.reste == 0); #expect(t.bourse?.par["b"] == 300)
        #expect(c.somme("a").neuf == 1000); #expect(c.somme("a").val == 900)
    }
    @Test func mouvementLeJourDUneValorisation() throws {
        var x = donnees([:], ["2026-01-10": 1000])
        try x.enregistre("a", cle: nil, d: "2026-01-10", t: .versement, m: 200, note: "", compte: nil); #expect(x.supports[0].valeurs["2026-01-10"] == 1200)
        let k = x.supports[0].mouvements.keys.first!
        try x.enregistre("a", cle: k, d: "2026-01-10", t: .versement, m: 50, note: "", compte: nil); #expect(x.supports[0].valeurs["2026-01-10"] == 1050)
        try x.supprimeMouvement("a", k); #expect(x.supports[0].valeurs["2026-01-10"] == 1000); #expect(x.supports[0].mouvements.isEmpty)
        // Une valorisation ressaisie ensuite fait foi.
        try x.enregistre("a", cle: nil, d: "2026-01-10", t: .retrait, m: 100, note: "", compte: nil)
        try x.valorise("a", 2000, le: "2026-01-10", now: Date().addingTimeInterval(5)); try x.supprimeMouvement("a", x.supports[0].mouvements.keys.first!)
        #expect(x.supports[0].valeurs["2026-01-10"] == 2000)
    }
    @Test func versementDepuisUnCompte() throws {
        var x = donnees(); x.comptes = [Compte(id: "c", nom: "CC", type: "Compte courant")]
        try x.solde("c", 1000, le: "2026-01-01"); try x.enregistre("a", cle: nil, d: "2026-01-05", t: .versement, m: 250, note: "", compte: "c")
        #expect(Calcul(x).epargne() == 750)
        try x.solde("c", 700, le: "2026-01-06"); #expect(Calcul(x).epargne() == 700)
    }
    @Test func amortissement() {
        let L = Calcul.plan(Pret(id: "p", nom: "P", montant: 200_000, taux: 3, mois: 240, debut: "2026-01-05"))
        #expect(L.count == 240); #expect(L[0].int == 500); #expect(cents(L[0].int + L[0].cap) == 1109.2); #expect(L.last?.reste == 0); #expect(L.last?.d == "2045-12-05")
        let z = Calcul.plan(Pret(id: "p", nom: "P", montant: 1200, taux: 0, mois: 12, debut: "2026-01-31")); #expect(z.allSatisfy { $0.cap == 100 }); #expect(z[1].d == "2026-02-28")
    }
    @Test func fichierTolerantEtRefus() throws {
        let j = #"{"format":"suivi-investissement","version":1,"documents":[{"col":"supports","id":"a","data":{"nom":"A","valeurs":{"2026-01-01":10,"2026-01-02":null,"x":5},"mouvements":{"k":null,"m":{"d":"2026-01-01","t":"in","m":3}}}}]}"#
        let x = try Store.lis(Data(j.utf8)); #expect(x.supports[0].valeurs == ["2026-01-01": 10]); #expect(x.supports[0].mouvements.count == 1)
        #expect(throws: (any Error).self) { try Store.lis(Data("[]".utf8)) }; #expect(throws: (any Error).self) { try Store.lis(Data(j.replacingOccurrences(of: "\"version\":1", with: "\"version\":2").utf8)) }
    }
    @MainActor @Test func enregistrementAnnulationEtFichierIllisible() throws {
        let u = URL.temporaryDirectory.appending(path: "t-\(UUID()).json"), s = Store(url: u)
        try s.importe(Store.ecris(.exemple)); #expect(s.donnees == .exemple); #expect(Store(url: u).donnees == .exemple)
        try s.modifie("x") { $0.supports.removeAll() }; #expect(Store(url: u).donnees.supports.isEmpty)
        s.annule(); #expect(Store(url: u).donnees == .exemple)
        #expect(throws: Invalide.self) { try s.importe(Data("{}".utf8)) }; #expect(s.donnees == .exemple)
        try Data("cassé".utf8).write(to: u); let r = Store(url: u); #expect(r.donnees.vide); #expect(r.erreur != nil); #expect(!FileManager.default.fileExists(atPath: u.path))
    }
}
