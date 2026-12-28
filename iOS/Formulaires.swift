import SwiftUI

struct FormulaireVue: View {
    var feuille: Feuille
    @Environment(Store.self) private var store
    var body: some View {
        let x = store.donnees
        switch feuille {
        case .maj(let id): FMaj(l: x.supports.filter { id == nil || $0.id == id })
        case .mouvement(let id, let k): FMouvement(x, id, k)
        case .valorisation(let id, let d): if let s = x.supports.first(where: { $0.id == id }) { FValeur(s.nom, s.valeurs[d], d) { v, n in try store.modifie("Mise à jour modifiée") { try $0.valorise(id, v, le: n, ancienne: d) } } supprime: { try store.modifie("Mise à jour supprimée") { x in if let i = x.supports.firstIndex(where: { $0.id == id }) { x.supports[i].valeurs[d] = nil } } } }
        case .support(let id): FSupport(x.supports.first { $0.id == id })
        case .soldes(let id): FSoldes(l: x.comptes.filter { id == nil || $0.id == id }, seul: id)
        case .banque(let id): FBanque(x.banques.first { $0.id == id })
        case .compte(let id, let b): FCompte(x.comptes.first { $0.id == id }, b)
        case .solde(let id, let d): if let c = x.comptes.first(where: { $0.id == id }) { FValeur(store.calcul.nomLong(c), c.soldes[d], d, champ: "Solde") { v, n in try store.modifie("Mise à jour modifiée") { try $0.solde(id, v, le: n, ancien: d) } } supprime: { try store.modifie("Mise à jour supprimée") { x in if let i = x.comptes.firstIndex(where: { $0.id == id }) { x.comptes[i].soldes[d] = nil } } } }
        case .bien(let id): FBien(x.biens.first { $0.id == id })
        case .estimation(let id, let d): if let b = x.biens.first(where: { $0.id == id }) {
            FValeur(b.nom, d.flatMap { b.valeurs[$0] }, d ?? Jour.aujourdhui, champ: "Valeur estimée") { v, n in
                guard v > 0 else { throw Invalide("Indique la valeur estimée.") }
                if n != d, d != nil, b.valeurs[n] != nil { throw Invalide("Il y a déjà une estimation à cette date.") }
                try store.modifie("Estimation enregistrée") { x in if let i = x.biens.firstIndex(where: { $0.id == id }) { if let d { x.biens[i].valeurs[d] = nil }; x.biens[i].valeurs[n] = v } }
            } supprime: { if let d { try store.modifie("Estimation supprimée") { x in if let i = x.biens.firstIndex(where: { $0.id == id }) { x.biens[i].valeurs[d] = nil } } } }
        }
        case .remboursement(let id, let k): if let p = x.prets.first(where: { $0.id == id }) { FRemboursement(p, k) }
        case .credit(let id, let k): FCredit(id, x.prets.filter { $0.bien == id }, k)
        case .prixDuBien: ExplicationPrix()
        case .reglages: Reglages()
        }
    }
}

// MARK: Éléments communs

struct Suppression { var titre: String, question: String?, action: () throws -> Void }

private struct Formulaire<C: View>: View {
    var titre: String
    var suppression: Suppression?
    var valide: () throws -> Void
    @ViewBuilder var contenu: C
    @Environment(\.dismiss) private var dismiss
    @State private var erreur: String?
    @State private var demande = false

