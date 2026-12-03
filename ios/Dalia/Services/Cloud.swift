import Foundation
import Observation
import Security
import UIKit

// Аккаунт Dália и синхронизация прогресса (тот же сервер и тот же формат, что у сайта).
// Правило: побеждает более позднее сохранение; если и на телефоне, и в аккаунте есть разный прогресс —
// пользователь сам выбирает, какой оставить. Токен входа хранится в Связке ключей iOS.

@Observable
final class Cloud {
    static let shared = Cloud()
    static let api = URL(string: "https://dalia-accounts.waylaoway.workers.dev")!

    enum Phase: Equatable { case off, syncing, synced, error, conflict }

    private(set) var phase: Phase = .off
    private(set) var account = ""
    private(set) var message = ""
    private(set) var lastSync: Date?
    private(set) var remoteSavedAt: Double?
    private(set) var serverAvailable = false
    private(set) var botLogin = false
    private(set) var botName = "DaliaArabicBot"
    var signedIn: Bool { token != nil }

    private var token: String?
    @ObservationIgnored private var pushTimer: Timer?
    @ObservationIgnored private var pushing = false
    private var base: Double {
        get { UserDefaults.standard.double(forKey: "dalia.syncBase") }
        set { UserDefaults.standard.set(newValue, forKey: "dalia.syncBase") }
    }

    init() {
        token = Keychain.get("dalia.token")
        account = UserDefaults.standard.string(forKey: "dalia.accountName") ?? ""
    }

    // MARK: Сеть

    struct APIError: LocalizedError { let status: Int; let text: String; var errorDescription: String? { text } }

    func call(_ path: String, method: String = "GET", body: Data? = nil, auth: Bool = false) async throws -> [String: Any] {
        var req = URLRequest(url: Self.api.appendingPathComponent(path))
        req.httpMethod = method
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        if auth, let t = token { req.setValue("Bearer " + t, forHTTPHeaderField: "authorization") }
        req.httpBody = body
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        if !(200..<300).contains(code) { throw APIError(status: code, text: obj["error"] as? String ?? "Ошибка сервера (\(code))") }
        return obj
    }

    // MARK: Запуск

    @MainActor
    func start() async {
        Store.shared.listeners.append { [weak self] remote in if !remote { self?.schedulePush() } }
        if let c = try? await call("config") {
            serverAvailable = !((c["telegramBot"] as? String) ?? "").isEmpty
            botLogin = c["botLogin"] as? Bool ?? false
            if let b = c["telegramBot"] as? String, !b.isEmpty { botName = b }
        }
        if token != nil { await reconcile() }
    }

    // MARK: Вход

    @MainActor
    func finishLogin(token t: String, name: String) async {
        token = t
        Keychain.set(t, for: "dalia.token")
        account = name
        UserDefaults.standard.set(name, forKey: "dalia.accountName")
        await reconcile()
    }

    /// Вход через данные Telegram Login Widget (запасной способ).
    @MainActor
    func loginWidget(_ userJSON: Data) async throws {
        let r = try await call("auth/telegram", method: "POST", body: userJSON)
        guard let t = r["token"] as? String else { throw APIError(status: 0, text: "Сервер не вернул вход.") }
        await finishLogin(token: t, name: r["name"] as? String ?? "Telegram")
    }

    @MainActor
    func signOut() async {
        if token != nil { _ = try? await call("auth/logout", method: "POST", auth: true) }
        token = nil
        Keychain.delete("dalia.token")
        account = ""
        UserDefaults.standard.removeObject(forKey: "dalia.accountName")
        base = 0
        phase = .off
        lastSync = nil
        message = "Вы вышли. Прогресс остался на этом телефоне."
    }

    @MainActor
    func deleteRemote() async {
        do {
            _ = try await call("account", method: "DELETE", auth: true)
            await signOut()
            message = "Данные удалены из аккаунта. На этом телефоне прогресс сохранён."
        } catch { message = error.localizedDescription }
    }

    // MARK: Синхронизация

