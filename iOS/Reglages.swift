import SwiftUI
import UniformTypeIdentifiers

struct FichierTexte: FileDocument {
    static let readableContentTypes: [UTType] = [.json, .commaSeparatedText]
    var data: Data
    init(_ d: Data) { data = d }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct Reglages: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("verrou") private var verrou = false
    @AppStorage("sauvegarde") private var derniere = 0.0
    @State private var export: FichierTexte?
    @State private var csv = false
    @State private var importer = false
    @State private var erreur: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Verrouiller l’app", isOn: Binding(get: { verrou }, set: { v in Task { await change(v) } }))
                } footer: { Text("Face ID, ou le code de l’iPhone, sera demandé à chaque ouverture. Les montants sont aussi cachés dans le sélecteur d’apps.") }
                Section {
                    Button("Sauvegarder dans un fichier", systemImage: "square.and.arrow.up") { exporte(false) }.disabled(store.donnees.vide)
                    Button("Importer une sauvegarde", systemImage: "square.and.arrow.down") { importer = true }
                    LabeledContent("Dernière sauvegarde", value: derniere > 0 ? Jour.long(Jour.texte(Date(timeIntervalSince1970: derniere))) : "Jamais")
                } header: { Text("Sauvegarde") } footer: {
                    Text("Tes données sont uniquement sur cet iPhone. Supprimer l’app les efface. Enregistre un fichier dans iCloud Drive pour les retrouver sur un nouveau téléphone. Le fichier n’est pas chiffré par l’app : ne le partage pas.\n\nL’import accepte aussi l’export du site. Il remplace les éléments identiques et garde les autres.")
                }
                Section { Button("Exporter les investissements en CSV", systemImage: "tablecells") { exporte(true) }.disabled(store.donnees.supports.isEmpty) }
            }
            .navigationTitle("Réglages").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Terminé") { dismiss() } } }
            .fileExporter(isPresented: Binding(get: { export != nil }, set: { if !$0 { export = nil } }), document: export, contentType: csv ? .commaSeparatedText : .json, defaultFilename: "\(csv ? "investissements" : "patrimoine")-\(Jour.aujourdhui)") { r in
                switch r {
                case .success: if !csv { derniere = Date().timeIntervalSince1970 }
                case .failure(let e): erreur = e.localizedDescription
                }
            }
            .alert("Attention", isPresented: Binding(get: { erreur != nil }, set: { if !$0 { erreur = nil } })) { Button("OK") {} } message: { Text(erreur ?? "") }
        }
        .fileImporter(isPresented: $importer, allowedContentTypes: [.json]) { r in
            do {
                let u = try r.get(), acces = u.startAccessingSecurityScopedResource(); defer { if acces { u.stopAccessingSecurityScopedResource() } }
                try store.importe(Data(contentsOf: u)); dismiss()
            } catch { erreur = error.localizedDescription }
        }
    }
    private func exporte(_ enCSV: Bool) {
        do { csv = enCSV; export = FichierTexte(enCSV ? Data(store.csv().utf8) : try Store.ecris(store.donnees)) } catch { erreur = error.localizedDescription }
    }
    private func change(_ v: Bool) async {
        guard Verrou.possible else { erreur = "Active d’abord un code sur ton iPhone."; return }
        if await Verrou.demande(v ? "Activer le verrouillage" : "Désactiver le verrouillage") { verrou = v }
    }
}
