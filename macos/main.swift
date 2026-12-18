import Cocoa
import WebKit

// Use the local dashboard address supplied by the CLI. Never log the login URL.
struct LocalDashboard {
    let url: URL
    let origin: String

    init?(_ address: String) {
        guard let parts = URLComponents(string: address),
              parts.scheme == "http", let host = parts.host,
              host == "127.0.0.1" || host == "localhost",
              let url = parts.url else { return nil }
        let port = parts.port ?? 80
        guard (1...65535).contains(port) else { return nil }
        let canonical = "http://\(host)" + (port == 80 ? "" : ":\(port)") + "/"
        let prefix = "http://\(host):\(port)/"
        guard address.hasPrefix(prefix) || address.hasPrefix(canonical), parts.path == "/", parts.fragment == nil,
              parts.queryItems?.contains(where: { $0.name == "token" && $0.value?.isEmpty == false }) == true
        else { return nil }
        self.url = url
        origin = canonical
    }

    static func contains(_ url: URL, in origin: String) -> Bool {
        guard url.scheme == "http", let host = url.host, url.user == nil, url.password == nil else { return false }
        let port = url.port ?? 80
        return "http://\(host)" + (port == 80 ? "" : ":\(port)") + "/" == origin
    }

    static func discover() -> LocalDashboard? {
        guard let path = Bundle.main.object(forInfoDictionaryKey: "AoEExecutable") as? String,
              path.hasPrefix("/") else { return nil }
        let task = Process(), output = Pipe()
        task.executableURL = URL(fileURLWithPath: path)
        task.arguments = ["--no-autostart", "url"]
        task.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        task.standardOutput = output
        task.standardError = FileHandle.nullDevice
        do { try task.run() } catch { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { return nil }
        return LocalDashboard(String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

final class Dashboard: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate {
    private var window: NSWindow?
    private var web: WKWebView!
    private var origin = ""
    private let select = CommandLine.arguments.contains("--select-theme")
    private let check = CommandLine.arguments.contains("--check-theme")
    private var headless: Bool { select || check }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if headless {
            DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
                fputs("Dashboard check timed out. Check the local service.\n", stderr)
                exit(1)
            }
        } else {
            installMenus()
            let frame = NSMakeRect(0, 0, 1150, 760)
            let view = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable],
                                backing: .buffered, defer: false)
            view.title = "Agent of Empires"
            view.delegate = self
            view.appearance = NSAppearance(named: .darkAqua)
            view.titleVisibility = .hidden
            view.titlebarAppearsTransparent = true
            view.titlebarSeparatorStyle = .none
            view.backgroundColor = NSColor(white: 0.09, alpha: 1)
            view.center()
            view.setFrameAutosaveName("Dashboard")
            window = view
            view.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        connect()
    }

    private func installMenus() {
        let menu = NSMenu()
        let menus = [
            ("AoE", [("Quit Agent of Empires", "terminate:", "q")]),
            ("Edit", [("Undo", "undo:", "z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
                      ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")]),
            ("Window", [("Reconnect", "connect", "r"), ("Minimize", "performMiniaturize:", "m"),
                        ("Close", "performClose:", "w")])
        ]
        for (name, entries) in menus {
            let sub = NSMenu(title: name)
            menu.addItem(withTitle: name, action: nil, keyEquivalent: "").submenu = sub
            for (title, action, key) in entries {
                let item = sub.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
                if action == "connect" { item.target = self }
            }
        }
        NSApp.mainMenu = menu
    }

    private func fail(_ message: String) {
        if headless { fputs(message + "\n", stderr); exit(1) }
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = "Check that the local dashboard is running. Press Command-R to reconnect."
        alert.runModal()
    }

    private func confirm(_ title: String, _ message: String, _ action: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: action)
        return alert.runModal() == .alertSecondButtonReturn
    }

    func webView(_ view: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        guard !headless, view === web, frame.isMainFrame, let url = frame.request.url,
              LocalDashboard.contains(url, in: origin) else { completionHandler(false); return }
        completionHandler(confirm("Agent of Empires", message, "OK"))
    }

    // Ask the dashboard's file edit guard and check for drafts without copying their content.
    private func beforeLeaving(_ action: String, completion: @escaping (Bool) -> Void) {
        guard let web = web, web.url != nil else { completion(true); return }
        web.evaluateJavaScript("""
        (() => {
            if (!window.dispatchEvent(new Event('beforeunload', {cancelable: true}))) return true;
            // Terminal input helpers keep keyboard context even on an empty dashboard.
            const inputs = document.querySelectorAll('textarea, [role="dialog"] input[type="text"]');
            const helpers = '[data-keyboard-proxy], .xterm-helper-textarea, [aria-label="Live terminal input"]';
            if ([...inputs].some(t => !t.matches(helpers) && t.value.length)) return true;
            return Object.keys(localStorage).some(k =>
                k === 'aoe-new-session-draft' || k.startsWith('aoe:diff-comments:v1:') ||
                k.startsWith('acp:draft:') || k.startsWith('terminal:compose-draft:') ||
                (k.startsWith('terminal:compose-draft-v2:') && !localStorage[k].endsWith(String.fromCharCode(31))) ||
                (k.startsWith('acp:draft-attachments-v2:') && localStorage[k].startsWith('S:')));
        })()
        """) { result, _ in
            completion((result as? Bool) == false || self.confirm(
                "\(action) with unsaved work?", "You may lose unsent drafts or file edits.", action))
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        NSApp.terminate(nil)
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard web?.url != nil, !headless else { return .terminateNow }
        beforeLeaving("Quit") { sender.reply(toApplicationShouldTerminate: $0) }
        return .terminateLater
    }

    @objc func connect() {
        beforeLeaving("Reconnect") { if $0 { self.loadDashboard() } }
    }

    private func loadDashboard() {
        guard let dashboard = LocalDashboard.discover() else {
            fail("Start a local token-authenticated dashboard with aoe serve.")
            return
        }
        if let web = web, origin == dashboard.origin {
            web.load(URLRequest(url: dashboard.url))
            return
        }
        guard let file = Bundle.main.url(forResource: "codex-dark", withExtension: "css"),
              let css = try? String(contentsOf: file, encoding: .utf8),
              let encoded = try? JSONEncoder().encode(css) else {
            fail("Reinstall the missing Codex Dark stylesheet.")
            return
        }
        origin = dashboard.origin
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let source = """
        if (location.origin + '/' === '\(origin)') {
            const sheet = new CSSStyleSheet();
            sheet.replaceSync(\(String(decoding: encoded, as: UTF8.self)));
            document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
        }
        """
        config.userContentController.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart,
                                                               forMainFrameOnly: true, in: .defaultClient))
        let view = WKWebView(frame: NSMakeRect(0, 0, 1150, 760), configuration: config)
        view.navigationDelegate = self
        view.uiDelegate = self
        view.underPageBackgroundColor = NSColor(white: 0.09, alpha: 1)
        web = view
        window?.contentView = view
        view.load(URLRequest(url: dashboard.url))
    }

    enum Route { case dashboard, browser, cancel }

    func route(_ url: URL, hasTarget: Bool, clicked: Bool) -> Route {
        if LocalDashboard.contains(url, in: origin) && hasTarget { return .dashboard }
        if !headless && clicked && url.scheme == "https" { return .browser }
        return .cancel
    }

    func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        switch route(url, hasTarget: action.targetFrame != nil, clicked: action.navigationType == .linkActivated) {
        case .dashboard: decisionHandler(.allow)
        case .browser: NSWorkspace.shared.open(url); decisionHandler(.cancel)
        case .cancel: decisionHandler(.cancel)
        }
    }

    // Only the installer requests a theme change. Ordinary launches honor the picker.
    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
        guard headless, view === web, let url = view.url, LocalDashboard.contains(url, in: origin) else { return }
        view.callAsyncJavaScript("""
        if (location.origin + '/' !== originURL) return false;
        const active = async path => {
            const response = await fetch(path, { cache: 'no-store', redirect: 'error' });
            if (!response.ok) return false;
            const theme = await response.json();
            return theme.name === 'codex-dark' && theme.source === 'custom';
        };
        if (!await active('/api/themes/codex-dark')) return false;
        if (!await active('/api/theme/current')) {
            if (!selectTheme) return false;
            const result = await fetch('/api/theme', {
                method: 'PATCH', redirect: 'error', headers: {'Content-Type': 'application/json'},
                body: JSON.stringify({ name: 'codex-dark' })
            });
            return result.ok && await active('/api/theme/current');
        }
        if (selectTheme) return true;
        const root = document.documentElement;
        const deadline = Date.now() + 6000;
        while (root.dataset.theme !== 'codex-dark' && Date.now() < deadline) {
            await new Promise(resolve => setTimeout(resolve, 100));
        }
        const style = getComputedStyle(root);
        return root.dataset.theme === 'codex-dark' &&
            style.getPropertyValue('--thread').trim() === '48rem' &&
            style.getPropertyValue('--rail').trim() === '#171717';
        """, arguments: ["selectTheme": select, "originURL": origin], in: nil, in: .page) { result in
            if case .success(let value) = result, value as? Bool == true {
                print(self.select ? "Selected codex-dark." : "Verified the dashboard palette and stylesheet.")
                exit(0)
            }
            self.fail("Could not confirm Codex Dark on the local dashboard.")
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
let dashboard = Dashboard()
app.delegate = dashboard
app.setActivationPolicy(CommandLine.arguments.contains("--select-theme") || CommandLine.arguments.contains("--check-theme") ? .prohibited : .regular)
app.run()
