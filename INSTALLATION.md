# Installer Mes investissements sur iPhone

App SwiftUI, sans compte ni serveur : les données restent sur l'iPhone. Les menus de Xcode sont donnés en anglais.

> **Avec un compte Apple gratuit, l'app cesse de s'ouvrir au bout de 7 jours.** Il faut la réinstaller **par-dessus**, sans jamais la supprimer : supprimer l'app efface ses données.

## Première installation

1. Ouvrir `MesInvestissements.xcodeproj` dans Xcode.
2. Icône bleue **MesInvestissements** > **Signing & Capabilities** : cocher **Automatically manage signing** et vérifier **Team**.
3. Brancher l'iPhone et le déverrouiller (iOS 26.1 ou plus récent, Developer Mode activé).
4. En haut, choisir le schéma **MesInvestissements**, puis l'iPhone, et cliquer sur **▶**.
5. Si l'iPhone affiche **Untrusted Developer** : **Settings > General > VPN & Device Management**, toucher le compte, puis **Trust**.

## Importer les données du site

1. Sur le site : profil > **Exporter**. Enregistrer le fichier dans iCloud Drive.
2. Dans l'app : roue dentée > **Importer une sauvegarde**, puis choisir le fichier.

## Sauvegarder et changer de téléphone

1. Ancien iPhone : roue dentée > **Sauvegarder dans un fichier**, dans iCloud Drive. L'app le rappelle après 30 jours.
2. Nouvel iPhone : installer l'app, puis **Importer une sauvegarde**.

La saisie de l'écran **Capacité d'emprunt** reste sur l'iPhone et n'est pas dans la sauvegarde.

Le fichier contient tous les montants en clair : ne pas le partager.

## Organisation du code

| Dossier | Contenu |
|---|---|
| `Shared/` | Données, calculs, formats, stockage. Sans écran : réutilisable par un widget |
| `iOS/` | Écrans, graphiques, formulaires |
| `Tests/`, `TestsUI/` | Tests des calculs et parcours à l'écran |

Pour un widget, il faudra une cible **Widget Extension** et un **App Group**, puis déplacer le fichier de `Store.fichier` dans ce conteneur partagé.

Arguments de lancement en Debug : `-demo` (données inventées), `-vide` (app vide). Ils ne touchent pas aux vraies données.