    private func pull() async throws -> (data: AppState, savedAt: Double)? {
        do {
            let r = try await call("progress", auth: true)
            guard let d = r["data"], !(d is NSNull) else { return nil }
            let json = try JSONSerialization.data(withJSONObject: d)
            let s = try JSONDecoder().decode(AppState.self, from: json)
            return (s, (r["savedAt"] as? NSNumber)?.doubleValue ?? s.savedAt)
        } catch let e as APIError where e.status == 404 { return nil }
    }
    private func push(_ s: AppState) async throws {
        struct Body: Encodable { let data: AppState; let savedAt: Double }
        _ = try await call("progress", method: "PUT", body: try JSONEncoder().encode(Body(data: s, savedAt: s.savedAt)), auth: true)
    }

    func schedulePush() {
        guard token != nil, phase != .conflict else { return }
        DispatchQueue.main.async {
            self.pushTimer?.invalidate()
            // Не чаще раза в 20 секунд — бережём бесплатный лимит базы. При уходе в фон — сразу.
            self.pushTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: false) { _ in Task { await self.pushNow() } }
        }
    }

    @MainActor
    func pushNow() async {
        guard token != nil, !pushing, phase != .conflict else { return }
        let s = Store.shared.state
        if s.savedAt == base && phase == .synced { return }
        pushing = true
        phase = .syncing
        defer { pushing = false }
        do {
            try await push(s)
            base = s.savedAt
            phase = .synced; lastSync = Date(); message = ""
        } catch let e as APIError where e.status == 401 {
            await signOut(); message = "Сессия истекла — войдите снова."
        } catch {
            phase = .error; message = "Не удалось сохранить в аккаунт. Повторим при следующем изменении."
        }
    }

    /// Сохранить сразу при уходе приложения в фон (iOS даёт на это несколько секунд).
    func flush() {
        guard token != nil, Store.shared.state.savedAt != base else { return }
        pushTimer?.invalidate()
        var task: UIBackgroundTaskIdentifier = .invalid
        task = UIApplication.shared.beginBackgroundTask { UIApplication.shared.endBackgroundTask(task) }
        Task { @MainActor in
            await pushNow()
            UIApplication.shared.endBackgroundTask(task)
        }
    }

    /// Сверка: телефон, аккаунт и общая версия base.
    @MainActor
    func reconcile() async {
        guard token != nil else { return }
        phase = .syncing; message = ""
        do {
            let remote = try await pull()
            let local = Store.shared.state
            guard let remote, remote.data.hasProgress else { return await forcePush() }
            if !local.hasProgress { return pulled(remote.data, "Прогресс загружен из аккаунта.") }
            if remote.savedAt == local.savedAt { base = local.savedAt; phase = .synced; lastSync = Date(); return }
            let localChanged = local.savedAt != base, remoteChanged = remote.savedAt != base
            if base != 0 && remoteChanged && !localChanged { return pulled(remote.data, "Прогресс обновлён из аккаунта (занимались на другом устройстве).") }
            if base != 0 && localChanged && !remoteChanged { return await forcePush() }
            remoteSavedAt = remote.savedAt
            phase = .conflict
        } catch let e as APIError where e.status == 401 {
            await signOut(); message = "Сессия истекла — войдите снова."
        } catch {
            phase = .error; message = "Аккаунт сейчас недоступен. Прогресс сохраняется на телефоне."
        }
    }
    @MainActor private func pulled(_ s: AppState, _ msg: String) {
        Store.shared.applyRemote(s)
        base = Store.shared.state.savedAt
        phase = .synced; lastSync = Date(); message = msg
        SettingsBridge.export(Store.shared.state.settings)
    }
    @MainActor private func forcePush() async { phase = .syncing; base = -1; await pushNow() }

    @MainActor
    func resolveConflict(keepRemote: Bool) async {
        remoteSavedAt = nil
        phase = .syncing
        do {
            if keepRemote, let r = try await pull() { return pulled(r.data, "Загружен прогресс из аккаунта.") }
            await forcePush()
        } catch { phase = .error; message = error.localizedDescription }
    }
}

// MARK: - Связка ключей

enum Keychain {
    private static func q(_ k: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "ai.broot.dalia", kSecAttrAccount as String: k]
    }
    static func set(_ v: String, for k: String) {
        SecItemDelete(q(k) as CFDictionary)
        var a = q(k)
        a[kSecValueData as String] = Data(v.utf8)
        a[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(a as CFDictionary, nil)
    }
    static func get(_ k: String) -> String? {
        var a = q(k)
        a[kSecReturnData as String] = true
        a[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(a as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    static func delete(_ k: String) { SecItemDelete(q(k) as CFDictionary) }
}
