import Foundation

/// Хранит адрес сервера Sonora. Принимаются только https-адреса (требование App Transport Security).
final class ServerStore: ObservableObject {
    @Published var url: URL?
    private let key = "serverURL"

    init() {
        if let s = UserDefaults.standard.string(forKey: key) { url = URL(string: s) }
    }

    static func normalize(_ raw: String) -> URL? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return nil }
        if !s.contains("://") { s = "https://" + s }
        guard let u = URL(string: s), u.scheme == "https", let host = u.host, host.contains(".") else { return nil }
        return u
    }

    func save(_ u: URL) {
        UserDefaults.standard.set(u.absoluteString, forKey: key)
        url = u
    }

    func reset() {
        UserDefaults.standard.removeObject(forKey: key)
        url = nil
    }
}
