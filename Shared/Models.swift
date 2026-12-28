import Foundation

/// Mêmes documents et mêmes noms de champs que l'export du site : les fichiers passent de l'un à l'autre.
enum Sens: String, Codable, CaseIterable {
    case versement = "in", retrait = "out", impot = "tax"
    var nom: String { switch self { case .versement: "Versement"; case .retrait: "Retrait"; case .impot: "Impôt" } }
    /// Effet sur la valorisation. Un impôt est payé depuis le compte courant : il ne la change pas.
    func signe(_ m: Double) -> Double { switch self { case .versement: m; case .retrait: -m; case .impot: 0 } }
}

struct Mouvement: Codable, Equatable {
    var d: String
    var t: Sens
    var m: Double
    var n: String?
    /// Compte d'où part (ou qui reçoit) l'argent.
    var c: String?
    /// Heure (ms) à laquelle le mouvement a été relié au compte.
    var ct: Double?
    /// Heure (ms) à laquelle il a corrigé la valorisation saisie le même jour.
    var vt: Double?
}

struct Support: Codable, Equatable, Identifiable {
    var id = ""
    var nom: String, type: String, note = "", couleur = 8, ordre = 99
    var valeurs: [String: Double] = [:], mouvements: [String: Mouvement] = [:], heures: [String: Double] = [:]
    static let types = ["PEA", "Compte-titres", "Crypto", "Financement participatif", "Immobilier", "Assurance vie", "Épargne", "Autre"]
}
struct Banque: Codable, Equatable, Identifiable { var id = ""; var nom: String, ordre = 99 }
struct Compte: Codable, Equatable, Identifiable {
    var id = ""
    var nom: String, type: String, couleur = 8, ordre = 99, banque: String? = nil
    /// Rendement en % par an, pour information : il n'entre dans aucun calcul.
    var taux: Double? = nil
    var soldes: [String: Double] = [:], heures: [String: Double] = [:]
    static let types = ["Compte courant", "Livret A", "LDDS", "LEP", "Livret jeune", "PEL", "CEL", "Compte à terme", "Autre"]
}
/// Montants habituels d'un bien loué, pour le bien entier. Le site garde ce champ sans l'afficher.
struct Location: Codable, Equatable {
    /// Loyer par mois, hors charges.
    var loyer: Double, mois = 12.0
    /// Charges par an, non récupérées sur le locataire.
    var tf = 0.0, copro = 0.0, ass = 0.0, gestion = 0.0, entretien = 0.0
    var loyers: Double { cents(loyer * mois) }
    var charges: Double { cents(tf + copro + ass + gestion + entretien) }
}
struct Bien: Codable, Equatable, Identifiable {
    var id = ""
    var nom: String, prix: Double, date: String
    var notaire = 0.0, travaux = 0.0, apport = 0.0, part = 100.0, ordre = 0
    var valeurs: [String: Double] = [:]
    /// Nil : le bien n'est pas loué.
    var loc: Location? = nil
}
struct Remboursement: Codable, Equatable {
    var d: String, m: Double
    /// « d » : raccourcit la durée, « m » : baisse la mensualité.
    var e = "d"
}
struct Pret: Codable, Equatable, Identifiable {
    var id = ""
    var bien = "principal"
    var nom: String, montant: Double, taux: Double, mois: Int, debut: String
    var ass = 0.0, dif = 0
    /// Pendant le différé — « p » : intérêts payés, « t » : intérêts reportés.
    var dift = "p"
    var ra: [String: Remboursement] = [:], ordre = 99
    /// Taux d'assurance saisi, en % par an. `ass` garde le montant du premier mois, seul lu par le site.
    var asst: Double? = nil
    /// Vrai : l'assurance se calcule sur le capital restant dû et baisse avec lui. Sinon, sur le capital emprunté.
    var assr: Bool? = nil
    /// Payés une fois, au départ. Comptés dans le coût du crédit, pas dans la mensualité.
    var dossier: Double? = nil
    /// Le taux ne vaut que s'il correspond encore à `ass`, que le site peut avoir modifié.
    var tauxAss: Double? { asst.flatMap { Self.assurance(montant, $0) == ass ? $0 : nil } }
    static func assurance(_ montant: Double, _ taux: Double) -> Double { cents(montant * taux / 1200) }
}

