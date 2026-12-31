import Foundation
import UIKit

// MARK: - Consent

/// Shared guard for every AI transmission. No personal data (site photos,
/// client names, project descriptions) may leave the device before an explicit
/// choice, and withdrawal must be immediate and effective.
nonisolated enum AIConsent {
    private static let key = "ai.consent.personal-data.v1"

    /// nil = not asked yet.
    static var state: Bool? {
        get { UserDefaults.standard.object(forKey: key) as? Bool }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    static var isGranted: Bool { state == true }
}

// MARK: - Errors

nonisolated enum AIServiceError: LocalizedError, Sendable {
    case consentNotGranted
    case notConfigured
    case badResponse(String)

    var errorDescription: String? {
        switch self {
        case .consentNotGranted:
            "L'envoi de données à l'IA n'a pas été autorisé. Réactivez-le dans Plus › IA & confidentialité."
        case .notConfigured:
            "Le service IA n'est pas disponible sur cette installation."
        case .badResponse(let detail):
            "Réponse IA inattendue. \(detail)"
        }
    }
}

// MARK: - Analysis payloads

nonisolated struct SitePhotoAnalysis: Equatable, Sendable {
    var estimatedProgress: Int
    var riskLevel: AIRiskLevel
    var watchPoints: [String]
    var nextStep: String
}

nonisolated struct QuoteDraftLine: Equatable, Sendable, Identifiable {
    var id = UUID()
    var itemDescription: String
    var quantity: Decimal
    var unit: String
    var unitPriceHT: Decimal
    var vatRate: Decimal
}

// MARK: - Service

/// Thin client over the Rork AI proxy (chat completions with model fallbacks).
/// Every entry point that carries user content first checks `AIConsent`.
enum AIService {
    /// Pilote's own server holds the Gemini key; the app never sees it.
    private static let endpoint = "https://pilote-api.rork.app/ai/chat"

    // MARK: Chat core

    private static func complete(messages: [[String: Any]], maxTokens: Int) async throws -> String {
        guard AIConsent.isGranted else { throw AIServiceError.consentNotGranted }

        var request = URLRequest(url: URL(string: endpoint)!)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "messages": messages,
            "max_tokens": maxTokens,
            "temperature": 0.2,
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let detail = String(data: data, encoding: .utf8) ?? ""
            throw AIServiceError.badResponse("Code \((response as? HTTPURLResponse)?.statusCode ?? -1). \(detail.prefix(180))")
        }

        guard
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let choices = object["choices"] as? [[String: Any]],
            let message = choices.first?["message"] as? [String: Any],
            let content = message["content"] as? String, !content.isEmpty
        else {
            throw AIServiceError.badResponse("Structure de réponse incomplète.")
        }
        return content
    }

    // MARK: Site photo analysis

    /// Analyzes a site photo and returns an advisory progress estimate.
    /// The photo leaves the device only after explicit consent.
    static func analyzeSitePhoto(jpegData: Data, lotNames: [String], knownProgress: Int) async throws -> SitePhotoAnalysis {
        var scaled = jpegData
        if let image = UIImage(data: jpegData) {
            scaled = image.jpegData(compressionQuality: 0.55) ?? jpegData
        }
        let base64 = scaled.base64EncodedString()
        let lots = lotNames.isEmpty ? "(aucun lot déclaré)" : lotNames.joined(separator: ", ")

        let prompt = """
        Tu es un conducteur de travaux expérimenté. On te donne une photo de chantier, la liste des lots \
        et l'avancement déclaré par l'utilisateur. Réponds UNIQUEMENT avec un objet JSON valide, sans texte autour :
        {"estimatedProgress": <entier 0-100, avancement global estimé du chantier>,
         "risk": "<low|watch|high>",
         "watchPoints": ["point concret à surveiller", ...],
         "nextStep": "prochaine étape recommandée en une phrase"}
        Lots déclarés : \(lots).
        Avancement déclaré par l'utilisateur : \(knownProgress)%.
        Réponds en français, observations concrètes et prudentes. Ne prétends jamais voir ce qu'une photo ne montre pas.
        """

        let content = try await complete(
            messages: [[
                "role": "user",
                "content": [
                    ["type": "text", "text": prompt],
                    ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(base64)"]],
                ],
            ]],
            maxTokens: 700
        )
        return try decodeJSON(SitePhotoAnalysis.self, from: content, renaming: { raw in
            let watch = raw["watchPoints"] as? [String] ?? []
            return SitePhotoAnalysis(
                estimatedProgress: max(0, min(100, raw["estimatedProgress"] as? Int ?? knownProgress)),
                riskLevel: AIRiskLevel(rawValue: raw["risk"] as? String ?? "") ?? .watch,
                watchPoints: watch.prefix(4).map { String($0) },
                nextStep: raw["nextStep"] as? String ?? ""
            )
        })
    }

    // MARK: Quote drafting

    /// Turns a natural-language work description into invoice-ready lines.
    static func generateQuoteLines(request: String, defaultVATRate: Decimal) async throws -> [QuoteDraftLine] {
        let prompt = """
        Tu es un métreur BTP français. À partir de la demande client suivante, produis les lignes d'un devis \
        (fournitures et main d'œuvre, prix de marché raisonnables en euros HT).
        Demande : « \(request.prefix(900)) »
        Réponds UNIQUEMENT avec un tableau JSON valide, sans texte autour :
        [{"description": "...", "quantity": <nombre>, "unit": "u|m²|ml|forfait|...", "unitPriceHT": <nombre>, "vatRate": <taux TVA français applicable, ex 20, 10, 5.5>}]
        Entre 2 et 8 lignes, descriptions professionnelles en français. Taux de TVA par défaut si incertain : \(defaultVATRate).
        """
        let content = try await complete(messages: [["role": "user", "content": prompt]], maxTokens: 900)
        return try decodeArray(from: content) { array in
            array.compactMap { raw -> QuoteDraftLine? in
                guard let raw = raw as? [String: Any],
                      let description = raw["description"] as? String, !description.isEmpty
                else { return nil }
                return QuoteDraftLine(
                    itemDescription: String(description.prefix(120)),
                    quantity: Decimal((raw["quantity"] as? NSNumber)?.doubleValue ?? 1),
                    unit: raw["unit"] as? String ?? "forfait",
                    unitPriceHT: Decimal((raw["unitPriceHT"] as? NSNumber)?.doubleValue ?? 0),
                    vatRate: Decimal((raw["vatRate"] as? NSNumber)?.doubleValue ?? defaultVATRate.doubleValue)
                )
            }
        }
    }

    // MARK: JSON extraction

    private static func decodeJSON<T>(_ type: T.Type, from text: String, renaming transform: ([String: Any]) -> T) throws -> T {
        guard let object = extractJSONObject(from: text) else {
            throw AIServiceError.badResponse("Le modèle n'a pas renvoyé de JSON exploitable.")
        }
        return transform(object)
    }

    private static func decodeArray<T>(from text: String, transform: ([Any]) throws -> [T]) throws -> [T] {
        guard let array = extractJSONArray(from: text) else {
            throw AIServiceError.badResponse("Le modèle n'a pas renvoyé de lignes exploitables.")
        }
        let lines = try transform(array)
        guard !lines.isEmpty else { throw AIServiceError.badResponse("Aucune ligne générée.") }
        return lines
    }

    private static func extractJSONObject(from text: String) -> [String: Any]? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        for candidate in [trimmed, trimmed.stripJSONFences()] {
            if let data = candidate.data(using: .utf8),
               let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                return object
            }
        }
        // Fall back to the first {…} block.
        if let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end {
            let slice = String(text[start...end])
            if let data = slice.data(using: .utf8),
               let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                return object
            }
        }
        return nil
    }

    private static func extractJSONArray(from text: String) -> [Any]? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        for candidate in [trimmed, trimmed.stripJSONFences()] {
            if let data = candidate.data(using: .utf8),
               let array = try? JSONSerialization.jsonObject(with: data) as? [Any] {
                return array
            }
        }
        if let start = text.firstIndex(of: "["), let end = text.lastIndex(of: "]"), start < end {
            let slice = String(text[start...end])
            if let data = slice.data(using: .utf8),
               let array = try? JSONSerialization.jsonObject(with: data) as? [Any] {
                return array
            }
        }
        return nil
    }
}

private extension String {
    func stripJSONFences() -> String {
        var value = self
        if value.hasPrefix("```") {
            value = String(value.drop(while: { $0 != "\n" }).dropFirst())
            if let fenceRange = value.range(of: "```") {
                value = String(value[..<fenceRange.lowerBound])
            }
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
