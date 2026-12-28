import Foundation

/// Situation d'un ou plusieurs supports à une date.
struct Somme: Equatable {
    var verse = 0.0, retire = 0.0, impots = 0.0, val = 0.0, saisie = ""
    var bourse: Bourse?          // Total seulement
    var place: Double { verse - retire }
    var gain: Double { val + retire - verse - impots }
    /// Versements sortis de ta poche : sans la part prise sur des retraits passés.
    var neuf: Double { bourse?.neuf ?? verse }
    var perf: Double? { neuf != 0 ? gain / neuf : nil }
}
/// Retraits non réinvestis : chaque retrait s'y ajoute, puis un impôt ou un versement y puise d'abord.
struct Bourse: Equatable { var reste = 0.0, neuf = 0.0, repris = 0.0, imp = 0.0, par: [String: Double] = [:] }
struct Periode: Identifiable, Equatable {
    var debut: String, nom: String
    var verse = 0.0, retire = 0.0, impots = 0.0, val = 0.0, gain = 0.0, base = 0.0
    var id: String { debut + nom }
    var perf: Double? { base > 0 ? gain / base : nil }
}
struct Point: Identifiable, Equatable { var d: String, s: Somme; var id: String { d } }
struct PointPatrimoine: Identifiable, Equatable {
    var d: String, inv: Double, place: Double, gain: Double, ep: Double, im: Double
    var id: String { d }
    var total: Double { inv + ep + im }
}
struct Echeance: Equatable { var d: String, int: Double, cap: Double, ass: Double, reste: Double, anticipe = false }
struct EtatPret: Identifiable {
    var p: Pret, reste: Double, remb: Double, paye: Double, avenir: Double, prochaine: Echeance?, fin: String?
    var id: String { p.id }
    var mensualite: Double { prochaine.map { cents($0.int + $0.cap + $0.ass) } ?? 0 }
}
struct Fiche: Identifiable {
    var b: Bien, val: Double, prets: [EtatPret]
    var id: String { b.id }
    var q: Double { b.part / 100 }
    var reste: Double { cents(prets.reduce(0) { $0 + $1.reste }) }
    var net: Double { cents((val - reste) * q) }
    var remb: Double { cents(prets.reduce(0) { $0 + $1.remb }) }
    var emprunte: Double { cents(prets.reduce(0) { $0 + $1.p.montant }) }
    var cout: Double { cents(prets.reduce(0) { $0 + $1.paye + $1.avenir + ($1.p.dossier ?? 0) }) }
    var mensualite: Double { cents(prets.reduce(0) { $0 + $1.mensualite }) }
    var coutAchat: Double { cents(b.prix + b.notaire + b.travaux) }
    var rendement: Rendement? { b.loc.map { Rendement(loyers: $0.loyers, charges: $0.charges, prix: b.prix, cout: coutAchat, mensualite: mensualite) } }
}
/// Rendement d'un bien loué, avant impôts. Loyers et charges sont par an, la mensualité par mois.
struct Rendement: Equatable {
    var loyers: Double, charges: Double, prix: Double, cout: Double, mensualite: Double
    var brut: Double? { prix > 0 ? loyers / prix : nil }
    var net: Double? { cout > 0 ? (loyers - charges) / cout : nil }
    var cashflow: Double { cents((loyers - charges) / 12 - mensualite) }
}
struct LigneMvt: Identifiable { var k: String, m: Mouvement, s: Support; var id: String { s.id + k } }
struct LigneValeur: Identifiable { var d: String, v: Double, s: Support; var id: String { s.id + d } }

/// Tous les chiffres de l'app, calculés à partir des données. Sans interface : utilisable par un widget.
struct Calcul {
    struct Sup { let s: Support, vals: [(d: String, v: Double)], mvs: [(k: String, m: Mouvement)], dates: [String] }
    static let toujours = "9999"
    let x: Donnees, S: [Sup]
    private let plans: [String: [Echeance]]

    init(_ x: Donnees) {
        self.x = x
        plans = Dictionary(x.prets.map { ($0.id, Self.plan($0)) }) { a, _ in a }
        S = x.supports.map { s in
            let v = s.valeurs.sorted { $0.key < $1.key }.map { (d: $0.key, v: $0.value) }
            let m = s.mouvements.sorted { ($0.value.d, $0.key) < ($1.value.d, $1.key) }.map { (k: $0.key, m: $0.value) }
            return Sup(s: s, vals: v, mvs: m, dates: Set(v.map(\.d) + m.map(\.m.d)).sorted())
        }
    }

    // MARK: Investissements. sel = identifiant d'un support, nil = Total.

