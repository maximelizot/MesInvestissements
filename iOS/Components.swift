import SwiftUI

struct Carte<C: View>: View {
    var titre: String?
    @ViewBuilder var contenu: C
    init(_ titre: String? = nil, @ViewBuilder contenu: () -> C) { self.titre = titre; self.contenu = contenu() }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let titre { Text(titre).font(.headline).accessibilityAddTraits(.isHeader) }
            contenu
        }.frame(maxWidth: .infinity, alignment: .leading).padding(16).background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }
}
/// Écran défilant commun aux quatre onglets.
struct Page<C: View>: View {
    var titre: String
    @ViewBuilder var contenu: C
    @Environment(Navigation.self) private var nav
    var body: some View {
        ScrollView { VStack(spacing: 14) { contenu }.padding(.horizontal).padding(.bottom, 24) }
            #if DEBUG
            .defaultScrollAnchor(ProcessInfo.processInfo.arguments.contains("-bas") ? .bottom : .top)
            #endif
            .background(Color(.systemGroupedBackground)).navigationTitle(titre)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Réglages", systemImage: "gearshape") { nav.feuille = .reglages } } }
    }
}
struct Montant: View {
    var valeur: Double
    var legende: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Fmt.e0(valeur)).font(.system(size: 52, weight: .semibold, design: .rounded)).minimumScaleFactor(0.5).lineLimit(1).contentTransition(.numericText())
            Text(legende).font(.subheadline).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}
struct Chiffre: Identifiable {
    var nom: String, valeur: String, couleur: Color = .primary
    /// Ouvre une explication : le montant porte alors un « i ».
    var explique: (() -> Void)?
    var id: String { nom }
}
struct Chiffres: View {
    var l: [Chiffre]
    /// Suit la taille du texte : moins de colonnes plutôt que des montants coupés.
    @ScaledMetric private var largeur = 96.0
    init(l: [Chiffre]) { self.l = l }
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: min(largeur, 280)), alignment: .topLeading)], alignment: .leading, spacing: 14) {
            ForEach(l) { c in
                if let f = c.explique { Button(action: f) { contenu(c) }.buttonStyle(.borderless).accessibilityHint("Explique le calcul") } else { contenu(c) }
            }
        }
    }
    private func contenu(_ c: Chiffre) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(c.nom).font(.caption).foregroundStyle(Color.secondary).multilineTextAlignment(.leading)
            HStack(spacing: 4) {
                Text(c.valeur).font(.headline).monospacedDigit().foregroundStyle(c.couleur).lineLimit(1).minimumScaleFactor(0.7)
                if c.explique != nil { Image(systemName: "info.circle").font(.subheadline).foregroundStyle(.tint).accessibilityHidden(true) }
            }
        }.contentShape(.rect).accessibilityElement(children: .combine)
    }
}
struct Ligne<T: View>: View {
    var nom: String, detail: String?, valeur: String
    @ViewBuilder var avant: T
    init(_ nom: String, _ valeur: String, detail: String? = nil, @ViewBuilder avant: () -> T = { EmptyView() }) { self.nom = nom; self.valeur = valeur; self.detail = detail; self.avant = avant() }
    var body: some View {
        HStack(spacing: 10) {
            avant
            VStack(alignment: .leading, spacing: 1) {
                Text(nom).foregroundStyle(Color.primary).multilineTextAlignment(.leading)
                if let detail, !detail.isEmpty { Text(detail).font(.caption).foregroundStyle(Color.secondary).multilineTextAlignment(.leading) }
            }
            Spacer(minLength: 8)
            Text(valeur).monospacedDigit().fontWeight(.medium).foregroundStyle(Color.primary).lineLimit(1)
        }.padding(.vertical, 4).contentShape(.rect).accessibilityElement(children: .combine)
    }
}
struct Pastille: View { var c: Int; var body: some View { Circle().fill(Color.serie(c)).frame(width: 11, height: 11).accessibilityHidden(true) } }
struct Puce: View {
    var titre: String, choisi: Bool, action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(titre).font(.subheadline.weight(.medium)).lineLimit(1).padding(.horizontal, 14).padding(.vertical, 9)
                .foregroundStyle(choisi ? Color(.systemBackground) : .primary).background(choisi ? Color.primary : Color(.tertiarySystemFill), in: .capsule)
        }.buttonStyle(.plain).accessibilityAddTraits(choisi ? .isSelected : [])
    }
}
struct Vide: View {
    var titre: String, texte: String, icone: String, bouton: String, action: () -> Void
    var body: some View {
        ContentUnavailableView { Label(titre, systemImage: icone) } description: { Text(texte) } actions: { Button(bouton, action: action).buttonStyle(.borderedProminent).tint(.bouton) }
            .padding(.top, 40)
    }
}
/// Rappel de sauvegarde : les données ne sont que sur cet iPhone.
struct RappelSauvegarde: View {
    @AppStorage("sauvegarde") private var derniere = 0.0
    @AppStorage("premiere") private var premiere = 0.0
    @Environment(Navigation.self) private var nav
    var body: some View {
        if premiere > 0, Date().timeIntervalSince1970 - max(derniere, premiere) > 30 * 86400 {
            Button { nav.feuille = .reglages } label: {
                Label("Pense à sauvegarder : tes données ne sont que sur cet iPhone.", systemImage: "externaldrive.badge.exclamationmark").font(.subheadline).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(14).background(Color.orange.opacity(0.15), in: .rect(cornerRadius: 16))
            }.buttonStyle(.plain)
        }
    }
}
