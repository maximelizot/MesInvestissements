import SwiftUI

struct CapaciteEmprunt: View {
    @Environment(Store.self) private var store
    @Environment(Navigation.self) private var nav
    @State private var s: SaisieEmprunt
    @State private var demande = false
    init(_ s: SaisieEmprunt) { _s = State(initialValue: s) }

    var body: some View {
        let c = store.calcul, biens = c.biensSimules(maPart: s.maPart)
        Form {
            Section {
                Picker("Projet", selection: $s.locatif) { Text("Résidence principale").tag(false); Text("Locatif").tag(true) }.pickerStyle(.segmented)
            }
            resultat(Result { try c.simule(s) })
            if s.locatif {
                Section {
                    ChampMontant("Loyer espéré par mois", $s.loyer); ChampMontant("Mois loués par an", $s.moisLoues, unite: "mois"); ChampMontant("Charges par an", $s.chargesAn)
                } header: { Text("Location prévue") } footer: { Text("Loyer hors charges. Dans les charges : taxe foncière, copropriété, assurance, gestion, entretien.") }
            }
            ForEach($s.emprunteurs) { $e in emprunteur($e, biens) }
            Section {
                Button("Ajouter un emprunteur", systemImage: "person.badge.plus") { s.emprunteurs.append(Emprunteur()) }
            } footer: { Text("Pour emprunter en couple ou à plusieurs : les revenus et les charges s’additionnent. Un loyer ne compte qu’à 70 %, comme dans la plupart des banques.") }
            Section {
                ChampMontant("Durée", $s.duree, unite: "ans"); ChampMontant("Taux hors assurance", $s.taux, unite: "%")
                ChampMontant("Assurance par an", $s.ass, unite: "%"); ChampMontant("Endettement maximal", $s.endettement, unite: "%")
            } header: { Text("Crédit") }
            achat(c)
            Section {
                Button("Réinitialiser", role: .destructive) { demande = true }
                    .confirmationDialog("Effacer toute la saisie de cette simulation ?", isPresented: $demande, titleVisibility: .visible) { Button("Effacer", role: .destructive) { s = SaisieEmprunt() } }
            }
        }
        .navigationTitle("Capacité d’emprunt").navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
        .toolbar {
            // Le clavier numérique n'a pas de touche pour se fermer.
            ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("OK") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } }
        }
        .onChange(of: s) { store.retiens(s) }
    }

    @ViewBuilder private func resultat(_ r: Result<Emprunt, any Error>) -> some View {
        switch r {
        case .failure(let e): Section("Résultat") { Text(e.localizedDescription).foregroundStyle(.secondary) }
        case .success(let r):
            Section("Résultat") {
                Montant(valeur: r.capital, legende: r.foyer.count > 1 ? "Montant empruntable à \(r.foyer.count)" : "Montant empruntable")
                Chiffres(l: [Chiffre(nom: "Mensualité, assurance comprise", valeur: Fmt.e0(r.mensualite)), Chiffre(nom: "Prix du bien", valeur: Fmt.e0(r.prix)) { nav.feuille = .prixDuBien }, Chiffre(nom: "Frais de notaire", valeur: Fmt.e0(r.frais)),
                             Chiffre(nom: "Coût du crédit", valeur: Fmt.e0(r.cout)), Chiffre(nom: "Reste à vivre par mois", valeur: Fmt.e0(r.resteAVivre))])
                ForEach(r.avertissements, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").font(.subheadline).foregroundStyle(.secondary) }
                Ligne("Revenus retenus par mois", Fmt.e0(r.revenus)); Ligne("Charges par mois", Fmt.e0(r.charges))
                if r.foyer.count > 1 { ForEach(r.foyer) { f in Ligne(f.nom, Fmt.e0(f.revenus), detail: "Revenus par mois. Charges : \(Fmt.e0(f.charges))") } }
            }
            if let y = r.rendement {
                Section {
                    Chiffres(l: [Chiffre(nom: "Rendement brut", valeur: y.brut.map { Fmt.pct($0, 1) } ?? "—"), Chiffre(nom: "Net de charges", valeur: y.net.map { Fmt.pct($0, 1) } ?? "—"), Chiffre(nom: "Cash-flow par mois", valeur: Fmt.gain(y.cashflow))])
                } header: { Text("Rendement du projet") } footer: { Text("Avant impôts, pour un bien acheté au prix ci-dessus avec le montant empruntable en entier.") }
            }
        }
    }

    private func emprunteur(_ e: Binding<Emprunteur>, _ biens: [BienSimule]) -> some View {
        let id = e.wrappedValue.id, premier = id == s.emprunteurs.first?.id, l = premier ? biens : [], enPart = l.contains { $0.b.part < 100 }
        return Section {
            TextField("Nom, ex. Camille", text: e.nom)
            intertitre("Revenus", "arrow.down.circle.fill", .accentVert)
            ChampMontant("Revenus nets avant impôt", e.net)
            ForEach(l.filter { $0.loyer > 0 }) { x in suivi("Loyer, \(x.b.nom)", x.loyer, "Compté à 70 %", SaisieEmprunt.cleLoyer(x.id)) }
            ForEach(e.revenus) { l in LigneLibre(l: l, types: LigneSaisie.revenus) { e.wrappedValue.revenus.removeAll { $0.id == l.wrappedValue.id } } }
            ajout("Ajouter un revenu", LigneSaisie.revenus) { e.wrappedValue.revenus.append($0) }
            intertitre("Charges", "arrow.up.circle.fill", .orange)
            ForEach(l.filter { $0.mensualite > 0 }) { x in suivi("Crédit, \(x.b.nom)", x.mensualite, detail(x), SaisieEmprunt.cleCredit(x.id)) }
            ForEach(e.charges) { l in LigneLibre(l: l, types: LigneSaisie.charges) { e.wrappedValue.charges.removeAll { $0.id == l.wrappedValue.id } } }
            VStack(alignment: .leading, spacing: 8) {
                ajout("Ajouter une charge", LigneSaisie.charges) { e.wrappedValue.charges.append($0) }
                Text(s.locatif ? "Garde dans les charges le loyer payé pour se loger, s’il continue." : "Ne compte pas le loyer actuel dans les charges, s’il s’arrête avec cet achat.").font(.caption).foregroundStyle(.secondary)
            }
            if enPart { Toggle("Ne compter que ma part des biens", isOn: $s.maPart) }
            if !premier { Button("Retirer cet emprunteur", role: .destructive) { s.emprunteurs.removeAll { $0.id == id } } }
        } header: {
            VStack(alignment: .leading, spacing: 10) {
                if premier { Text("Charges et revenus").font(.title2.bold()).foregroundStyle(Color.primary) }
                Text(s.nom(e.wrappedValue))
            }
        } footer: {
            Text("Montants par mois.\(l.isEmpty ? "" : " Les loyers et crédits de tes biens viennent de l’app : désactive ceux à ne pas compter, par exemple avant une vente.")\(enPart ? " Une banque compte en général le crédit entier, même pris à plusieurs." : "")")
        }
    }
    /// Bandeau teinté qui sépare les revenus des charges.
    private func intertitre(_ nom: String, _ icone: String, _ c: Color) -> some View {
        Label { Text(nom).foregroundStyle(Color.primary) } icon: { Image(systemName: icone).foregroundStyle(c) }
            .font(.subheadline.weight(.semibold)).accessibilityAddTraits(.isHeader)
            .listRowBackground(ZStack { Color(.secondarySystemGroupedBackground); c.opacity(0.12) })
    }
    /// Le type se choisit dès l'ajout.
    private func ajout(_ titre: String, _ types: [String], _ f: @escaping (LigneSaisie) -> Void) -> some View {
        Menu { ForEach(types, id: \.self) { t in Button(t) { f(LigneSaisie(nom: t)) } } } label: { Label(titre, systemImage: "plus") }.buttonStyle(.borderless)
    }
    /// D'où vient le total : chaque crédit du bien, et l'écart avec la fiche pendant un différé.
    private func detail(_ x: BienSimule) -> String {
        x.credits.map { c in
            let differe = c.actuelle < c.comptee ? "\(Fmt.e0(c.actuelle)) aujourd’hui, \(Fmt.e0(c.comptee)) après le différé" : nil
            let t = [x.credits.count > 1 && differe == nil ? Fmt.e0(c.comptee) : nil, differe, c.fin.map { "fin en \(Jour.mois($0))" }].compactMap { $0 }.joined(separator: ", ")
            return x.credits.count > 1 ? "\(c.nom) : \(t)" : t.prefix(1).uppercased() + t.dropFirst()
        }.joined(separator: "\n")
    }
    /// Loyer ou crédit repris d'un bien de l'app, à compter ou non.
    private func suivi(_ nom: String, _ v: Double, _ detail: String?, _ cle: String) -> some View {
        Toggle(isOn: Binding(get: { !s.exclus.contains(cle) }, set: { if $0 { s.exclus.remove(cle) } else { s.exclus.insert(cle) } })) {
            Ligne(nom, Fmt.e0(v), detail: detail).opacity(s.exclus.contains(cle) ? 0.45 : 1)
        }
    }

    private func achat(_ c: Calcul) -> some View {
        let ep = cents(c.epargne())
        return Section {
            ForEach($s.emprunteurs) { $e in
                ChampMontant(s.emprunteurs.count > 1 ? "Apport, \(s.nom(e))" : "Apport", $e.apport)
                if ep > 0, e.id == s.emprunteurs.first?.id {
                    let a = (try? Fmt.montant(e.apport, "")) ?? 0
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Ton épargne : \(Fmt.e0(ep))").foregroundStyle(.secondary)
                            if a > 0 { Text("Ton apport en représente \(Fmt.part(a, ep))").font(.caption).foregroundStyle(a > ep ? Color.orange : .secondary) }
                        }
                        Spacer()
                        Button("Utiliser") { e.apport = Fmt.champ(ep) }.buttonStyle(.borderless).accessibilityLabel("Utiliser mon épargne comme apport")
                    }
                }
            }
            ChampMontant("Frais de notaire", $s.notaire, unite: "%")
        } header: { Text("Achat") }
    }
}