struct Donnees: Equatable {
    var supports: [Support] = [], banques: [Banque] = [], comptes: [Compte] = [], biens: [Bien] = [], prets: [Pret] = []
    var vide: Bool { nombre == 0 }
    var nombre: Int { supports.count + banques.count + comptes.count + biens.count + prets.count }
    static func id() -> String {
        "m" + String(Int(Date().timeIntervalSince1970 * 1000), radix: 36) + String((0..<5).map { _ in "0123456789abcdefghijklmnopqrstuvwxyz".randomElement()! })
    }
    mutating func trie() {
        supports.sort { ($0.ordre, $0.id) < ($1.ordre, $1.id) }; banques.sort { ($0.ordre, $0.id) < ($1.ordre, $1.id) }
        comptes.sort { ($0.ordre, $0.id) < ($1.ordre, $1.id) }; biens.sort { ($0.ordre, $0.id) < ($1.ordre, $1.id) }
        prets.sort { ($0.ordre, $0.id) < ($1.ordre, $1.id) }
    }
    /// Ajoute les éléments d'une sauvegarde ; un élément déjà présent est remplacé.
    mutating func fusionne(_ x: Donnees) {
        func f<T: Identifiable>(_ a: inout [T], _ b: [T]) { let ids = Set(b.map(\.id)); a.removeAll { ids.contains($0.id) }; a += b }
        f(&supports, x.supports); f(&banques, x.banques); f(&comptes, x.comptes); f(&biens, x.biens); f(&prets, x.prets); trie()
    }
}

// MARK: Lecture tolérante

/// Une valeur vide ou illisible dans un dictionnaire est ignorée, sans rejeter tout le fichier.
private struct Souple<T: Decodable>: Decodable { let v: T?; init(from d: Decoder) { v = try? T(from: d) } }
private extension KeyedDecodingContainer {
    func lis<T: Decodable>(_ k: Key, _ defaut: T) -> T { ((try? decodeIfPresent(T.self, forKey: k)) ?? nil) ?? defaut }
    func entier(_ k: Key, _ defaut: Int) -> Int { let x = lis(k, Double(defaut)); return abs(x) < 1e9 ? Int(x) : defaut }
    func dico<T: Decodable>(_ k: Key) -> [String: T] { lis(k, [String: Souple<T>]()).compactMapValues(\.v) }
    func dates(_ k: Key) -> [String: Double] { (dico(k) as [String: Double]).filter { Jour.valide($0.key) } }
    func jour(_ k: Key) throws -> String {
        let s = try decode(String.self, forKey: k)
        guard Jour.valide(s) else { throw DecodingError.dataCorruptedError(forKey: k, in: self, debugDescription: "date") }
        return s
    }
    func couleur(_ k: Key) -> Int { let c = entier(k, 8); return (0..<8).contains(c) ? c : 8 }
}
extension Support {
    enum CodingKeys: String, CodingKey { case nom, type, note, couleur, ordre, valeurs, mouvements, heures }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(nom: c.lis(.nom, "Sans nom"), type: c.lis(.type, "Autre"), note: c.lis(.note, ""), couleur: c.couleur(.couleur), ordre: c.entier(.ordre, 99),
                  valeurs: c.dates(.valeurs), mouvements: (c.dico(.mouvements) as [String: Mouvement]).filter { Jour.valide($0.value.d) }, heures: c.dates(.heures))
    }
}
extension Banque {
    enum CodingKeys: String, CodingKey { case nom, ordre }
    init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); self.init(nom: c.lis(.nom, "Sans nom"), ordre: c.entier(.ordre, 99)) }
}
extension Compte {
    enum CodingKeys: String, CodingKey { case nom, type, couleur, ordre, banque, taux, soldes, heures }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(nom: c.lis(.nom, "Sans nom"), type: c.lis(.type, "Autre"), couleur: c.couleur(.couleur), ordre: c.entier(.ordre, 99),
                  banque: c.lis(.banque, nil), taux: c.lis(.taux, nil), soldes: c.dates(.soldes), heures: c.dates(.heures))
    }
}
extension Bien {
    enum CodingKeys: String, CodingKey { case nom, prix, date, notaire, travaux, apport, part, ordre, valeurs, loc }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(nom: c.lis(.nom, "Sans nom"), prix: try c.decode(Double.self, forKey: .prix), date: try c.jour(.date), notaire: c.lis(.notaire, 0), travaux: c.lis(.travaux, 0),
                  apport: c.lis(.apport, 0), part: c.lis(.part, 100), ordre: c.entier(.ordre, 0), valeurs: c.dates(.valeurs), loc: c.lis(.loc, nil))
    }
}
extension Location {
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(loyer: try c.decode(Double.self, forKey: .loyer), mois: min(12, max(0, c.lis(.mois, 12))), tf: c.lis(.tf, 0), copro: c.lis(.copro, 0), ass: c.lis(.ass, 0), gestion: c.lis(.gestion, 0), entretien: c.lis(.entretien, 0))
    }
}
extension Pret {
    enum CodingKeys: String, CodingKey { case bien, nom, montant, taux, mois, debut, ass, dif, dift, ra, ordre, asst, assr, dossier }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(bien: c.lis(.bien, "principal"), nom: c.lis(.nom, "Prêt"), montant: try c.decode(Double.self, forKey: .montant), taux: c.lis(.taux, 0),
                  mois: min(1200, max(1, c.entier(.mois, 1))), debut: try c.jour(.debut), ass: c.lis(.ass, 0), dif: max(0, c.entier(.dif, 0)), dift: c.lis(.dift, "p"),
                  ra: (c.dico(.ra) as [String: Remboursement]).filter { Jour.valide($0.value.d) }, ordre: c.entier(.ordre, 99), asst: c.lis(.asst, nil), assr: c.lis(.assr, nil), dossier: c.lis(.dossier, nil))
    }
}
extension Remboursement {
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(d: try c.jour(.d), m: try c.decode(Double.self, forKey: .m), e: c.lis(.e, "d"))
    }
}

