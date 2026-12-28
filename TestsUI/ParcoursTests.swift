import XCTest

/// Parcours réels, sur une app vide ou avec des données inventées. Aucune donnée réelle n'est touchée.
final class ParcoursTests: XCTestCase {
    private let app = XCUIApplication()
    override func setUp() { continueAfterFailure = false }
    private func lance(_ a: String...) { app.launchArguments = a; app.launch() }
    private func montant(_ t: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", t.replacingOccurrences(of: " ", with: "\u{202f}"))).firstMatch }
    private func saisis(_ champ: String, _ t: String) { let f = app.textFields[champ].firstMatch; XCTAssertTrue(f.waitForExistence(timeout: 5), champ); f.tap(); f.typeText(t) }

    func testPlacement() {
        lance("-vide")
        app.buttons["Ajouter un support"].tap()
        app.buttons["Enregistrer"].tap(); XCTAssertTrue(app.alerts["À corriger"].waitForExistence(timeout: 3)); app.alerts.buttons["OK"].tap()
        saisis("Nom, ex. Assurance vie", "PEA test"); saisis("Déjà versé", "1000"); saisis("Valorisation", "1250,5"); app.buttons["Enregistrer"].tap()
        XCTAssertTrue(montant("1 251 €").waitForExistence(timeout: 5))
        app.buttons["Mouvement"].tap(); saisis("Montant", "200"); app.buttons["Enregistrer"].tap()
        XCTAssertTrue(montant("1 451 €").waitForExistence(timeout: 5))
        app.buttons["Annuler"].tap(); XCTAssertTrue(montant("1 251 €").waitForExistence(timeout: 5))
        app.buttons["Mettre à jour"].tap(); saisis("PEA test", "1500"); app.buttons["Enregistrer"].tap()
        XCTAssertTrue(montant("1 500 €").waitForExistence(timeout: 5))
    }
    func testEpargne() {
        lance("-vide"); app.tabBars.buttons["Épargne"].tap()
        app.buttons["Ajouter une banque"].tap(); saisis("Nom, ex. Boursorama", "Ma banque"); app.buttons["Enregistrer"].tap()
        XCTAssertTrue(app.buttons["Ajouter un compte"].waitForExistence(timeout: 5)); app.buttons["Ajouter un compte"].tap(); saisis("Rendement par an", "2,4"); saisis("Solde", "800"); app.buttons["Enregistrer"].tap()
        XCTAssertTrue(montant("800 €").waitForExistence(timeout: 5)); XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '2,4 % par an'")).firstMatch.exists)
        app.buttons["Plus"].firstMatch.tap(); app.buttons["Historique"].firstMatch.tap(); XCTAssertTrue(app.navigationBars["Historique"].waitForExistence(timeout: 5))
    }
    func testBienEtNavigation() {
        lance("-demo"); app.tabBars.buttons["Immobilier"].tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Appartement'")).firstMatch.tap()
        app.buttons["Modifier"].tap(); XCTAssertTrue(app.textFields["Prix d’achat"].waitForExistence(timeout: 5)); app.buttons["Enregistrer"].tap()
        app.buttons["Modifier"].tap(); let b = app.buttons["Supprimer ce bien"]; for _ in 0..<6 where !b.isHittable { app.swipeUp() }
        b.tap(); app.buttons["Supprimer"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Ajouter un bien"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Patrimoine"].tap(); XCTAssertTrue(app.staticTexts["Évolution"].waitForExistence(timeout: 5))
        app.buttons["Réglages"].tap(); XCTAssertTrue(app.buttons["Importer une sauvegarde"].waitForExistence(timeout: 5))
    }
    /// Petits pas sans élan : un grand geste peut dépasser la ligne cherchée.
    private func montre(_ e: XCUIElement) {
        for _ in 0..<25 where !(e.exists && e.isHittable) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.7)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.4)), withVelocity: .default, thenHoldForDuration: 0.1)
        }
        XCTAssertTrue(e.isHittable, "\(e)")
        sleep(1) // Un toucher pendant le défilement ne ferait que l'arrêter.
    }
    private func remonte(_ e: XCUIElement) { for _ in 0..<12 where !(e.exists && e.isHittable) { app.swipeDown() } }
    /// Le résultat est reconnu à la mensualité maximale : 35 % des revenus retenus.
    private func ouvreCapacite() { app.buttons["Plus"].firstMatch.tap(); let b = app.buttons["Capacité d’emprunt"].firstMatch; XCTAssertTrue(b.waitForExistence(timeout: 5)); b.tap() }
    func testCapaciteDEmprunt() {
        lance("-vide"); app.tabBars.buttons["Immobilier"].tap()
        ouvreCapacite()
        let net = app.textFields["Revenus nets avant impôt"].firstMatch; montre(net); net.tap(); net.typeText("4000"); app.buttons["OK"].tap()
        remonte(montant("1 400 €")); XCTAssertTrue(montant("1 400 €").exists)
        let plus = app.buttons["Ajouter un emprunteur"]; montre(plus); plus.tap()
        // Le champ encore vide est celui du second emprunteur.
        let champ = app.textFields.matching(NSPredicate(format: "label == 'Revenus nets avant impôt' AND value != '4000'")).firstMatch; montre(champ)
        champ.tap(); champ.typeText("2000"); app.buttons["OK"].tap()
        remonte(montant("2 100 €")); XCTAssertTrue(montant("2 100 €").exists)
        remonte(app.buttons["Locatif"]); app.buttons["Locatif"].tap(); let loyer = app.textFields["Loyer espéré par mois"]; montre(loyer); loyer.tap(); loyer.typeText("1000"); app.buttons["OK"].tap()
        remonte(montant("2 345 €")); XCTAssertTrue(montant("2 345 €").exists)
        // Une charge ajoutée depuis la liste : 200 € de moins par mois.
        let charge = app.buttons["Ajouter une charge"].firstMatch; montre(charge); charge.tap(); app.buttons["Crédit auto"].firstMatch.tap(); saisis("Montant, Crédit auto", "200"); app.buttons["OK"].tap()
        remonte(montant("2 145 €")); XCTAssertTrue(montant("2 145 €").exists)
        // Retrouvée en revenant sur l'écran.
        app.navigationBars.buttons.firstMatch.tap(); ouvreCapacite()
        XCTAssertTrue(montant("2 145 €").waitForExistence(timeout: 5))
    }
    func testBienLoue() {
        lance("-demo"); app.tabBars.buttons["Immobilier"].tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Studio loué'")).firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Rendement brut' AND label CONTAINS '6,4'")).firstMatch.waitForExistence(timeout: 5))
        app.buttons["Modifier"].tap(); let t = app.switches["Bien loué"].firstMatch; montre(t); XCTAssertEqual(t.value as? String, "1"); app.buttons["Enregistrer"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Rendement brut'")).firstMatch.waitForExistence(timeout: 5))
    }
    func testCapaciteSansUnBien() {
        lance("-demo"); app.tabBars.buttons["Immobilier"].tap()
        ouvreCapacite()
        let m = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Mensualité, assurance comprise'")).firstMatch
        XCTAssertTrue(m.waitForExistence(timeout: 5)); let avant = m.label
        let t = app.switches.matching(NSPredicate(format: "label CONTAINS 'Crédit, Studio loué'")).firstMatch; montre(t); t.switches.firstMatch.exists ? t.switches.firstMatch.tap() : t.tap()
        XCTAssertEqual(t.value as? String, "0"); remonte(m); XCTAssertNotEqual(m.label, avant)
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Prix du bien'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1. Les revenus par mois"].waitForExistence(timeout: 5)); app.buttons["Terminé"].tap()
        XCTAssertTrue(m.waitForExistence(timeout: 5))
    }
    func testCreditDepuisLaFiche() {
        lance("-vide"); app.tabBars.buttons["Immobilier"].tap(); app.buttons["Ajouter un bien"].firstMatch.tap()
        saisis("Nom, ex. Résidence principale", "Maison"); saisis("Prix d’achat", "250000"); app.buttons["Enregistrer"].tap()
        let maison = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Maison'")).firstMatch; XCTAssertTrue(maison.waitForExistence(timeout: 5)); maison.tap()
        let plus = app.buttons["Ajouter un crédit"]; XCTAssertTrue(plus.waitForExistence(timeout: 5)); montre(plus); plus.tap()
        saisis("Montant emprunté", "200000"); saisis("Taux hors assurance", "3"); saisis("Durée", "20")
        app.buttons["Assurance en %"].tap(); saisis("Taux d’assurance par an", "0,36")
        XCTAssertTrue(montant("60,00").waitForExistence(timeout: 5)); let photo = XCTAttachment(screenshot: app.screenshot()); photo.name = "credit"; photo.lifetime = .keepAlways; add(photo)
        saisis("Frais de dossier", "900"); app.buttons["Enregistrer"].tap()
        // 1 109,20 € hors assurance + 60 € d'assurance
        let pret = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Prêt principal, '")).firstMatch; montre(pret); pret.tap()
        let m = montant("1 169,20"); XCTAssertTrue(app.buttons["Modifier"].waitForExistence(timeout: 5)); montre(m)
        // Modifier le bien ne touche plus au crédit.
        app.buttons["Modifier"].tap(); XCTAssertTrue(app.textFields["Prix d’achat"].waitForExistence(timeout: 5)); XCTAssertFalse(app.buttons["Ajouter un crédit"].isHittable); app.buttons["Enregistrer"].tap()
        let modif = app.buttons["Modifier le crédit"]; montre(modif); modif.tap()
        XCTAssertEqual(app.textFields["Taux d’assurance par an"].value as? String, "0,36")
        XCTAssertEqual(app.textFields["Frais de dossier"].value as? String, "900"); app.buttons["Annuler"].firstMatch.tap()
        let ech = app.buttons["Échéancier"]; montre(ech); ech.tap(); XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Reste à rembourser'")).firstMatch.waitForExistence(timeout: 5)); XCTAssertTrue(montant("1 169,20").exists)
    }
}