/// Revenu ou charge ajouté : son type, son montant et le bouton pour le retirer, sur une ligne.
private struct LigneLibre: View {
    @Binding var l: LigneSaisie
    var types: [String], supprime: () -> Void
    var body: some View {
        HStack(spacing: 6) {
            Menu {
                Picker("Type", selection: $l.nom) { ForEach(types + (types.contains(l.nom) ? [] : [l.nom]), id: \.self) { Text($0) } }
            } label: {
                HStack(spacing: 4) { Text(l.nom).foregroundStyle(Color.primary).multilineTextAlignment(.leading); Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(.tint) }.contentShape(.rect)
            }.buttonStyle(.borderless).layoutPriority(1).accessibilityLabel("Type, \(l.nom)")
            TextField("Montant, \(l.nom)", text: $l.montant, prompt: Text("0")).keyboardType(.decimalPad).multilineTextAlignment(.trailing).monospacedDigit().frame(minWidth: 70).accessibilityLabel("Montant, \(l.nom)")
            Text("€").foregroundStyle(.secondary).fixedSize()
            Button("Retirer, \(l.nom)", systemImage: "minus.circle.fill", role: .destructive, action: supprime).labelStyle(.iconOnly).buttonStyle(.borderless).foregroundStyle(.red)
        }
    }
}