    init(_ titre: String, suppression: Suppression? = nil, valide: @escaping () throws -> Void, @ViewBuilder contenu: () -> C) { self.titre = titre; self.suppression = suppression; self.valide = valide; self.contenu = contenu() }
    var body: some View {
        NavigationStack {
            Form {
                contenu
                if let s = suppression {
                    Button(s.titre, role: .destructive) { if s.question == nil { essaie(s.action) } else { demande = true } }
                        .confirmationDialog(s.question ?? "", isPresented: $demande, titleVisibility: .visible) { Button("Supprimer", role: .destructive) { essaie(s.action) } }
                }
            }
            .navigationTitle(titre).navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { essaie(valide) } }
            }
            .alert("À corriger", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) { Button("OK") {} } message: { Text(erreur ?? "") }
        }
    }
    private func essaie(_ f: () throws -> Void) { do { try f(); dismiss() } catch { erreur = error.localizedDescription } }
}
struct ChampMontant: View {
    var nom: String, unite = "€"
    @Binding var texte: String
    var indice = ""
    init(_ nom: String, _ texte: Binding<String>, indice: String = "", unite: String = "€") { self.nom = nom; _texte = texte; self.indice = indice; self.unite = unite }
    var body: some View {
        HStack {
            Text(nom).lineLimit(2).layoutPriority(1).accessibilityHidden(true)
            HStack(spacing: 4) { TextField(nom, text: $texte, prompt: Text(indice)).keyboardType(.decimalPad).multilineTextAlignment(.trailing).monospacedDigit().frame(minWidth: 90).accessibilityLabel(nom); if !unite.isEmpty { Text(unite).foregroundStyle(.secondary).fixedSize() } }
        }
    }
}
private struct ChampDate: View {
    var nom = "Date"
    @Binding var date: Date
    var libre = false
    var body: some View {
        if libre { DatePicker(nom, selection: $date, displayedComponents: .date) } else { DatePicker(nom, selection: $date, in: ...Date(), displayedComponents: .date) }
    }
}
private func nomRequis(_ s: String, _ quoi: String) throws -> String {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines); if t.isEmpty { throw Invalide("Donne un nom à \(quoi).") }; return String(t.prefix(40))
}
private func requis(_ s: String, _ nom: String) throws -> Double { guard let v = try Fmt.montant(s, nom) else { throw Invalide("\(nom) : indique un montant.") }; return v }
private extension Array where Element: Identifiable { func rang(_ id: Element.ID) -> Int? { firstIndex { $0.id == id } } }

/// Une valeur à une date : valorisation, solde ou estimation.
private struct FValeur: View {
    var titre: String, champ: String, neuf: Bool
    var valide: (Double, String) throws -> Void, supprime: () throws -> Void
    @State private var v: String
    @State private var d: Date
    init(_ titre: String, _ v: Double?, _ d: String, champ: String = "Valorisation", valide: @escaping (Double, String) throws -> Void, supprime: @escaping () throws -> Void) {
        self.titre = titre; self.champ = champ; neuf = v == nil; self.valide = valide; self.supprime = supprime
        _v = State(initialValue: v.map(Fmt.champ) ?? ""); _d = State(initialValue: Jour.date(d))
    }
    var body: some View {
        Formulaire(titre, suppression: neuf ? nil : Suppression(titre: "Supprimer", question: nil, action: supprime)) { try valide(requis(v, champ), Jour.texte(d)) } contenu: { ChampMontant(champ, $v); ChampDate(date: $d) }
    }
}

// MARK: Investissements

