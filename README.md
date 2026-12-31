# Pilote

Application iOS de gestion pour artisans et petites entreprises du bâtiment :
chantiers et lots, devis, factures, paiements, stock, assistantes relances,
et un onglet **Pilotage** (rentabilité par chantier, montant « je peux me
verser », tickets de dépenses, heures, avenants signés, vérification avant
envoi, devis et analyse photo assistés par IA).

## Contenu du dépôt

- `ios-pilote/` — app Swift / SwiftUI + SwiftData (iOS 18), code complet.
- `web/` — site Vitrine/légal de Pilote (Vite + React + TypeScript).
- `web-pilote-api/` — petite API Cloudflare Worker qui relaie les appels IA
  vers Google Gemini. La clé API reste côté serveur, dans la variable
  d'environnement secrète `GEMINI_API_KEY` : ne jamais la committer.
- `metadata/`, `docs/` — textes des fiches stores et documentation.

Export GitHub réalisé le 31 décembre 2026 depuis le projet Rork d'origine.

## Volontairement exclu de cet export GitHub

- les fichiers `.env` et tout secret (clé Gemini, clés Rork) ;
- l'historique interne de l'outil de développement (`.rork/`) ;
- les captures d'écran des stores (`screenshots/`, ~51 Mo de PNG) ;
- les `bun.lock` (régénérables avec `bun install`) ;
- 4 fichiers binaires inaptes à cet envoi texte : l'icône de l'app iOS,
  le favicon et l'icône du site web, et le guide PDF (`docs/pilote-guide.pdf`).
  Ils sont présents dans le projet d'origine et régénérables.

## Compilation

- iOS : ouvrir `ios-pilote/Pilote.xcodeproj` dans Xcode (iOS 18+).
- Web : `cd web && bun install && bun run dev`.
- API IA : `cd web-pilote-api && bun install`, définir `GEMINI_API_KEY`
  dans l'environnement du Worker.
