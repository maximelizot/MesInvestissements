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
    private func immo(part: Double = 100, loc: Location? = nil, prets: [Pret] = []) -> Donnees {
        var x = Donnees(); x.biens = [Bien(id: "i", nom: "I", prix: 100_000, date: "2025-01-01", notaire: 8000, travaux: 2000, part: part, valeurs: ["2026-01-01": 120_000], loc: loc)]; x.prets = prets; return x
    }
    private func revenus(_ net: String = "4000") -> SaisieEmprunt { var s = SaisieEmprunt(); s.emprunteurs[0].net = net; return s }

    @Test func rendementLocatif() throws {
        let l = Location(loyer: 500, mois: 11, tf: 800, copro: 400, ass: 100, gestion: 50, entretien: 150)
        let r = try #require(Calcul(immo(part: 50, loc: l)).fiches[0].rendement)
        #expect(r.loyers == 5500); #expect(r.charges == 1500); #expect(r.brut == 0.055); #expect(abs(r.net! - 4000.0 / 110_000) < 1e-9); #expect(r.cashflow == 333.33)
        let p = Pret(id: "p", bien: "i", nom: "P", montant: 48_000, taux: 0, mois: 120, debut: "2026-01-05", ass: 10)
        #expect(Calcul(immo(loc: l, prets: [p])).fiche(immo(loc: l).biens[0], "2026-02-01").rendement?.cashflow == -76.67)
        #expect(Calcul(immo()).fiches[0].rendement == nil)
    }
    @Test func locationDansLeFichier() throws {
        let x = immo(loc: Location(loyer: 500, tf: 800)); #expect(try Store.lis(Store.ecris(x)) == x)
        #expect(!String(decoding: try Store.ecris(immo()), as: UTF8.self).contains("loc"))
        let j = #"{"format":"suivi-investissement","version":1,"documents":[{"col":"biens","id":"a","data":{"nom":"A","prix":1000,"date":"2026-01-01"}},{"col":"biens","id":"b","data":{"nom":"B","prix":1000,"date":"2026-01-01","loc":{"loyer":300,"mois":99}}}]}"#
        let y = try Store.lis(Data(j.utf8)); #expect(y.biens[0].loc == nil); #expect(y.biens[1].loc == Location(loyer: 300))
    }
    @Test func capaciteCoherenteAvecLeTableau() throws {
        let c = Calcul(Donnees()), r = try c.simule(revenus())
        #expect(r.mensualite == 1400); #expect(r.mois == 300)
        let e = Calcul.plan(Pret(id: "p", nom: "P", montant: r.capital, taux: 3.9, mois: 300, debut: "2027-01-05", ass: cents(r.capital * 0.003 / 12)))[0]
        #expect(abs(e.int + e.cap + e.ass - 1400) < 0.03)
        #expect(Emprunt.capital(1000, taux: 0, ass: 0, mois: 240) == 240_000)
        var s = revenus(); s.emprunteurs[0].apport = "30000"; let a = try c.simule(s)
        #expect(a.capital == r.capital); #expect(abs(a.prix * 1.08 - a.capital - 30_000) < 0.02); #expect(cents(a.prix + a.frais) == cents(a.capital + 30_000))
    }
    @Test func capaciteAPlusieurs() throws {
        let c = Calcul(Donnees()); var s = revenus(); let seul = try c.simule(s)
        s.emprunteurs.append(Emprunteur(id: "b", nom: "Camille", net: "2000", revenus: [LigneSaisie(nom: "Prime", montant: "100"), LigneSaisie(nom: "Loyer", montant: "1000")], charges: [LigneSaisie(nom: "Auto", montant: "200")], apport: "5000"))
        let r = try c.simule(s)
        #expect(r.revenus == 6800); #expect(r.charges == 200); #expect(r.mensualite == 2180); #expect(r.apport == 5000); #expect(r.foyer[1].revenus == 2800)
        s.emprunteurs.removeLast(); #expect(try c.simule(s).capital == seul.capital)
    }
    @Test func capaciteLocativeEtLimites() throws {
        let c = Calcul(Donnees()); var s = revenus(); s.loyer = "1000"; s.chargesAn = "2000"
        #expect(try c.simule(s).mensualite == 1400); #expect(try c.simule(s).rendement == nil)
        s.locatif = true; let r = try c.simule(s); #expect(r.mensualite == 1645); #expect(r.rendement?.loyers == 12_000); #expect(r.rendement?.cashflow == cents(10_000.0 / 12 - 1645))
        var t = revenus(); t.emprunteurs[0].charges = [LigneSaisie(montant: "1500")]; let z = try c.simule(t); #expect(z.mensualite == 0); #expect(z.capital == 0); #expect(!z.avertissements.isEmpty)
        #expect(throws: Invalide.self) { try c.simule(SaisieEmprunt()) }; #expect(throws: Invalide.self) { try c.simule(revenus("abc")) }
        t = revenus(); t.duree = "0"; #expect(throws: Invalide.self) { try c.simule(t) }
    }
    @Test func capaciteEtBiensSuivis() throws {
        let fini = Pret(id: "f", bien: "i", nom: "F", montant: 1200, taux: 0, mois: 12, debut: "2020-01-05"), differe = Pret(id: "d", bien: "i", nom: "D", montant: 12_000, taux: 0, mois: 72, debut: "2026-01-05", dif: 12)
        let x = immo(part: 50, loc: Location(loyer: 1000), prets: [fini, differe]), c = Calcul(x), d = "2026-02-01"
        #expect(c.mensualiteMax(fini, d) == 0); #expect(Calcul.etat(differe, d).mensualite == 0); #expect(c.mensualiteMax(differe, d) == 200)
        var s = revenus(); #expect(try c.simule(s, d).mensualite == 1445)
        s.maPart = true; #expect(try c.simule(s, d).mensualite == 1422.5)
        s.exclus = [SaisieEmprunt.cleLoyer("i")]; #expect(try c.simule(s, d).mensualite == 1300)
        s.exclus = [SaisieEmprunt.cleCredit("i")]; let r = try c.simule(s, d); #expect(r.mensualite == 1522.5); #expect(r.foyer[0].revenus == 4350)
        s.exclus = [SaisieEmprunt.cleLoyer("i"), SaisieEmprunt.cleCredit("i")]; #expect(try c.simule(s, d).mensualite == 1400)
        #expect(Calcul(immo(prets: [fini])).biensSimules(maPart: false, d).isEmpty)
    }
    @MainActor @Test func simulationConserveeHorsSauvegarde() throws {
        let u = URL.temporaryDirectory.appending(path: "t-\(UUID()).json"), a = Store(url: u); var s = revenus("4321"); s.locatif = true; s.exclus = ["i"]
        a.retiens(s); #expect(Store(url: u).simulation == s); #expect(Store(url: u).erreur == nil)
        try a.importe(Store.ecris(.exemple)); #expect(!String(decoding: try Data(contentsOf: u), as: UTF8.self).contains("4321"))
        try Data("cassé".utf8).write(to: u.deletingPathExtension().appendingPathExtension("simulation.json")); #expect(Store(url: u).simulation == SaisieEmprunt())
    }
    @Test func assuranceSurCapitalRestantEtFraisDeDossier() throws {
        var p = Pret(id: "p", bien: "i", nom: "P", montant: 120_000, taux: 0, mois: 120, debut: "2026-01-05", ass: 30, asst: 0.3)
        #expect(Calcul.plan(p).allSatisfy { $0.ass == 30 })
        p.assr = true; let L = Calcul.plan(p)
        #expect(L[0].ass == 30); #expect(L[60].ass == 15); #expect(L[119].ass == 0.25); #expect(cents(L.reduce(0) { $0 + $1.ass }) == 1815); #expect(L.last?.reste == 0)
        let sans = Calcul(immo(prets: [p])).fiches[0]; p.dossier = 900; let x = immo(prets: [p]), avec = Calcul(x).fiches[0]
        #expect(cents(avec.cout - sans.cout) == 900); #expect(avec.mensualite == sans.mensualite); #expect(sans.cout == 1815); #expect(try Store.lis(Store.ecris(x)) == x)
        // Assurance changée sur le site : le montant fixe fait foi.
        p.ass = 40; #expect(p.tauxAss == nil); #expect(Calcul.plan(p)[60].ass == 40)
    }
    @Test func chargesEgalesAuxMensualitesAffichees() throws {
        // La dernière échéance solde les arrondis : elle ne doit pas gonfler la charge.
        let a = Pret(id: "a", bien: "i", nom: "A", montant: 80_000, taux: 2.5, mois: 240, debut: "2025-01-05", ass: 10), b = Pret(id: "b", bien: "i", nom: "B", montant: 200_000, taux: 3.2, mois: 300, debut: "2025-01-05", ass: 20)
        let c = Calcul(immo(prets: [a, b])), d = "2026-02-01", x = c.biensSimules(maPart: false, d)[0]
        #expect(x.mensualite == c.fiche(immo().biens[0], d).mensualite); #expect(x.credits.map(\.comptee) == [433.92, 989.36]); #expect(x.credits.allSatisfy { $0.actuelle == $0.comptee })
        #expect(c.mensualiteMax(a, "2044-11-06") == 434.53)
    }
    @Test func ancienneSaisieDesRevenus() throws {
        func lis(_ j: String) throws -> LigneSaisie { try JSONDecoder().decode(LigneSaisie.self, from: Data(j.utf8)) }
        #expect(try lis(#"{"id":"a","nom":"Studio","montant":"500","loyer":true}"#) == LigneSaisie(id: "a", nom: "Loyer", montant: "500"))
        #expect(try lis(#"{"id":"a","nom":"Bourse","montant":"50","loyer":false}"#).nom == "Bourse"); #expect(try lis(#"{"id":"a","nom":"","montant":"50","loyer":false}"#).nom == "Autre")
        var s = revenus("4000"); s.emprunteurs[0].charges = [LigneSaisie(nom: "Loyer", montant: "500")]; #expect(try Calcul(Donnees()).simule(s).charges == 500)
        #expect(try JSONDecoder().decode(SaisieEmprunt.self, from: JSONEncoder().encode(s)) == s)
    }
    @Test func rendementDUnCompteSansEffet() throws {
        var x = donnees(); x.comptes = [Compte(id: "c", nom: "CAT", type: "Compte à terme", soldes: ["2026-01-01": 1000])]
        let avant = Calcul(x).patrimoine; x.comptes[0].taux = 3.5
        #expect(Calcul(x).patrimoine == avant); #expect(try Store.lis(Store.ecris(x)) == x)
    }
    @Test func assuranceEnTaux() throws {
        #expect(Pret.assurance(200_000, 0.36) == 60)
        let x = immo(prets: [Pret(id: "p", bien: "i", nom: "P", montant: 200_000, taux: 3, mois: 240, debut: "2026-01-05", ass: 60, asst: 0.36), Pret(id: "q", bien: "i", nom: "Q", montant: 1000, taux: 0, mois: 12, debut: "2026-01-05", ass: 2, ordre: 100)])
        let y = try Store.lis(Store.ecris(x)); #expect(y == x); #expect(y.prets[0].asst == 0.36); #expect(y.prets[1].asst == nil)
        #expect(String(decoding: try Store.ecris(x), as: UTF8.self).components(separatedBy: "asst").count == 2)
    }
}