private struct FMaj: View {
    var l: [Support]
    @Environment(Store.self) private var store
    @State private var v: [String: String] = [:]
    @State private var d = Date()
    var body: some View {
        let c = store.calcul
        Formulaire("Mettre à jour") {
            let j = Jour.texte(d)
            let n = try l.compactMap { s in try Fmt.montant(v[s.id] ?? "", s.nom).map { (s.id, $0) } }
            if n.isEmpty { throw Invalide("Saisis au moins une valorisation.") }
            try store.modifie(n.count > 1 ? "Valorisations mises à jour" : "Valorisation mise à jour") { x in for (id, m) in n { try x.valorise(id, m, le: j) } }
        } contenu: {
            Section { ChampDate(date: $d) } footer: { Text("Saisis tout ce qu’il y a sur la plateforme : placements, espèces et dividendes compris.\(l.count > 1 ? " Un champ vide reste inchangé." : "")") }
            Section { ForEach(l) { s in ChampMontant(s.nom, Binding(get: { v[s.id] ?? "" }, set: { v[s.id] = $0 }), indice: Fmt.champ(cents(c.valeur(s.id)))) } }
        }
    }
}
private struct FMouvement: View {
    var x: Donnees, cle: String?, e: Mouvement?
    @Environment(Store.self) private var store
    @State private var sid: String
    @State private var t: Sens
    @State private var m: String
    @State private var d: Date
    @State private var compte: String
    @State private var note: String
    init(_ x: Donnees, _ id: String?, _ k: String?) {
        self.x = x; cle = k
        let s = x.supports.first { $0.id == id } ?? x.supports.first, e = k.flatMap { s?.mouvements[$0] }
        self.e = e
        _sid = State(initialValue: s?.id ?? ""); _t = State(initialValue: e?.t ?? .versement); _m = State(initialValue: e.map { Fmt.champ($0.m) } ?? "")
        _d = State(initialValue: e.map { Jour.date($0.d) } ?? Date()); _note = State(initialValue: e?.n ?? "")
        _compte = State(initialValue: x.comptes.contains { $0.id == e?.c } ? e?.c ?? "" : "")
    }
    var body: some View {
        Formulaire(e == nil ? "Nouveau mouvement" : "Mouvement", suppression: cle.map { k in Suppression(titre: "Supprimer le mouvement", question: nil) { try store.modifie("Mouvement supprimé") { try $0.supprimeMouvement(sid, k) } } }) {
            let v = try Fmt.montantRequis(m, "Montant")
            try store.modifie(e == nil ? "\(t.nom) ajouté" : "Mouvement modifié") { try $0.enregistre(sid, cle: cle, d: Jour.texte(d), t: t, m: v, note: note.trimmingCharacters(in: .whitespaces), compte: compte.isEmpty ? nil : compte) }
        } contenu: {
            Section {
                Picker("Type", selection: $t) { ForEach(Sens.allCases, id: \.self) { Text($0.nom).tag($0) } }.pickerStyle(.segmented)
                Picker("Support", selection: $sid) { ForEach(x.supports) { Text($0.nom).tag($0.id) } }.disabled(e != nil)
                ChampMontant("Montant", $m); ChampDate(date: $d)
                if t != .impot, !x.comptes.isEmpty {
                    Picker(t == .versement ? "Depuis le compte" : "Vers le compte", selection: $compte) { Text("Aucun").tag(""); ForEach(x.comptes) { Text(store.calcul.nomLong($0)).tag($0.id) } }
                }
                TextField("Note (facultatif)", text: $note)
            } footer: { Text(aide) }
        }
    }
    private var aide: String {
        let a = switch t {
        case .versement: "La valorisation du support augmente d’autant, sauf si tu as déjà saisi une valorisation à une date plus récente."
        case .retrait: "La valorisation du support baisse d’autant, sauf si tu as déjà saisi une valorisation à une date plus récente."
        case .impot: "L’impôt que tu paies depuis ton compte courant. Il se déduit du gain, sans toucher à la valorisation. Ne note pas ce qui a déjà été prélevé avant que le retrait arrive sur ton compte."
        }
        return a + soldeApres
    }
    private var soldeApres: String {
        let c = store.calcul, j = Jour.texte(d)
        guard t != .impot, let k = x.comptes.first(where: { $0.id == compte }), let b = c.dernierSolde(k), let v = c.solde(k, sauf: cle) else { return "" }
        let ct = e?.c == k.id && e?.d == j ? e?.ct ?? 0 : Date().timeIntervalSince1970 * 1000
        guard c.compteApres(k, j, ct, b.d) else { return " Le solde de \(c.nomLong(k)) ne change pas : tu l’as saisi le \(Jour.long(b.d)), après ce mouvement." }
        return " Solde de \(c.nomLong(k)) après ce mouvement : \(Fmt.e2(v - t.signe((try? Fmt.montant(m, "")) ?? 0)))."
    }
}
private struct FSupport: View {
    var s: Support?
    @Environment(Store.self) private var store
    @State private var nom: String
    @State private var type: String
    @State private var note: String
    @State private var couleur: Int
    @State private var verse = ""
    @State private var val = ""
    @State private var d = Date()
    init(_ s: Support?) { self.s = s; _nom = State(initialValue: s?.nom ?? ""); _type = State(initialValue: s?.type ?? "PEA"); _note = State(initialValue: s?.note ?? ""); _couleur = State(initialValue: s?.couleur ?? -1) }
    var body: some View {
        Formulaire(s == nil ? "Ajouter un support" : "Modifier le support", suppression: s.map { s in Suppression(titre: "Supprimer ce support", question: "Supprimer \(s.nom) avec toutes ses valorisations et ses mouvements ?") { try store.modifie("\(s.nom) supprimé") { $0.supports.removeAll { $0.id == s.id } } } }) {
            let n = try nomRequis(nom, "ce support"), i = try Fmt.montant(verse, "Déjà versé"), v = try Fmt.montant(val, "Valorisation"), j = Jour.texte(d)
            try store.modifie(s == nil ? "\(n) ajouté" : "Support modifié") { x in
                if let s, let k = x.supports.rang(s.id) { x.supports[k].nom = n; x.supports[k].type = type; x.supports[k].note = note; x.supports[k].couleur = couleur; return }
                var y = Support(id: Donnees.id(), nom: n, type: type, note: note, couleur: couleur >= 0 ? couleur : Donnees.couleurLibre(x.supports.map(\.couleur)), ordre: (x.supports.map(\.ordre).max() ?? -1) + 1)
                if let i, i > 0 { y.mouvements[Donnees.id()] = Mouvement(d: j, t: .versement, m: i, n: "") }
                if let w = v ?? i { y.valeurs[j] = w }
                x.supports.append(y)
            }
        } contenu: {
            Section {
                TextField("Nom, ex. Assurance vie", text: $nom)
                Picker("Type", selection: $type) { ForEach(Support.types + (Support.types.contains(type) ? [] : [type]), id: \.self) { Text($0) } }
                TextField("Plateforme ou note (facultatif)", text: $note)
            }
            Section("Couleur") { ChoixCouleur(c: $couleur) }
            if s == nil {
                Section { ChampMontant("Déjà versé", $verse); ChampMontant("Valorisation", $val); ChampDate(date: $d) } footer: { Text("Si tu viens d’ouvrir ce placement, laisse la valorisation vide : elle sera égale au versement.") }
            }
        }
    }
}
private struct ChoixCouleur: View {
    @Binding var c: Int
    var body: some View {
        HStack { ForEach(0..<9) { i in Button { c = i } label: { Circle().fill(Color.serie(i)).frame(width: 26, height: 26).overlay { if c == i { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white) } }.frame(maxWidth: .infinity, minHeight: 40) }.buttonStyle(.plain).accessibilityLabel("Couleur \(i + 1)").accessibilityAddTraits(c == i ? .isSelected : []) } }
    }
}

