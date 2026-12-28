import SwiftUI
import LocalAuthentication

@main struct MesInvestissementsApp: App {
    @State private var store: Store
    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-vide") { _store = State(initialValue: Store(demo: Donnees())); return }
        if ProcessInfo.processInfo.arguments.contains("-demo") { _store = State(initialValue: Store(demo: .exemple)); return }
        #endif
        _store = State(initialValue: Store())
    }
    var body: some Scene {
        WindowGroup { RootView().environment(store).environment(\.locale, Jour.fr).tint(.accentVert) }
    }
}

/// Formulaire ouvert par-dessus l'écran.
enum Feuille: Identifiable, Hashable {
    case maj(String?), mouvement(String?, String?), valorisation(String, String), support(String?)
    case soldes(String?), banque(String?), compte(String?, banque: String?), solde(String, String)
    case bien(String?), estimation(String, String?), remboursement(String, String?), credit(bien: String, String?)
    case prixDuBien
    case reglages
    var id: Self { self }
}
@MainActor @Observable final class Navigation { var feuille: Feuille?; var onglet = 0 }

struct RootView: View {
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase
    @AppStorage("verrou") private var verrou = false
    @State private var nav = Navigation()
    @State private var ouvert = false
    @State private var enCours = false
    /// Une seule demande automatique par ouverture : annuler Face ID ne le relance pas en boucle.
    @State private var aDemander = true
    @AppStorage("premiere") private var premiere = 0.0

    var body: some View {
        @Bindable var nav = nav
        @Bindable var store = store
        TabView(selection: $nav.onglet) {
            Tab("Placements", systemImage: "chart.line.uptrend.xyaxis", value: 0) { NavigationStack { Investissements() } }
            Tab("Épargne", systemImage: "banknote", value: 1) { NavigationStack { Epargne() } }
            Tab("Immobilier", systemImage: "house", value: 2) { NavigationStack { Immobilier() } }
            Tab("Patrimoine", systemImage: "chart.pie", value: 3) { NavigationStack { PatrimoineVue() } }
        }
        .overlay(alignment: .bottom) { Toast().padding(.bottom, 64) }
        .sheet(item: $nav.feuille) { f in FormulaireVue(feuille: f).environment(nav).overlay { if voile { Voile(action: deblocage) } } }
        #if DEBUG
        .overlay {
            if let e = UserDefaults.standard.string(forKey: "ecran") {
                NavigationStack { switch e { case "historique": Historique(sel: nil); case "bien": BienVue(id: "i"); case "studio": BienVue(id: "s"); case "emprunt": CapaciteEmprunt(store.simulation); default: Explication(sel: nil) } }
            }
        }
        #endif
        .environment(nav)
        #if DEBUG
        .task {
            // Arguments de test : -onglet 2 -feuille mouvement
            let u = UserDefaults.standard; nav.onglet = u.integer(forKey: "onglet")
            let x = store.donnees
            nav.feuille = switch u.string(forKey: "feuille") {
            case "maj": .maj(nil)
            case "mouvement": .mouvement("cro", "b")
            case "support": .support(nil)
            case "soldes": .soldes(nil)
            case "bien": .bien(x.biens.first?.id)
            case "prix": .prixDuBien
            case "reglages": .reglages
            default: nil
            }
        }
        #endif
        .alert("Attention", isPresented: Binding(get: { store.erreur != nil }, set: { if !$0 { store.erreur = nil } })) { Button("OK") {} } message: { Text(store.erreur ?? "") }
        .overlay { if voile { Voile(action: deblocage) } }
        .onChange(of: phase, initial: true) {
            if phase == .background { ouvert = false; aDemander = true }
            if phase == .active, aDemander { aDemander = false; Task { await deverrouille() } }
        }
        .onChange(of: verrou) { if verrou { ouvert = true } }
        .onChange(of: store.donnees) { if premiere == 0 { premiere = Date().timeIntervalSince1970 } }
    }
    /// Cache les montants tant que l'app est verrouillée, et dans le sélecteur d'apps.
    private var voile: Bool { verrou && (!ouvert || phase != .active && !enCours) }

    private var deblocage: (() -> Void)? { verrou && !ouvert ? { Task { await deverrouille() } } : nil }

    private func deverrouille() async {
        guard verrou, !ouvert, !enCours else { return }
        enCours = true; defer { enCours = false }
        ouvert = await Verrou.demande("Ouvrir tes investissements")
    }
}
enum Verrou {
    /// Face ID, avec le code de l'iPhone en secours.
    static func demande(_ raison: String) async -> Bool {
        (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: raison)) ?? false
    }
    static var possible: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }
}
private struct Voile: View {
    var action: (() -> Void)?
    var body: some View {
        ZStack {
            Rectangle().fill(.background).ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "lock.fill").font(.largeTitle).foregroundStyle(.secondary).accessibilityHidden(true)
                if let action { Button("Déverrouiller", action: action).buttonStyle(.borderedProminent).tint(.bouton) }
            }
        }
    }
}
private struct Toast: View {
    @Environment(Store.self) private var store
    var body: some View {
        ZStack {
            if let m = store.message {
                HStack(spacing: 14) {
                    Text(m.texte).lineLimit(2)
                    if m.avant != nil { Button("Annuler") { store.annule() }.fontWeight(.semibold) }
                }
                .font(.subheadline).padding(.horizontal, 18).padding(.vertical, 12).glassEffect(.regular.interactive(), in: .capsule).padding(.horizontal)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: m.id) {
                    try? await Task.sleep(for: .seconds(m.avant == nil ? 3 : 8))
                    if !Task.isCancelled, store.message?.id == m.id { store.message = nil }
                }
            }
        }.animation(.snappy, value: store.message)
    }
}
