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
                SecureField("API Key", text: $settings.apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("模型，例如 gpt-4o-mini", text: $settings.model)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("接口")
            } footer: {
                Text("填写兼容 OpenAI Chat Completions 的地址，例如 https://api.openai.com/v1。只填写到 /v1 即可，闪念会请求 chat/completions。API Key 只保存在本机钥匙串里。")
            }

            if !settings.apiKeySaved {
                Section {
                    Text("API Key 没有写入钥匙串，请再输入一次。")
                        .foregroundStyle(.red)
                }
            }

            Section {
                Toggle("通知", isOn: notificationToggle)
                Picker("频率", selection: $settings.frequency) {
                    ForEach(NotificationFrequency.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                DatePicker("时间", selection: notificationTime, displayedComponents: .hourAndMinute)
            } header: {
                Text("通知")
            } footer: {
                Text("默认每天 21:00。这是本机通知，不是服务器推送。当天没有闪念时不会提醒。打开通知时，系统会询问是否允许。")
            }

            Section {
                Toggle("语音输入", isOn: $settings.voiceInputEnabled)
            } footer: {
                Text("关闭后，长按输入框不会开始录音。")
            }
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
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
            Text(permissionMessage ?? "请在系统设置中允许「闪念」发送通知。")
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
                    permissionMessage = "没有允许通知，到点就不会提醒。可以在系统设置里重新打开。"
                }
            } catch {
                settings.notificationsEnabled = false
                permissionMessage = "没有能请求通知权限，请稍后再试。"
            }
        default:
            settings.notificationsEnabled = false
            permissionMessage = "通知权限已被关闭。请到系统设置中允许「闪念」发送通知。"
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
