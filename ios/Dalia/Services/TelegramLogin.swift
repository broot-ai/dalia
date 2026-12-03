import Foundation
import Observation
import UIKit
import SwiftUI
import WebKit

/// Вход через Telegram.
/// Основной способ — Telegram Bot API: приложение открывает бота @DaliaArabicBot по одноразовой ссылке,
/// бот спрашивает «Войти в Dália?», после «Да» приложение получает вход по своему секрету.
/// Запасной способ (если на сервере ещё нет входа через бота) — официальный виджет Telegram в окне приложения.
@Observable
final class TelegramLogin {
    static let shared = TelegramLogin()

    enum Phase: Equatable { case idle, starting, waiting, success, failed(String) }
    private(set) var phase: Phase = .idle
    var showWebFallback = false

    @ObservationIgnored private var nonce: String?
    @ObservationIgnored private var secret: String?
    @ObservationIgnored private var deadline = Date()
    @ObservationIgnored private var pollTask: Task<Void, Never>?

    @MainActor
    func start() async {
        phase = .starting
        if !Cloud.shared.botLogin {
            // Сервер ещё без входа через бота — используем виджет Telegram
            phase = .idle
            showWebFallback = true
            return
        }
        do {
            let r = try await Cloud.shared.call("auth/bot/start", method: "POST", body: Data("{}".utf8))
            guard let n = r["nonce"] as? String, let s = r["secret"] as? String, let link = r["link"] as? String else {
                throw Cloud.APIError(status: 0, text: "Сервер не вернул ссылку для входа.")
            }
            nonce = n; secret = s
            deadline = Date().addingTimeInterval((r["expiresIn"] as? NSNumber)?.doubleValue ?? 600)
            phase = .waiting
            // Сразу в приложение Telegram, если оно установлено; иначе — t.me в браузере
            let bot = Cloud.shared.botName
            let app = URL(string: "tg://resolve?domain=\(bot)&start=login_\(n)")!
            if UIApplication.shared.canOpenURL(app) { await UIApplication.shared.open(app) }
            else if let web = URL(string: link) { await UIApplication.shared.open(web) }
            poll()
        } catch let e as Cloud.APIError where e.status == 404 {
            phase = .idle
            showWebFallback = true
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func cancel() {
        pollTask?.cancel(); pollTask = nil
        nonce = nil; secret = nil
        phase = .idle
    }

    /// Проверять подтверждение каждые 2 секунды, пока ссылка действует.
    func poll() {
        pollTask?.cancel()
        pollTask = Task { @MainActor in
            while !Task.isCancelled, Date() < deadline, phase == .waiting {
                if await checkOnce() { return }
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
            if phase == .waiting { phase = .failed("Время входа истекло. Нажмите кнопку ещё раз.") }
        }
    }

    /// Вызывается и при возвращении в приложение — чтобы не ждать следующей проверки.
    @MainActor
    @discardableResult
    func checkOnce() async -> Bool {
        guard phase == .waiting, let n = nonce, let s = secret else { return false }
        guard let body = try? JSONSerialization.data(withJSONObject: ["nonce": n, "secret": s]),
              let r = try? await Cloud.shared.call("auth/bot/poll", method: "POST", body: body) else { return false }
        switch r["status"] as? String {
        case "ok":
            if let t = r["token"] as? String {
                await Cloud.shared.finishLogin(token: t, name: r["name"] as? String ?? "Telegram")
                phase = .success
                Haptic.success()
                nonce = nil; secret = nil
                return true
            }
        case "expired":
            phase = .failed("Вход отменён или ссылка устарела. Нажмите кнопку ещё раз.")
            return true
        default: break
        }
        return false
    }

    @MainActor
    func widgetLogin(_ json: String) async {
        do {
            try await Cloud.shared.loginWidget(Data(json.utf8))
            showWebFallback = false
            phase = .success
            Haptic.success()
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}

// MARK: - Запасной вход: виджет Telegram внутри приложения

struct TelegramWidgetLoginView: UIViewRepresentable {
    static let pageURL = URL(string: "https://broot-ai.github.io/dalia/tg-login.html")!
    var onUser: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onUser: onUser) }

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        let cfg = WKWebViewConfiguration()
        cfg.userContentController.add(context.coordinator, name: "dalia")
        cfg.preferences.javaScriptCanOpenWindowsAutomatically = true
        let web = WKWebView(frame: .zero, configuration: cfg)
        web.uiDelegate = context.coordinator
        web.isOpaque = false
        web.backgroundColor = .clear
        web.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(web)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: container.topAnchor), web.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: container.leadingAnchor), web.trailingAnchor.constraint(equalTo: container.trailingAnchor),
        ])
        context.coordinator.container = container
        web.load(URLRequest(url: Self.pageURL))
        return container
    }
    func updateUIView(_ uiView: UIView, context: Context) {}

    final class Coordinator: NSObject, WKScriptMessageHandler, WKUIDelegate {
        let onUser: (String) -> Void
        weak var container: UIView?
        var popup: WKWebView?
        init(onUser: @escaping (String) -> Void) { self.onUser = onUser }

        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            if let s = m.body as? String { onUser(s) }
        }
        // Окно подтверждения Telegram открывается поверх (с сохранением связи с исходной страницей)
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            guard let container else { return nil }
            let p = WKWebView(frame: container.bounds, configuration: configuration)
            p.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            p.uiDelegate = self
            container.addSubview(p)
            popup = p
            return p
        }
        func webViewDidClose(_ webView: WKWebView) {
            if webView === popup { popup?.removeFromSuperview(); popup = nil }
        }
    }
}
