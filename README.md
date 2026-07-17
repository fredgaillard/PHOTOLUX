# Lux — posemètre & école d'exposition (SwiftUI)

App iOS native (SwiftUI) qui reprend la version web : mesure de lumière, relation
ouverture ↔ vitesse avec l'analogie du robinet, et ouverture ↔ profondeur de champ
avec scène de côté et objectif gravé.

## Ouvrir dans Xcode

**Xcode 16 ou plus récent** (le projet utilise un « dossier synchronisé ») :

1. Ouvre `Lux.xcodeproj`.
2. Le dossier `Lux/` est synchronisé : tous les fichiers `.swift` et `Assets.xcassets`
   sont inclus automatiquement, rien à glisser.
3. Sélectionne un simulateur iPhone (iOS 17+) et lance (⌘R).

### Si tu es sur un Xcode plus ancien (ou en cas de souci d'ouverture)

Crée un nouveau projet et ajoute les sources à la main :

1. Xcode → File → New → Project → **iOS App**.
2. Interface **SwiftUI**, langage **Swift**, nom du produit **Lux**.
3. Supprime le `ContentView.swift` et le `LuxApp.swift` générés.
4. Glisse dans le navigateur de projet tout le contenu du dossier `Lux/Lux/`
   (les fichiers `.swift` et `Assets.xcassets`), en cochant « Copy items if needed ».
5. Deployment target : **iOS 17.0**. Lance (⌘R).

## Structure

- `LuxApp.swift` — point d'entrée.
- `ContentView.swift` — en-tête + sélecteur d'onglets.
- `MeterView.swift` — onglet Mesure (curseur bougie→plein soleil, ISO, échelle ouverture/vitesse).
- `ApertureShutterView.swift` — onglet Ouverture & Vitesse.
- `TapView.swift` — analogie du robinet (débit, réceptacle, versement animé).
- `ApertureDepthView.swift` — onglet Ouverture & Profondeur.
- `DepthSceneView.swift` — scène de côté (appareil · barrière · sujet · arbre) avec flou réel.
- `LensView.swift` — objectif gravé (bague diaphragme, échelle de profondeur, bague de distance).
- `IrisView.swift` — diaphragme à lames (Canvas).
- `Exposure.swift` — physique (EV, réciprocité, profondeur de champ).
- `Theme.swift` — couleurs, polices, composants (Card, Chip, StatRow, Tip).

## Notes

- Le calcul de profondeur de champ suppose un capteur **plein format** (cercle de
  confusion 0,029 mm), comme la version web.
- Les dessins (iris, objectif, scène, robinet) utilisent `Canvas` / `TimelineView`,
  sans dépendances externes.
- L'app force le mode sombre et respecte « Réduire les animations » (le versement
  du robinet devient instantané).
- Pense à définir ton **Team** de signature (onglet Signing & Capabilities) pour
  lancer sur un appareil réel ; le simulateur ne le demande pas.
