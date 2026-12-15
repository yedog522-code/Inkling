import SwiftUI
import UIKit
import UserNotifications

struct SettingsView: View {
    @Environment(SettingsStore.self) private var settings
    @State private var permissionMessage: String?

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                TextField("https://api.openai.com/v1", text: $settings.endpointURL)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .listRowBackground(Ink.card)
                SecureField("API Key", text: $settings.apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .listRowBackground(Ink.card)
                TextField("模型，例如 gpt-4o-mini", text: $settings.model)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .listRowBackground(Ink.card)
            } header: {
                Text("接口")
                    .font(.caption)
                    .foregroundStyle(Ink.inkSoft)
                    .textCase(nil)
            } footer: {
                Text("用你自己的接口来整理这些话。地址写成 https://api.openai.com/v1 即可。密钥只留在这台手机的钥匙串里。")
            }

            if !settings.apiKeySaved {
                Section {
                    Text("密钥没有放进钥匙串，请再写一次。")
                        .foregroundStyle(Ink.warn)
                        .listRowBackground(Ink.card)
                }
            }

            Section {
                Toggle("通知", isOn: notificationToggle)
                    .listRowBackground(Ink.card)
                Picker("频率", selection: $settings.frequency) {
                    ForEach(NotificationFrequency.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .listRowBackground(Ink.card)
                DatePicker("时间", selection: notificationTime, displayedComponents: .hourAndMinute)
                    .listRowBackground(Ink.card)
            } header: {
                Text("通知")
                    .font(.caption)
                    .foregroundStyle(Ink.inkSoft)
                    .textCase(nil)
            } footer: {
                Text("默认每天晚上九点。这一天还没写下东西时，不会提醒。通知由这台手机发出。")
            }

            Section {
                Toggle("语音输入", isOn: $settings.voiceInputEnabled)
                    .listRowBackground(Ink.card)
            } header: {
                Text("语音")
                    .font(.caption)
                    .foregroundStyle(Ink.inkSoft)
                    .textCase(nil)
            } footer: {
                Text("关上之后，按住输入区不会再录音。")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Ink.paper)
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(Ink.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .tint(Ink.accent)
        .onChange(of: settings.notificationsEnabled) { _, _ in
            refreshNotifications()
        }
        .onChange(of: settings.frequency) { _, _ in
            refreshNotifications()
        }
        .onChange(of: settings.notificationHour) { _, _ in
            refreshNotifications()
        }
        .onChange(of: settings.notificationMinute) { _, _ in
            refreshNotifications()
        }
        .alert("需要通知权限", isPresented: permissionAlertPresented) {
            Button("前往系统设置") {
                openSystemSettings()
            }
            Button("好", role: .cancel) {}
        } message: {
            Text(permissionMessage ?? "请在系统设置中允许闪念发送通知。")
        }
    }

    private var notificationToggle: Binding<Bool> {
        Binding(
            get: { settings.notificationsEnabled },
            set: { enabled in
                if enabled {
                    Task { await enableNotifications() }
                } else {
                    settings.notificationsEnabled = false
                }
            }
        )
    }

    private var notificationTime: Binding<Date> {
        Binding(
            get: { settings.notificationTime },
            set: { settings.notificationTime = $0 }
        )
    }

    private var permissionAlertPresented: Binding<Bool> {
        Binding(
            get: { permissionMessage != nil },
            set: { if !$0 { permissionMessage = nil } }
        )
    }

    private func enableNotifications() async {
        let center = UNUserNotificationCenter.current()
        let current = await center.notificationSettings()
        switch current.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            settings.notificationsEnabled = true
        case .notDetermined:
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                settings.notificationsEnabled = granted
                if !granted {
                    permissionMessage = "还没有允许通知，到点就不会提醒。可以稍后在系统设置里打开。"
                }
            } catch {
                settings.notificationsEnabled = false
                permissionMessage = "这次没能问到通知权限，请稍后再试。"
            }
        default:
            settings.notificationsEnabled = false
            permissionMessage = "通知已经关掉了。请到系统设置里允许闪念提醒你。"
        }
    }

    private func refreshNotifications() {
        NotificationScheduler.shared.reschedule()
        BackgroundRefresh.scheduleNext()
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
