import Foundation

enum AppConfig {
    static let defaultAPIBaseURL = "https://ssll.id-giti.com/api/v1"
    private static let serverURLKey = "loewix_api_base_url"

    static var apiBaseURL: String {
        get {
            let stored = UserDefaults.standard.string(forKey: serverURLKey)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return stored.isEmpty ? defaultAPIBaseURL : stored.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        set {
            let cleaned = newValue
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if cleaned.isEmpty {
                UserDefaults.standard.removeObject(forKey: serverURLKey)
            } else {
                UserDefaults.standard.set(cleaned, forKey: serverURLKey)
            }
        }
    }
}