    func choix(_ sel: String?) -> [Sup] { sel.map { id in S.filter { $0.s.id == id } } ?? S }
    func dates(_ sel: String?) -> [String] { Set(choix(sel).flatMap(\.dates)).sorted() }

    /// Une valorisation comprend les mouvements du même jour. Ceux d'après s'y ajoutent ou s'en déduisent.
    private func situation(_ s: Sup, _ d: String) -> Somme {
        var r = Somme(), apres = 0.0, v = 0.0
        for x in s.vals { if x.d > d { break }; v = x.v; r.saisie = x.d }
        for (_, m) in s.mvs {
            if m.d > d { break }
            switch m.t { case .versement: r.verse += m.m; case .retrait: r.retire += m.m; case .impot: r.impots += m.m }
            if m.d > r.saisie { apres += m.t.signe(m.m) }
        }
        r.val = max(0, v + apres)
        return r
    }
    func valeur(_ id: String, _ d: String = toujours) -> Double { choix(id).first.map { situation($0, d).val } ?? 0 }

    /// À date égale : retraits, impôts, puis versements. `apres` est exclu.
    func bourse(_ d: String, apres: String = "") -> Bourse {
        let rang: [Sens: Int] = [.retrait: 0, .impot: 1, .versement: 2]
        var l: [(m: Mouvement, sid: String, i: Int)] = []
        for s in S { for (_, m) in s.mvs where m.d > apres && m.d <= d { l.append((m, s.s.id, l.count)) } }
        l.sort { ($0.m.d, rang[$0.m.t]!, $0.i) < ($1.m.d, rang[$1.m.t]!, $1.i) }
        var b = Bourse()
        for (m, sid, _) in l {
            if m.t == .retrait { b.reste = cents(b.reste + m.m); continue }
            let u = min(b.reste, m.m); b.reste = cents(b.reste - u)
            if m.t == .impot { b.imp = cents(b.imp + u) }
            else { b.repris = cents(b.repris + u); b.par[sid] = cents((b.par[sid] ?? 0) + u); b.neuf = cents(b.neuf + m.m - u) }
        }
        return b
    }
    func somme(_ sel: String?, _ d: String = toujours) -> Somme {
        var t = Somme()
        for s in choix(sel) {
            let a = situation(s, d)
            t.verse += a.verse; t.retire += a.retire; t.impots += a.impots; t.val += a.val; t.saisie = max(t.saisie, a.saisie)
        }
        if sel == nil { t.bourse = bourse(d) }
        return t
    }
    /// Supports du plus gros au plus petit.
    var parValeur: [(s: Support, v: Double)] {
        S.map { (s: $0.s, v: situation($0, Self.toujours).val) }.enumerated().sorted { ($1.element.v, $0.offset) < ($0.element.v, $1.offset) }.map(\.element)
    }

    /// Rendement annualisé depuis la première valorisation connue de chaque support. Nil avant six mois de suivi.
    func annualise(_ sel: String?) -> Double? {
        let l = choix(sel).filter { !$0.dates.isEmpty }
        guard let fin = l.compactMap(\.dates.last).max(), let debut = l.compactMap(\.dates.first).min() else { return nil }
        let t0 = Jour.date(debut).timeIntervalSince1970, an = 31_557_600.0
        func t(_ d: String) -> Double { (Jour.date(d).timeIntervalSince1970 - t0) / an }
        guard t(fin) * an / 86400 >= 180 else { return nil }
        var f: [(t: Double, a: Double)] = [], total = 0.0
        for s in l {
            let d0 = s.dates[0]; f.append((t(d0), -situation(s, d0).val))
            for (_, m) in s.mvs where m.d > d0 { f.append((t(m.d), m.t == .retrait ? m.m : -m.m)) }
            total += situation(s, fin).val
        }
        f.append((t(fin), total))
        func van(_ r: Double) -> Double { f.reduce(0) { $0 + $1.a / pow(1 + r, $1.t) } }
        var a = -0.99, b = 10.0
        if van(a) * van(b) > 0 { return nil }
        for _ in 0..<90 { let m = (a + b) / 2; if van(a) * van(m) <= 0 { b = m } else { a = m } }
        return (a + b) / 2
    }

