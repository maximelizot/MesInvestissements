import Foundation
import Observation

@MainActor @Observable final class Store {
    private(set) var donnees = Donnees() { didSet { calcul = Calcul(donnees) } }
    private(set) var calcul = Calcul(Donnees())
    var erreur: String?
    /// Dernière action, avec l'état d'avant pour pouvoir l'annuler.
    var message: Message?
    struct Message: Identifiable, Equatable { let id = UUID(); var texte: String; var avant: Donnees? }

    /// Dernière saisie de la capacité d'emprunt : dans un fichier à part, absente de la sauvegarde.
    private(set) var simulation = SaisieEmprunt()

    @ObservationIgnored private let url: URL
    private var urlSimulation: URL { url.deletingPathExtension().appendingPathExtension("simulation.json") }

    /// Pour un widget, il suffira de placer ce fichier dans un conteneur partagé (App Group).
    nonisolated static var fichier: URL {
        let dir = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appending(path: "patrimoine.json")
    }

    init(url: URL = Store.fichier) {
        self.url = url
        if let d = try? Data(contentsOf: urlSimulation), let s = try? JSONDecoder().decode(SaisieEmprunt.self, from: d) { simulation = s }
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do { donnees = try Self.lis(Data(contentsOf: url)); calcul = Calcul(donnees) }
        catch {
            // Fichier illisible : on le met de côté plutôt que de l'écraser.
            let cote = url.deletingLastPathComponent().appending(path: "patrimoine-illisible-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: url, to: cote)
            erreur = "Les données n’ont pas pu être lues. Une copie a été conservée. Importe ta dernière sauvegarde depuis les réglages."
        }
    }
    #if DEBUG
    init(demo: Donnees) { url = URL.temporaryDirectory.appending(path: "demo-\(UUID()).json"); donnees = demo; calcul = Calcul(demo); if !demo.vide { simulation = .exemple } }
    #endif

    nonisolated static func lis(_ d: Data) throws -> Donnees { try JSONDecoder().decode(Donnees.self, from: d) }
    nonisolated static func ecris(_ x: Donnees) throws -> Data {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try e.encode(x)
    }

    /// Applique une modification en une fois : si elle échoue, ou si l'écriture échoue, rien ne change.
    func modifie(_ texte: String, _ f: (inout Donnees) throws -> Void) throws {
        let avant = donnees; var x = donnees
        try f(&x)
        guard x != avant else { return }
        try enregistre(x)
        message = Message(texte: texte, avant: avant)
    }
    func annule() {
        guard let a = message?.avant else { return }
        do { try enregistre(a); message = Message(texte: "Annulé") } catch { erreur = error.localizedDescription }
    }
    private func enregistre(_ x: Donnees) throws {
        do { try Self.ecris(x).write(to: url, options: .atomic) }
        catch { throw Invalide("Enregistrement impossible : \(error.localizedDescription)") }
        donnees = x
    }
    func retiens(_ s: SaisieEmprunt) {
        guard s != simulation else { return }
        simulation = s
        do { try JSONEncoder().encode(s).write(to: urlSimulation, options: .atomic) } catch { erreur = "La simulation n’a pas pu être enregistrée : \(error.localizedDescription)" }
    }
    func importe(_ d: Data) throws {
        guard let x = try? Self.lis(d), !x.vide else { throw Invalide("Ce fichier n’est pas une sauvegarde valide.") }
        try modifie("\(Fmt.pluriel(x.nombre, "élément")) importé\(x.nombre > 1 ? "s" : "")") { $0.fusionne(x) }
    }

    func csv() -> String {
        func q(_ s: String) -> String { "\"" + ((s.first.map { "=+-@".contains($0) } == true ? "'" : "") + s).replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        var l = [["Support", "Type", "Date", "Opération", "Montant", "Note"].map(q).joined(separator: ";")]
        for s in calcul.S {
            for v in s.vals { l.append([q(s.s.nom), q(s.s.type), v.d, q("Valorisation"), Fmt.champ(v.v), ""].joined(separator: ";")) }
            for (_, m) in s.mvs { l.append([q(s.s.nom), q(s.s.type), m.d, q(m.t.nom), Fmt.champ(m.m), q(m.n ?? "")].joined(separator: ";")) }
        }
        return "\u{feff}" + l.joined(separator: "\r\n")
    }
}