// MARK: Épargne

private struct FSoldes: View {
    var l: [Compte], seul: String?
    @Environment(Store.self) private var store
    @Environment(Navigation.self) private var nav
    @State private var v: [String: String] = [:]
    @State private var d = Date()
    var body: some View {
        let c = store.calcul
        Formulaire(seul == nil ? "Mettre à jour" : l.first.map(c.nomLong) ?? "") {
            let j = Jour.texte(d), n = try l.compactMap { k in try Fmt.montant(v[k.id] ?? "", c.nomLong(k)).map { (k.id, $0) } }
            if n.isEmpty { throw Invalide(seul == nil ? "Saisis au moins un solde." : "Indique le nouveau solde.") }
            try store.modifie(n.count > 1 ? "Soldes mis à jour" : "Solde mis à jour") { x in for (id, m) in n { try x.solde(id, m, le: j) } }
        } contenu: {
            Section { ChampDate(date: $d) } footer: { if seul == nil { Text("Un champ vide reste inchangé.") } }
            Section { ForEach(l) { k in ChampMontant(seul == nil ? c.nomLong(k) : "Nouveau solde", Binding(get: { v[k.id] ?? "" }, set: { v[k.id] = $0 }), indice: c.solde(k).map(Fmt.champ) ?? "") } }
            if let seul { Button("Modifier ou supprimer le compte") { nav.feuille = .compte(seul, banque: nil) } }
        }
    }
}
private struct FBanque: View {
    var b: Banque?
    @Environment(Store.self) private var store
    @State private var nom: String
    @State private var a: Set<String> = []
    init(_ b: Banque?) { self.b = b; _nom = State(initialValue: b?.nom ?? "") }
    var body: some View {
        let libres = store.donnees.comptes.filter { store.calcul.banque($0) == nil }
        Formulaire(b == nil ? "Ajouter une banque" : "Modifier la banque", suppression: b.map { b in Suppression(titre: "Supprimer cette banque", question: "Ses comptes resteront, dans « Sans banque ».") { try store.modifie("\(b.nom) supprimée") { $0.banques.removeAll { $0.id == b.id } } } }) {
            let n = try nomRequis(nom, "cette banque"), id = b?.id ?? Donnees.id()
            if store.donnees.banques.contains(where: { $0.id != b?.id && $0.nom.lowercased() == n.lowercased() }) { throw Invalide("Tu as déjà une banque de ce nom.") }
            try store.modifie(b == nil ? "\(n) ajoutée" : "Banque modifiée") { x in
                if let i = x.banques.rang(id) { x.banques[i].nom = n } else { x.banques.append(Banque(id: id, nom: n, ordre: (x.banques.map(\.ordre).max() ?? -1) + 1)) }
                for i in x.comptes.indices where a.contains(x.comptes[i].id) { x.comptes[i].banque = id }
            }
        } contenu: {
            TextField("Nom, ex. Boursorama", text: $nom)
            if !libres.isEmpty { Section("Comptes à y ranger") { ForEach(libres) { k in Toggle(k.nom == k.type ? k.nom : "\(k.nom) (\(k.type))", isOn: Binding(get: { a.contains(k.id) }, set: { if $0 { a.insert(k.id) } else { a.remove(k.id) } })) } } }
        }
    }
}
private struct FCompte: View {
    var c: Compte?
    @Environment(Store.self) private var store
    @State private var type: String
    @State private var banque: String
    @State private var nom: String
    @State private var taux: String
    @State private var v = ""
    @State private var d = Date()
    init(_ c: Compte?, _ b: String?) { self.c = c; _type = State(initialValue: c?.type ?? "Compte courant"); _banque = State(initialValue: c?.banque ?? b ?? ""); _nom = State(initialValue: c.map { $0.nom == $0.type ? "" : $0.nom } ?? ""); _taux = State(initialValue: c?.taux.map(Fmt.champ) ?? "") }
    var body: some View {
        let bs = store.donnees.banques
        Formulaire(c == nil ? "Ajouter un compte" : "Modifier le compte", suppression: c.map { c in Suppression(titre: "Supprimer ce compte", question: "Supprimer \(c.nom) avec tous ses soldes ?") { try store.modifie("\(c.nom) supprimé") { $0.comptes.removeAll { $0.id == c.id } } } }) {
            let t = nom.trimmingCharacters(in: .whitespaces), n = t.isEmpty ? type : String(t.prefix(40)), b = bs.contains { $0.id == banque } ? banque : nil, j = Jour.texte(d), s = c == nil ? try requis(v, "Solde") : 0, r = try Fmt.nombre(taux, "Rendement").flatMap { $0 > 0 ? $0 : nil }
            if let r, r > 30 { throw Invalide("Vérifie le rendement : il dépasse 30 %.") }
            try store.modifie(c == nil ? "\(n) ajouté" : "Compte modifié") { x in
                if let c, let i = x.comptes.rang(c.id) { x.comptes[i].nom = n; x.comptes[i].type = type; x.comptes[i].banque = b; x.comptes[i].taux = r; return }
                let id = Donnees.id()
                x.comptes.append(Compte(id: id, nom: n, type: type, couleur: Donnees.couleurLibre(x.comptes.map(\.couleur)), ordre: (x.comptes.map(\.ordre).max() ?? -1) + 1, banque: b, taux: r)); try x.solde(id, s, le: j)
            }
        } contenu: {
            Section {
                Picker("Type", selection: $type) { ForEach(Compte.types + (Compte.types.contains(type) ? [] : [type]), id: \.self) { Text($0) } }
                if !bs.isEmpty { Picker("Banque", selection: $banque) { Text("Aucune").tag(""); ForEach(bs) { Text($0.nom).tag($0.id) } } }
                TextField("Nom (facultatif), ex. Compte joint", text: $nom)
                ChampMontant("Rendement par an", $taux, indice: "Facultatif", unite: "%")
            } footer: { Text("Le rendement est affiché pour information : il ne change aucun solde.") }
            if c == nil { Section { ChampMontant("Solde", $v); ChampDate(date: $d) } }
        }
    }
}

