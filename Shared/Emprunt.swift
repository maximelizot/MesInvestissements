import Foundation

/// Revenu ou charge par mois, ajouté à la main.
struct LigneSaisie: Codable, Equatable, Identifiable {
    var id = Donnees.id()
    /// Un des types proposés, ou un nom écrit dans une ancienne version.
    var nom = "Autre"
    var montant = ""
    static let loyer = "Loyer"
    static let revenus = ["Revenu", "Prime", loyer, "Pension reçue", "Autre"]
    static let charges = ["Crédit auto", "Crédit immobilier", "Crédit conso", loyer, "Pension versée", "Autre"]
}
extension LigneSaisie {
    private enum Cle: String, CodingKey { case id, nom, montant, loyer }
    /// Avant, un loyer était une case à cocher à côté d'un nom libre.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Cle.self), n = try c.decode(String.self, forKey: .nom).trimmingCharacters(in: .whitespaces)
        let l = try c.decodeIfPresent(Bool.self, forKey: .loyer) ?? false
        self.init(id: try c.decode(String.self, forKey: .id), nom: l ? Self.loyer : n.isEmpty ? "Autre" : n, montant: try c.decode(String.self, forKey: .montant))
    }
}
struct Emprunteur: Codable, Equatable, Identifiable {
    var id = Donnees.id(), nom = "", net = "", revenus: [LigneSaisie] = [], charges: [LigneSaisie] = [], apport = ""
}
/// Textes tels que saisis, pour les retrouver à l'identique.
struct SaisieEmprunt: Codable, Equatable {
    var locatif = false, loyer = "", moisLoues = "12", chargesAn = ""
    var emprunteurs = [Emprunteur(id: "moi", nom: "Moi")]
    /// Lignes de l'app à ne pas compter (voir `cleLoyer` et `cleCredit`), par exemple pour un bien qui sera vendu.
    var exclus: Set<String> = []
    var maPart = false
    /// Repères de décembre 2026, modifiables à l'écran.
    var duree = "25", taux = "3,9", ass = "0,3", endettement = "35", notaire = "8"

    static func cleLoyer(_ bien: String) -> String { "loyer:" + bien }
    static func cleCredit(_ bien: String) -> String { "credit:" + bien }
    func nom(_ e: Emprunteur) -> String {
        let t = e.nom.trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? "Emprunteur \((emprunteurs.firstIndex { $0.id == e.id } ?? 0) + 1)" : t
    }
}
/// Crédits et loyer mensuels d'un bien suivi dans l'app.
struct BienSimule: Identifiable {
    /// `actuelle` est la mensualité affichée dans la fiche ; `comptee` est plus forte si un différé est en cours.
    struct Credit: Equatable { var nom: String, actuelle: Double, comptee: Double, fin: String? }
    var b: Bien, credits: [Credit], loyer: Double
    var id: String { b.id }
    var mensualite: Double { cents(credits.reduce(0) { $0 + $1.comptee }) }
}

struct Emprunt {
    struct Foyer: Identifiable { var id: String, nom: String, revenus: Double, charges: Double }
    /// Part des loyers retenue par la plupart des banques.
    static let partLoyers = 0.7
    var revenus: Double, charges: Double, mensualite: Double, mois: Int, capital: Double
    var apport: Double, prix: Double, frais: Double
    /// Réglages lus dans la saisie, en %, pour détailler le calcul.
    var taux: Double, ass: Double, endettement: Double, notaire: Double
    /// Loyer espéré du projet, déjà ramené à 70 %.
    var loyerRetenu: Double
    var foyer: [Foyer], rendement: Rendement?, avertissements: [String]
    var cout: Double { max(0, cents(mensualite * Double(mois) - capital)) }
    var resteAVivre: Double { cents(revenus - charges - mensualite) }

    /// Capital remboursé par une mensualité, assurance comprise. Taux et assurance en % par an, assurance sur le capital de départ.
    static func capital(_ mensualite: Double, taux: Double, ass: Double, mois: Int) -> Double {
        let t = taux / 1200, n = Double(mois), credit = t > 0 ? t / (1 - pow(1 + t, -n)) : 1 / n
        return cents(mensualite / (credit + ass / 1200))
    }
}

extension Calcul {
    /// Biens qui pèsent sur la capacité : un crédit en cours ou un loyer.
    func biensSimules(maPart: Bool, _ d: String = Jour.aujourdhui) -> [BienSimule] {
        x.biens.compactMap { b in
            let q = maPart ? b.part / 100 : 1, r = cents((b.loc?.loyer ?? 0) * q)
            let l = fiche(b, d).prets.map { BienSimule.Credit(nom: $0.p.nom, actuelle: cents($0.mensualite * q), comptee: cents(mensualiteMax($0.p, d) * q), fin: $0.fin) }.filter { $0.comptee > 0 }
            return l.isEmpty && r == 0 ? nil : BienSimule(b: b, credits: l, loyer: r)
        }
    }