    private func ecart(_ p: Somme, _ t: Somme, _ sel: String?, de: String, a: String, debut: String, nom: String) -> Periode {
        let v = t.verse - p.verse
        return Periode(debut: debut, nom: nom, verse: v, retire: t.retire - p.retire, impots: t.impots - p.impots, val: t.val, gain: t.gain - p.gain,
                       base: p.val + (sel == nil ? bourse(a, apres: de).neuf : v))
    }
    /// Mois civils : mouvements du mois, dernière valorisation connue en fin de mois.
    func mois(_ sel: String?) -> [Periode] {
        let D = dates(sel); guard D.count > 1 else { return [] }
        var r: [Periode] = [], p = somme(sel, D[0]), de = D[0]
        var k = String(D[0].prefix(7)); let fin = String(D.last!.prefix(7)), premier = k
        while k <= fin {
            let a = k + "-31", t = somme(sel, a)
            if k > premier || D[1].hasPrefix(k) { r.append(ecart(p, t, sel, de: de, a: a, debut: k + "-01", nom: Jour.mois(k + "-01"))) }
            p = t; de = a; k = String(Jour.plusMois(k + "-01", 1).prefix(7))
        }
        return r
    }
    /// Première ligne : ce qui précède le suivi. Puis une ligne par année.
    func annees(_ sel: String?) -> [Periode] {
        let D = dates(sel); guard let d0 = D.first, let a0 = Int(d0.prefix(4)), let a1 = Int(D.last!.prefix(4)) else { return [] }
        var p = somme(sel, d0), de = d0
        var r = [Periode(debut: "", nom: "Avant le " + Jour.long(d0), verse: p.verse, retire: p.retire, impots: p.impots, val: p.val, gain: p.gain)]
        for y in a0...a1 { let a = "\(y)-12-31", t = somme(sel, a); r.append(ecart(p, t, sel, de: de, a: a, debut: "\(y)-01-01", nom: "\(y)")); p = t; de = a }
        return r
    }

    /// Dates des n derniers mois (nil : toutes), avec au moins deux points.
    func fenetre(_ D: [String], _ n: Int?) -> [String] {
        guard let n, let fin = D.last else { return D }
        let e = Jour.plusMois(fin, -n), a = D.filter { $0 >= e }
        return a.count > 1 ? a : D
    }
    func serie(_ sel: String?, _ n: Int?) -> [Point] { fenetre(dates(sel), n).map { Point(d: $0, s: somme(sel, $0)) } }

    func mouvements(_ sel: String?) -> [LigneMvt] {
        choix(sel).flatMap { s in s.mvs.map { LigneMvt(k: $0.k, m: $0.m, s: s.s) } }.sorted { ($0.m.d, $0.k) > ($1.m.d, $1.k) }
    }
    func valorisations(_ sel: String?) -> [LigneValeur] {
        choix(sel).flatMap { s in s.vals.map { LigneValeur(d: $0.d, v: $0.v, s: s.s) } }.sorted { ($0.d, $0.v) > ($1.d, $1.v) }
    }

    // MARK: Épargne

    func dernierSolde(_ c: Compte, _ d: String = toujours) -> (d: String, v: Double)? { c.soldes.filter { $0.key <= d }.max { $0.key < $1.key }.map { ($0.key, $0.value) } }
    func liens(_ c: Compte) -> [LigneMvt] { S.flatMap { s in s.mvs.filter { $0.m.c == c.id && $0.m.t != .impot }.map { LigneMvt(k: $0.k, m: $0.m, s: s.s) } } }
    /// Un solde saisi après le mouvement fait foi.
    func compteApres(_ c: Compte, _ d: String, _ ct: Double, _ b: String) -> Bool { d > b || d == b && ct > (c.heures[b] ?? 0) }
    func solde(_ c: Compte, _ d: String = toujours, sauf: String? = nil) -> Double? {
        guard let b = dernierSolde(c, d) else { return nil }
        return liens(c).filter { $0.k != sauf && $0.m.d <= d && compteApres(c, $0.m.d, $0.m.ct ?? 0, b.d) }.reduce(b.v) { cents($0 - $1.m.t.signe($1.m.m)) }
    }
    func epargne(_ d: String = toujours) -> Double { x.comptes.reduce(0) { $0 + (solde($1, d) ?? 0) } }
    func banque(_ c: Compte) -> Banque? { x.banques.first { $0.id == c.banque } }
    /// Un compte qui porte le nom de sa banque est désigné par son type.
    func nomCourt(_ c: Compte) -> String { banque(c).map { $0.nom.lowercased() == c.nom.lowercased() } == true ? c.type : c.nom }
    func nomLong(_ c: Compte) -> String { banque(c).map { "\($0.nom), \(nomCourt(c))" } ?? c.nom }
    var parBanque: [(b: Banque?, l: [Compte], t: Double)] {
        func g(_ b: Banque?) -> (b: Banque?, l: [Compte], t: Double) {
            let l = x.comptes.filter { banque($0)?.id == b?.id }.sorted { (solde($0) ?? 0) > (solde($1) ?? 0) }
            return (b, l, l.reduce(0) { $0 + (solde($1) ?? 0) })
        }
        let sans = g(nil)
        return x.banques.map { g($0) }.sorted { $0.t > $1.t } + (sans.l.isEmpty ? [] : [sans])
    }