// MARK: Immobilier

private struct SaisiePret: Identifiable {
    var id: String, avant: Pret?, nom = "", montant = "", taux = "", duree = "", debut = Date(), ass = "", assTaux = false, assReste = false, dossier = "", dif = "", dift = "p"
    init(_ p: Pret? = nil) {
        id = p?.id ?? Donnees.id(); avant = p; guard let p else { return }
        nom = p.nom; montant = Fmt.champ(p.montant); taux = Fmt.champ(p.taux); duree = Fmt.champ(cents(Double(p.mois) / 12)); debut = Jour.date(p.debut)
        dossier = p.dossier.map(Fmt.champ) ?? ""; assReste = p.assr == true
        if let t = p.tauxAss { assTaux = true; ass = Fmt.champ(t) } else { ass = p.ass > 0 ? Fmt.champ(p.ass) : "" }
        dif = p.dif > 0 ? "\(p.dif)" : ""; dift = p.dift
    }
    /// Assurance par mois, et le taux s'il a été saisi.
    private func assurance(_ m: Double) throws -> (mois: Double, taux: Double?) {
        guard assTaux else { return (try Fmt.montant(ass, "Assurance") ?? 0, nil) }
        guard let t = try Fmt.nombre(ass, "Taux d’assurance"), t > 0 else { return (0, nil) }
        guard t <= 5 else { throw Invalide("Vérifie le taux d’assurance : il dépasse 5 %.") }
        return (Pret.assurance(m, t), t)
    }
    /// En mode taux : ce que cela fait par mois.
    var assParMois: Double? { assTaux ? (try? Fmt.montant(montant, "")).flatMap { try? assurance($0).mois }.flatMap { $0 > 0 ? $0 : nil } : nil }
    /// Convertit la saisie quand on change d'unité.
    mutating func change(enTaux: Bool) {
        guard enTaux != assTaux else { return }
        let m = (try? Fmt.montant(montant, "")) ?? 0, v = (try? Fmt.nombre(ass, "")) ?? 0
        ass = m > 0 && v > 0 ? Fmt.champ(enTaux ? (v * 1_200_000 / m).rounded() / 1000 : Pret.assurance(m, v)) : ""
        assTaux = enTaux
    }
    func pret(_ bien: String, _ defaut: String, _ ordre: Int) throws -> Pret {
        let m = try Fmt.montantRequis(montant, "Montant emprunté")
        guard let t = try Fmt.nombre(taux, "Taux") else { throw Invalide("Indique le taux, ou 0 pour un prêt à taux zéro.") }
        guard t <= 30 else { throw Invalide("Vérifie le taux : il dépasse 30 %.") }
        let ans = try Fmt.nombre(duree, "Durée") ?? 0
        guard ans <= 40 else { throw Invalide("La durée est en années : 40 au maximum.") }
        let mo = avant.flatMap { cents(Double($0.mois) / 12) == ans ? $0.mois : nil } ?? Int((ans * 12).rounded())
        guard mo > 0 else { throw Invalide("Indique la durée du crédit en années.") }
        let df = Int(min(1000, try Fmt.nombre(dif, "Différé") ?? 0).rounded())
        guard df < mo else { throw Invalide("Le différé doit être plus court que le prêt.") }
        let n = nom.trimmingCharacters(in: .whitespaces), a = try assurance(m)
        return Pret(id: id, bien: bien, nom: n.isEmpty ? defaut : n, montant: m, taux: t, mois: mo, debut: Jour.texte(debut), ass: a.mois, dif: df, dift: dift, ra: avant?.ra ?? [:], ordre: avant?.ordre ?? ordre, asst: a.taux, assr: a.taux != nil && assReste ? true : nil, dossier: try Fmt.montant(dossier, "Frais de dossier").flatMap { $0 > 0 ? $0 : nil })
    }
}
private struct ChampsPret: View {
    @Binding var p: SaisiePret
    var body: some View {
        TextField("Nom (facultatif), ex. PTZ", text: $p.nom)
        ChampMontant("Montant emprunté", $p.montant); ChampMontant("Taux hors assurance", $p.taux, indice: "3,20", unite: "%"); ChampMontant("Durée", $p.duree, indice: "25", unite: "ans")
        ChampDate(nom: "Première échéance", date: $p.debut, libre: true)
        VStack(alignment: .leading, spacing: 10) {
            Picker("Assurance", selection: Binding(get: { p.assTaux }, set: { p.change(enTaux: $0) })) { Text("Assurance en €").tag(false); Text("Assurance en %").tag(true) }.pickerStyle(.segmented)
            if p.assTaux { ChampMontant("Taux d’assurance par an", $p.ass, indice: "0,30", unite: "%") } else { ChampMontant("Assurance par mois", $p.ass) }
            if p.assTaux {
                Picker("Calculée sur le capital", selection: $p.assReste) { Text("Initial").tag(false); Text("Restant dû").tag(true) }
                if let m = p.assParMois { Text("Soit \(Fmt.e2(m)) \(p.assReste ? "le premier mois, puis de moins en moins" : "par mois, pendant tout le crédit").").font(.caption).foregroundStyle(.secondary) }
            }
        }
        ChampMontant("Frais de dossier", $p.dossier)
        ChampMontant("Différé, compris dans la durée", $p.dif, indice: "0", unite: "mois")
        if !p.dif.isEmpty { Picker("Pendant le différé", selection: $p.dift) { Text("Je paie les intérêts").tag("p"); Text("Assurance seule").tag("t") } }
    }
}
/// Un crédit, ajouté ou modifié depuis la fiche du bien.
private struct FCredit: View {
    var bien: String, autres: [Pret], avant: Pret?
    @Environment(Store.self) private var store
    @State private var p: SaisiePret
    init(_ bien: String, _ l: [Pret], _ k: String?) {
        let a = l.first { $0.id == k }
        self.bien = bien; avant = a; autres = l.filter { $0.id != k }; _p = State(initialValue: SaisiePret(a))
    }
    var body: some View {
        Formulaire(avant == nil ? "Nouveau crédit" : "Crédit", suppression: avant.map { a in Suppression(titre: "Supprimer ce crédit", question: "Supprimer \(a.nom) et ses remboursements anticipés ?") { try store.modifie("\(a.nom) supprimé") { $0.prets.removeAll { $0.id == a.id } } } }) {
            let y = try p.pret(bien, autres.isEmpty ? "Prêt principal" : "Prêt \(autres.count + 1)", (autres.map(\.ordre).max() ?? -1) + 1)
            try store.modifie(avant == nil ? "\(y.nom) ajouté" : "Crédit modifié") { x in
                if let i = x.prets.rang(y.id) { x.prets[i] = y } else { x.prets.append(y) }
                x.trie()
            }
        } contenu: { ChampsPret(p: $p) }
    }
}
private struct SaisieLocation {
    var loue = false, loyer = "", mois = "12", tf = "", copro = "", ass = "", gestion = "", entretien = ""
    init(_ l: Location?) {
        guard let l else { return }
        func z(_ x: Double) -> String { x > 0 ? Fmt.champ(x) : "" }
        loue = true; loyer = z(l.loyer); mois = Fmt.champ(l.mois); tf = z(l.tf); copro = z(l.copro); ass = z(l.ass); gestion = z(l.gestion); entretien = z(l.entretien)
    }
    func location() throws -> Location? {
        guard loue else { return nil }
        let n = try Fmt.nombre(mois, "Mois loués") ?? 12
        guard n <= 12 else { throw Invalide("Mois loués par an : 12 au maximum.") }
        return Location(loyer: try Fmt.montantRequis(loyer, "Loyer par mois"), mois: n, tf: try Fmt.montant(tf, "Taxe foncière") ?? 0, copro: try Fmt.montant(copro, "Copropriété") ?? 0,
                        ass: try Fmt.montant(ass, "Assurance du bien") ?? 0, gestion: try Fmt.montant(gestion, "Gestion") ?? 0, entretien: try Fmt.montant(entretien, "Entretien") ?? 0)
    }
}
private struct FBien: View {
    var b: Bien?
    @Environment(Store.self) private var store
    @State private var nom: String
    @State private var prix: String
    @State private var d: Date
    @State private var notaire: String
    @State private var travaux: String
    @State private var apport: String
    @State private var part: String
    @State private var l: [SaisiePret]
    @State private var loc: SaisieLocation
    init(_ b: Bien?) {
        func z(_ x: Double?) -> String { x.map { $0 > 0 ? Fmt.champ($0) : "" } ?? "" }
        self.b = b; _nom = State(initialValue: b?.nom ?? ""); _prix = State(initialValue: z(b?.prix)); _d = State(initialValue: b.map { Jour.date($0.date) } ?? Date())
        _notaire = State(initialValue: z(b?.notaire)); _travaux = State(initialValue: z(b?.travaux)); _apport = State(initialValue: z(b?.apport)); _part = State(initialValue: Fmt.champ(b?.part ?? 100))
        _l = State(initialValue: []); _loc = State(initialValue: SaisieLocation(b?.loc))
    }
    var body: some View {
        Formulaire(b == nil ? "Ajouter un bien" : "Modifier le bien", suppression: b.map { b in Suppression(titre: "Supprimer ce bien", question: "Supprimer \(b.nom) et ses crédits ?") { try store.modifie("\(b.nom) supprimé") { x in x.biens.removeAll { $0.id == b.id }; x.prets.removeAll { $0.bien == b.id } } } }) {
            let id = b?.id ?? Donnees.id(), n = try nomRequis(nom, "ce bien"), q = try Fmt.nombre(part, "Part détenue") ?? 100
            guard q > 0, q <= 100 else { throw Invalide("La part détenue doit être entre 1 et 100 %.") }
            let y = Bien(id: id, nom: n, prix: try Fmt.montantRequis(prix, "Prix d’achat"), date: Jour.texte(d), notaire: try Fmt.montant(notaire, "Frais de notaire") ?? 0, travaux: try Fmt.montant(travaux, "Travaux") ?? 0,
                         apport: try Fmt.montant(apport, "Apport") ?? 0, part: q, ordre: b?.ordre ?? (store.donnees.biens.map(\.ordre).max() ?? -1) + 1, valeurs: b?.valeurs ?? [:], loc: try loc.location())
            let ps = try l.enumerated().map { try $1.pret(id, l.count > 1 ? "Prêt \($0 + 1)" : "Prêt principal", $0) }
            try store.modifie(b == nil ? "\(n) ajouté" : "Bien modifié") { x in
                if let i = x.biens.rang(id) { x.biens[i] = y } else { x.biens.append(y) }
                x.prets += ps; x.trie()
            }
        } contenu: {
            Section {
                TextField("Nom, ex. Résidence principale", text: $nom)
                ChampMontant("Prix d’achat", $prix); ChampDate(nom: "Date d’achat", date: $d, libre: true)
                ChampMontant("Frais de notaire", $notaire); ChampMontant("Travaux", $travaux); ChampMontant("Apport", $apport); ChampMontant("Part détenue", $part, unite: "%")
            }
            Section {
                Toggle("Bien loué", isOn: $loc.loue)
                if loc.loue {
                    ChampMontant("Loyer par mois, hors charges", $loc.loyer); ChampMontant("Mois loués par an", $loc.mois, unite: "mois")
                    ChampMontant("Taxe foncière par an", $loc.tf); ChampMontant("Copropriété par an", $loc.copro); ChampMontant("Assurance du bien par an", $loc.ass)
                    ChampMontant("Gestion par an", $loc.gestion); ChampMontant("Entretien par an", $loc.entretien)
                }
            } footer: { if loc.loue { Text("Saisis les montants du bien entier, même si tu n’en détiens qu’une part. Pour la copropriété, ne compte que ce que le locataire ne te rembourse pas.") } }
            // Ensuite, les crédits se gèrent depuis la fiche du bien.
            if b == nil {
                ForEach($l) { $p in
                    Section {
                        ChampsPret(p: $p)
                        Button("Retirer ce crédit", role: .destructive) { let id = p.id; l.removeAll { $0.id == id } }
                    } header: { Text("Crédit") }
                }
                Button("Ajouter un crédit", systemImage: "plus") { l.append(SaisiePret()) }
            }
        }
    }
}
private struct FRemboursement: View {
    var p: Pret, cle: String?
    @Environment(Store.self) private var store
    @State private var m: String
    @State private var d: Date
    @State private var e: String
    init(_ p: Pret, _ k: String?) { self.p = p; cle = k; let r = k.flatMap { p.ra[$0] }; _m = State(initialValue: r.map { Fmt.champ($0.m) } ?? ""); _d = State(initialValue: r.map { Jour.date($0.d) } ?? Date()); _e = State(initialValue: r?.e ?? "d") }
    private func ecris(_ t: String, _ k: String, _ r: Remboursement?) throws { try store.modifie(t) { x in if let i = x.prets.rang(p.id) { x.prets[i].ra[k] = r } } }
    var body: some View {
        Formulaire("Remboursement anticipé", suppression: cle.map { k in Suppression(titre: "Supprimer", question: nil) { try ecris("Remboursement supprimé", k, nil) } }) {
            let v = try Fmt.montantRequis(m, "Montant"), j = Jour.texte(d)
            var sans = p; if let cle { sans.ra[cle] = nil }
            let max = Calcul.etat(sans, j).reste
            if v > max { throw Invalide("Il ne restait que \(Fmt.e2(max)) à rembourser à cette date.") }
            try ecris(cle == nil ? "Remboursement ajouté" : "Remboursement modifié", cle ?? Donnees.id(), Remboursement(d: j, m: v, e: e))
        } contenu: {
            ChampMontant("Montant", $m); ChampDate(date: $d)
            Picker("Effet", selection: $e) { Text("Raccourcir la durée").tag("d"); Text("Baisser la mensualité").tag("m") }
        }
    }
}