    func simule(_ s: SaisieEmprunt, _ d: String = Jour.aujourdhui) throws -> Emprunt {
        func taux(_ t: String, _ nom: String, max: Double) throws -> Double {
            guard let v = try Fmt.nombre(t, nom) else { throw Invalide("\(nom) : indique une valeur.") }
            guard v <= max else { throw Invalide("\(nom) : \(Fmt.champ(max)) % au maximum.") }
            return v
        }
        /// Un loyer reçu ne compte qu'en partie ; un loyer payé compte en entier.
        func somme(_ l: [LigneSaisie], loyers: Double) throws -> Double {
            try l.reduce(0) { $0 + (try Fmt.montant($1.montant, $1.nom) ?? 0) * ($1.nom == LigneSaisie.loyer ? loyers : 1) }
        }
        var apport = 0.0
        var foyer = try s.emprunteurs.map { e in
            let nom = s.nom(e)
            apport += try Fmt.montant(e.apport, "Apport, \(nom)") ?? 0
            return Emprunt.Foyer(id: e.id, nom: nom, revenus: cents(try (Fmt.montant(e.net, "Revenus nets, \(nom)") ?? 0) + somme(e.revenus, loyers: Emprunt.partLoyers)), charges: cents(try somme(e.charges, loyers: 1)))
        }
        let loyer = s.locatif ? try Fmt.montant(s.loyer, "Loyer espéré") ?? 0 : 0
        let loues = s.locatif ? try Fmt.nombre(s.moisLoues, "Mois loués") ?? 12 : 12
        guard loues <= 12 else { throw Invalide("Mois loués par an : 12 au maximum.") }
        let chargesAn = s.locatif ? try Fmt.montant(s.chargesAn, "Charges par an") ?? 0 : 0

        let ans = try Fmt.nombre(s.duree, "Durée") ?? 0
        guard ans <= 40 else { throw Invalide("La durée est en années : 40 au maximum.") }
        let mois = Int((ans * 12).rounded())
        guard mois > 0 else { throw Invalide("Indique la durée du crédit en années.") }
        let t = try taux(s.taux, "Taux", max: 30), a = try taux(s.ass, "Assurance", max: 5)
        let endettement = try taux(s.endettement, "Endettement maximal", max: 100), notaire = try taux(s.notaire, "Frais de notaire", max: 30)

        // Un 0 saisi suffit : un foyer peut ne vivre que des loyers suivis dans l'app.
        guard foyer.contains(where: { $0.revenus > 0 }) || s.emprunteurs.contains(where: { !$0.net.isEmpty }) else { throw Invalide("Indique les revenus du foyer pour voir le résultat.") }
        // Les biens suivis dans l'app sont ceux du premier emprunteur.
        for b in biensSimules(maPart: s.maPart, d) {
            if !s.exclus.contains(SaisieEmprunt.cleLoyer(b.id)) { foyer[0].revenus = cents(foyer[0].revenus + b.loyer * Emprunt.partLoyers) }
            if !s.exclus.contains(SaisieEmprunt.cleCredit(b.id)) { foyer[0].charges = cents(foyer[0].charges + b.mensualite) }
        }
        let loyerRetenu = cents(loyer * Emprunt.partLoyers)
        let revenus = cents(foyer.reduce(0) { $0 + $1.revenus } + loyerRetenu), charges = cents(foyer.reduce(0) { $0 + $1.charges })
        let m = max(0, cents(revenus * endettement / 100 - charges))
        let capital = Emprunt.capital(m, taux: t, ass: a, mois: mois), prix = cents((capital + apport) / (1 + notaire / 100)), frais = cents(capital + apport - prix)

        var av: [String] = []
        if m == 0 { av.append("Les charges atteignent déjà \(Fmt.champ(endettement)) % des revenus : il ne reste rien pour un nouveau crédit.") }
        if ans > 25 { av.append("Les banques prêtent sur 25 ans au plus, ou 27 ans dans certains cas (construction, gros travaux).") }
        if endettement > 35 { av.append("Au-delà de 35 % d’endettement, une banque ne peut accepter que par dérogation.") }
        if m > 0, apport < frais { av.append("L’apport ne couvre pas les frais de notaire (\(Fmt.e0(frais))) : beaucoup de banques le demandent.") }
        return Emprunt(revenus: revenus, charges: charges, mensualite: m, mois: mois, capital: capital, apport: cents(apport), prix: prix, frais: frais, taux: t, ass: a, endettement: endettement, notaire: notaire, loyerRetenu: loyerRetenu, foyer: foyer,
                       rendement: loyer > 0 && prix > 0 ? Rendement(loyers: cents(loyer * loues), charges: chargesAn, prix: prix, cout: cents(prix + frais), mensualite: m) : nil, avertissements: av)
    }
}