/// Le calcul du prix du bien, étape par étape, avec les montants saisis.
struct ExplicationPrix: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                switch Result(catching: { try store.calcul.simule(store.simulation) }) {
                case .failure(let e): Text(e.localizedDescription).foregroundStyle(.secondary)
                case .success(let r): etapes(r)
                }
            }
            .navigationTitle("Prix du bien").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Terminé") { dismiss() } } }
        }
    }
    @ViewBuilder private func etapes(_ r: Emprunt) -> some View {
        Section {
            Montant(valeur: r.prix, legende: "Le prix d’achat maximum, hors frais de notaire, en empruntant tout ce que tu peux et en ajoutant l’apport.")
        }
        Section {
            ForEach(r.foyer) { Ligne($0.nom, Fmt.e0($0.revenus)) }
            if r.loyerRetenu > 0 { Ligne("Loyer espéré du projet", Fmt.e0(r.loyerRetenu), detail: "70 % du loyer") }
            total("Revenus retenus", r.revenus)
        } header: { Text("1. Les revenus par mois") } footer: { Text("Les loyers ne comptent qu’à 70 %, pour les mois sans locataire et les charges.") }
        Section {
            Ligne("\(Fmt.champ(r.endettement)) % des revenus", Fmt.e0(cents(r.revenus * r.endettement / 100)), detail: "Le maximum pour tous les crédits et charges")
            Ligne("Charges déjà en place", "− " + Fmt.e0(r.charges))
            total("Mensualité possible", r.mensualite)
        } header: { Text("2. La mensualité") } footer: { if r.mensualite == 0 { Text("Les charges dépassent déjà le maximum : la mensualité est ramenée à 0 €.") } }
        Section {
            Ligne("Total des mensualités", Fmt.e0(cents(r.mensualite * Double(r.mois))), detail: "\(Fmt.e2(r.mensualite)) pendant \(r.mois) mois")
            Ligne("Intérêts et assurance", "− " + Fmt.e0(r.cout), detail: "Taux \(Fmt.champ(r.taux)) %, assurance \(Fmt.champ(r.ass)) % par an")
            total("Montant empruntable", r.capital)
        } header: { Text("3. Le crédit") }
        Section {
            Ligne("Montant empruntable", Fmt.e0(r.capital)); Ligne("Apport", "+ " + Fmt.e0(r.apport))
            total("Budget total", cents(r.capital + r.apport))
        } header: { Text("4. Le budget") }
        Section {
            Ligne("Budget total", Fmt.e0(cents(r.capital + r.apport))); Ligne("Frais de notaire", "− " + Fmt.e0(r.frais), detail: "\(Fmt.champ(r.notaire)) % du prix du bien")
            total("Prix du bien", r.prix)
        } header: { Text("5. Le prix du bien") } footer: { Text("Budget ÷ \(Fmt.champ(1 + r.notaire / 100)) = prix, car les frais se calculent sur le prix et non sur le budget.\n\nNe sont pas compris : travaux, frais de dossier, garantie du prêt, et frais d’agence s’ils ne sont pas dans le prix affiché.") }
    }
    private func total(_ nom: String, _ v: Double) -> some View {
        HStack { Text("= " + nom); Spacer(minLength: 8); Text(Fmt.e0(v)).monospacedDigit() }.fontWeight(.semibold).foregroundStyle(.tint).padding(.vertical, 4).accessibilityElement(children: .combine)
    }
}