// MARK: Fichier de sauvegarde

extension Donnees: Codable {
    private enum Cle: String, CodingKey { case format, version, documents }
    private enum CleDoc: String, CodingKey { case col, id, data }
    private static let format = "suivi-investissement"

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Cle.self)
        guard try c.decode(String.self, forKey: .format) == Self.format, try c.decode(Int.self, forKey: .version) == 1 else {
            throw DecodingError.dataCorruptedError(forKey: .format, in: c, debugDescription: "format inconnu")
        }
        var l = try c.nestedUnkeyedContainer(forKey: .documents)
        while !l.isAtEnd {
            let x = try l.nestedContainer(keyedBy: CleDoc.self), id = try x.decode(String.self, forKey: .id)
            switch try x.decode(String.self, forKey: .col) {
            case "supports": var v = try x.decode(Support.self, forKey: .data); v.id = id; supports.append(v)
            case "banques": var v = try x.decode(Banque.self, forKey: .data); v.id = id; banques.append(v)
            case "comptes": var v = try x.decode(Compte.self, forKey: .data); v.id = id; comptes.append(v)
            case "biens": var v = try x.decode(Bien.self, forKey: .data); v.id = id; biens.append(v)
            case "prets": var v = try x.decode(Pret.self, forKey: .data); v.id = id; prets.append(v)
            default: throw DecodingError.dataCorruptedError(forKey: .col, in: x, debugDescription: "type inconnu")
            }
        }
        trie()
    }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: Cle.self)
        try c.encode(Self.format, forKey: .format); try c.encode(1, forKey: .version)
        var l = c.nestedUnkeyedContainer(forKey: .documents)
        func ecris<T: Encodable & Identifiable>(_ col: String, _ v: [T]) throws where T.ID == String {
            for x in v { var y = l.nestedContainer(keyedBy: CleDoc.self); try y.encode(col, forKey: .col); try y.encode(x.id, forKey: .id); try y.encode(x, forKey: .data) }
        }
        try ecris("supports", supports); try ecris("banques", banques); try ecris("comptes", comptes); try ecris("biens", biens); try ecris("prets", prets)
    }
}