    // MARK: Immobilier

    /// Tableau d'amortissement : une ligne par échéance ou remboursement anticipé.
    static func plan(_ p: Pret) -> [Echeance] {
        let t = p.taux / 1200, dif = min(p.dif, p.mois - 1), assr = p.assr == true ? p.tauxAss : nil
        var L: [Echeance] = [], ra = p.ra.sorted { ($0.value.d, $0.key) < ($1.value.d, $1.key) }.map(\.value)[...]
        var n = p.mois, reste = p.montant, mens: Double?, capi = 0.0 // capi : intérêts reportés, remboursés en premier
        func calc(_ r: Double, _ k: Int) -> Double { cents(t > 0 ? r * t / (1 - pow(1 + t, -Double(k))) : r / Double(k)) }
        func paie(_ d: String, _ int: Double, _ x: Double, _ ass: Double, _ anticipe: Bool = false) {
            let u = min(capi, x); capi = cents(capi - u); reste = cents(reste - x)
            L.append(Echeance(d: d, int: cents(int + u), cap: cents(x - u), ass: ass, reste: reste, anticipe: anticipe))
        }
        var i = 0
        while i < n, reste > 0 {
            let d = Jour.plusMois(p.debut, i)
            while let x = ra.first, x.d < d {
                ra.removeFirst()
                let k = max(i, dif), M = mens ?? calc(reste, n - k); mens = M
                paie(x.d, 0, min(x.m, reste), 0, true)
                if reste <= 0 { break }
                if x.e == "m" || i < dif && p.dift == "t" && t > 0 { mens = nil }
                else {
                    let q = ((t > 0 ? -log(1 - reste * t / M) / log(1 + t) : reste / M) - 1e-3).rounded(.up)
                    if q.isFinite, q < Double(n) { n = min(n, k + max(1, Int(q))) }
                }
            }
            if reste <= 0 { break }
            let int = cents(reste * t), ass = assr.map { Pret.assurance(reste, $0) } ?? p.ass
            if i < dif {
                if p.dift == "t" { reste = cents(reste + int); capi = cents(capi + int); L.append(Echeance(d: d, int: 0, cap: 0, ass: ass, reste: reste)) }
                else { paie(d, int, 0, ass) }
            } else {
                let M = mens ?? calc(reste, n - i); mens = M
                paie(d, int, i == n - 1 ? reste : min(reste, cents(M - int)), ass)
            }
            i += 1
        }
        return L
    }
    static func etat(_ p: Pret, _ d: String = Jour.aujourdhui, plan L: [Echeance]? = nil) -> EtatPret {
        let L = L ?? plan(p), a = L.prefix { $0.d <= d }, z = L.dropFirst(a.count)
        func so(_ l: ArraySlice<Echeance>, _ k: KeyPath<Echeance, Double>) -> Double { cents(l.reduce(0) { $0 + $1[keyPath: k] }) }
        return EtatPret(p: p, reste: a.last?.reste ?? p.montant, remb: so(a, \.cap), paye: cents(so(a, \.int) + so(a, \.ass)), avenir: cents(so(z, \.int) + so(z, \.ass)),
                        prochaine: z.first { !$0.anticipe }, fin: L.last?.d)
    }
    func echeancier(_ p: Pret) -> [Echeance] { plans[p.id] ?? [] }
    /// La plus forte échéance à venir : pendant un différé, la prochaine sous-estime la charge. 0 si le prêt est soldé.
    /// La toute dernière est écartée : elle solde les arrondis et diffère de la mensualité affichée.
    func mensualiteMax(_ p: Pret, _ d: String = Jour.aujourdhui) -> Double {
        let l = echeancier(p).filter { $0.d > d && !$0.anticipe }.map { cents($0.int + $0.cap + $0.ass) }
        return (l.count > 1 ? l.dropLast() : l[...]).max() ?? 0
    }
    func prets(_ b: Bien) -> [Pret] { x.prets.filter { $0.bien == b.id } }
    func fiche(_ b: Bien, _ d: String = Jour.aujourdhui) -> Fiche {
        Fiche(b: b, val: b.valeurs.filter { $0.key <= d }.max { $0.key < $1.key }?.value ?? b.prix, prets: prets(b).map { Self.etat($0, d, plan: plans[$0.id]) })
    }
    var fiches: [Fiche] { x.biens.map { fiche($0) }.sorted { $0.net > $1.net } }
    func immobilier(_ d: String = Jour.aujourdhui) -> Double { cents(x.biens.filter { $0.date <= d }.reduce(0) { $0 + fiche($1, d).net }) }
    /// Tous les biens, même achetés à une date future.
    var immobilierNet: Double { cents(x.biens.reduce(0) { $0 + fiche($1).net }) }

