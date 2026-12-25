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
        XCTAssertTrue(app.buttons["Ajouter un compte"].waitForExistence(timeout: 5)); app.buttons["Ajouter un compte"].tap(); saisis("Solde", "800"); app.buttons["Enregistrer"].tap()
        XCTAssertTrue(montant("800 €").waitForExistence(timeout: 5))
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
}
