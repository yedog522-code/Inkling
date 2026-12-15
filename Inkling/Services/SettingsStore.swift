import Foundation

enum NotificationFrequency: String, CaseIterable, Identifiable {
    case daily
    case weekdays

    var id: String { rawValue }

    var title: String {
        switch self {
        case .daily:
            return "每天"
        case .weekdays:
            return "仅工作日"
        }
    }
}

struct AgentRequestSettings: Equatable, Sendable {
    var endpointURL: String
    var model: String
    var apiKey: String
}

@MainActor
@Observable
final class SettingsStore {
    static let shared = SettingsStore()

    var endpointURL: String {
        didSet { defaults.set(endpointURL, forKey: SettingsKeys.endpointURL) }
    }

    var model: String {
        didSet { defaults.set(model, forKey: SettingsKeys.model) }
    }

    var notificationsEnabled: Bool {
        didSet { defaults.set(notificationsEnabled, forKey: SettingsKeys.notificationsEnabled) }
    }

    var frequency: NotificationFrequency {
        didSet { defaults.set(frequency.rawValue, forKey: SettingsKeys.notificationFrequency) }
    }

    var notificationHour: Int {
        didSet { defaults.set(notificationHour, forKey: SettingsKeys.notificationHour) }
    }

    var notificationMinute: Int {
        didSet { defaults.set(notificationMinute, forKey: SettingsKeys.notificationMinute) }
    }

    var voiceInputEnabled: Bool {
        didSet { defaults.set(voiceInputEnabled, forKey: SettingsKeys.voiceInputEnabled) }
    }

    var apiKey: String {
        didSet { persistAPIKey() }
    }

    private(set) var apiKeySaved = true

    var notificationTime: Date {
        get {
            var components = Calendar.current.dateComponents([.year, .month, .day], from: .now)
            components.hour = notificationHour
            components.minute = notificationMinute
            return Calendar.current.date(from: components) ?? .now
        }
        set {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            notificationHour = parts.hour ?? 21
            notificationMinute = parts.minute ?? 0
        }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, loadKeychain: Bool = true) {
        self.defaults = defaults
        defaults.register(defaults: [
            SettingsKeys.model: "gpt-4o-mini",
            SettingsKeys.voiceInputEnabled: true,
            SettingsKeys.notificationsEnabled: true,
            SettingsKeys.notificationFrequency: NotificationFrequency.daily.rawValue,
            SettingsKeys.notificationHour: 21,
            SettingsKeys.notificationMinute: 0,
        ])
        endpointURL = defaults.string(forKey: SettingsKeys.endpointURL) ?? ""
        model = defaults.string(forKey: SettingsKeys.model) ?? "gpt-4o-mini"
        notificationsEnabled = defaults.bool(forKey: SettingsKeys.notificationsEnabled)
        frequency = NotificationFrequency(rawValue: defaults.string(forKey: SettingsKeys.notificationFrequency) ?? "") ?? .daily
        notificationHour = defaults.integer(forKey: SettingsKeys.notificationHour)
        notificationMinute = defaults.integer(forKey: SettingsKeys.notificationMinute)
        voiceInputEnabled = defaults.bool(forKey: SettingsKeys.voiceInputEnabled)
        apiKey = loadKeychain ? (KeychainStore.load() ?? "") : ""
        apiKeySaved = true
    }

    func snapshot() -> AgentRequestSettings {
        AgentRequestSettings(endpointURL: endpointURL, model: model, apiKey: apiKey)
    }

    private func persistAPIKey() {
        if apiKey.isEmpty {
            KeychainStore.delete()
            apiKeySaved = true
            return
        }
        apiKeySaved = KeychainStore.save(apiKey)
    }
}