    // MARK: Patrimoine

    var patrimoine: Double { somme(nil).val + epargne() + immobilierNet }
    /// La veille d'un premier solde est ajoutée, pour que la marche soit nette.
    func seriePatrimoine(_ n: Int?, _ auj: String = Jour.aujourdhui) -> [PointPatrimoine] {
        let deb = x.comptes.compactMap { $0.soldes.keys.min() }
        let D = Set(dates(nil) + x.comptes.flatMap(\.soldes.keys) + x.biens.flatMap(\.valeurs.keys) + [auj]).filter { $0 <= auj }
        let d0 = D.min() ?? auj, plus = deb.map(Jour.veille).filter { $0 > d0 && $0 < auj }
        return fenetre(D.union(plus).sorted(), n).map { d in
            let s = somme(nil, d)
            return PointPatrimoine(d: d, inv: s.val, place: s.place, gain: s.gain, ep: epargne(d), im: immobilier(d))
        }
    }
}

// MARK: Modifications

extension Donnees {
    private static func ms(_ d: Date) -> Double { (d.timeIntervalSince1970 * 1000).rounded() }
    static func couleurLibre(_ prises: [Int]) -> Int { (0..<8).first { !prises.contains($0) } ?? 8 }
    private func iS(_ id: String) throws -> Int { guard let i = supports.firstIndex(where: { $0.id == id }) else { throw Invalide("Ce support n’existe plus.") }; return i }
    private func iC(_ id: String) throws -> Int { guard let i = comptes.firstIndex(where: { $0.id == id }) else { throw Invalide("Ce compte n’existe plus.") }; return i }

    mutating func valorise(_ id: String, _ v: Double, le d: String, ancienne: String? = nil, now: Date = .now) throws {
        let i = try iS(id)
        if let a = ancienne, a != d {
            if supports[i].valeurs[d] != nil { throw Invalide("Il y a déjà une mise à jour de ce support à cette date.") }
            supports[i].valeurs[a] = nil
        }
        supports[i].valeurs[d] = v; supports[i].heures[d] = Self.ms(now)
    }
    /// Défait la correction que le mouvement avait faite sur la valorisation du jour, sauf si elle a été ressaisie depuis.
    private mutating func defait(_ i: Int, _ e: Mouvement) -> Bool {
        guard let vt = e.vt, let v = supports[i].valeurs[e.d], vt > (supports[i].heures[e.d] ?? 0) else { return false }
        supports[i].valeurs[e.d] = max(0, cents(v - e.t.signe(e.m)))
        return true
    }
    /// Ajoute ou modifie un mouvement. Une valorisation déjà saisie le même jour est corrigée du montant.
    mutating func enregistre(_ sid: String, cle: String?, d: String, t: Sens, m: Double, note: String, compte: String?, now: Date = .now) throws {
        let i = try iS(sid), e = cle.flatMap { supports[i].mouvements[$0] }, h = Self.ms(now)
        var x = Mouvement(d: d, t: t, m: m, n: note, c: e?.c, ct: e?.ct, vt: e?.vt)
        let defaite = e.map { defait(i, $0) } ?? false
        if e == nil || defaite {
            x.vt = nil
            if let v = supports[i].valeurs[d], t.signe(m) != 0 { supports[i].valeurs[d] = max(0, cents(v + t.signe(m))); x.vt = h }
        }
        x.c = t == .impot ? nil : compte
        if x.c == nil { x.ct = nil } else if x.c != e?.c || d != e?.d { x.ct = h }
        supports[i].mouvements[cle ?? Self.id()] = x
    }
    mutating func supprimeMouvement(_ sid: String, _ cle: String) throws {
        let i = try iS(sid); guard let e = supports[i].mouvements[cle] else { return }
        _ = defait(i, e); supports[i].mouvements[cle] = nil
    }
    mutating func solde(_ id: String, _ v: Double, le d: String, ancien: String? = nil, now: Date = .now) throws {
        let i = try iC(id)
        if let a = ancien, a != d {
            if comptes[i].soldes[d] != nil { throw Invalide("Il y a déjà une mise à jour de ce compte à cette date.") }
            comptes[i].soldes[a] = nil
        }
        comptes[i].soldes[d] = v; comptes[i].heures[d] = Self.ms(now)
    }
}
