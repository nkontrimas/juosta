import UIKit
import WebKit
import SafariServices
import SwiftUI

final class WorkspaceViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate, UITabBarDelegate {
    weak var gate: SessionGate?
    private let bridge = WorkspaceBridge()
    private let topFill = UIView()
    private let bottomFill = UIView()
    private let tabs = UITabBar()
    private var tabBarTop: NSLayoutConstraint!
    private let destinations = ["home", "apps", "account"]
    private var contentEdges = [NSLayoutConstraint]()
    private var safeEdges = [NSLayoutConstraint]()
    private var edgeMode = false
    private var lightStatus = true
    override var preferredStatusBarStyle: UIStatusBarStyle { lightStatus ? .lightContent : .darkContent }

    private let home = URL(string: "https://sandbox.juosta.app/manojuosta")!
    private let accent = UIColor(red: 0.20, green: 0.35, blue: 0.39, alpha: 1)
    private let status = UILabel()
    private let address = UILabel()
    private var addressHeight: NSLayoutConstraint!
    private let retry = UIButton(type: .system)
    private var browser: WKWebView!
    private var popup: WKWebView?
    private var progress: NSKeyValueObservation?
    private let indicator = UIProgressView(progressViewStyle: .bar)
    private var files: [ObjectIdentifier: URL] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        bridge.owner = self
        config.userContentController.add(bridge, contentWorld: .defaultClient, name: "juostaDevice")
        topFill.backgroundColor = accent
        bottomFill.backgroundColor = .systemBackground
        // Only the main document on the first-party origin receives the phone layout.
        if let css = resource("Phone", "css"), let js = resource("Phone", "js"),
           let literal = javascriptString(css) {
            let riverStyle = javascriptString(resource("RiverPhone", "css") ?? "") ?? "\"\""
            let riverScript = resource("RiverPhone", "js") ?? ""
            let setup = """
            if (location.origin === 'https://sandbox.juosta.app') {
                const style = document.createElement('style');
                style.textContent = \(literal);
                document.head.append(style);
                const riverStyle = \(riverStyle);
                \(riverScript)
                \(js)
            }
            """
            config.userContentController.addUserScript(WKUserScript(source: setup, injectionTime: .atDocumentEnd,
                forMainFrameOnly: true, in: .defaultClient))
        }
        browser = WKWebView(frame: .zero, configuration: config)
        configure(browser)
        retry.setTitle("Try again", for: .normal)
        retry.addTarget(self, action: #selector(openHome), for: .touchUpInside)
        status.font = .preferredFont(forTextStyle: .body)
        status.textAlignment = .center
        status.numberOfLines = 0
        let errorStack = UIStackView(arrangedSubviews: [status, retry])
        errorStack.axis = .vertical
        errorStack.spacing = 10
        retry.isHidden = true
        address.backgroundColor = accent
        address.textColor = .white
        address.font = .preferredFont(forTextStyle: .footnote)
        address.textAlignment = .center
        address.adjustsFontSizeToFitWidth = true
        address.minimumScaleFactor = 0.8
        address.isHidden = true
        tabs.delegate = self
        tabs.isHidden = true
        tabs.items = [
            UITabBarItem(title: "Mano Juosta", image: nil, tag: 0),
            UITabBarItem(title: "Apps", image: UIImage(systemName: "square.grid.2x2"), tag: 1),
            UITabBarItem(title: "Account", image: UIImage(systemName: "person.crop.circle"), tag: 2)
        ]
        tabs.selectedItem = tabs.items?.first
        for item in [topFill, bottomFill, browser!, errorStack, indicator, address, tabs] as [UIView] {
            item.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(item)
        }
        errorStack.isHidden = true
        indicator.tintColor = accent
        let safe = view.safeAreaLayoutGuide
        tabBarTop = tabs.topAnchor.constraint(equalTo: safe.bottomAnchor, constant: -tabHeight)
        addressHeight = address.heightAnchor.constraint(equalToConstant: 0)
        contentEdges = [
            browser.topAnchor.constraint(equalTo: view.topAnchor), browser.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            browser.leadingAnchor.constraint(equalTo: view.leadingAnchor), browser.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ]
        safeEdges = [
            browser.topAnchor.constraint(equalTo: address.bottomAnchor), browser.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            browser.leadingAnchor.constraint(equalTo: safe.leadingAnchor), browser.trailingAnchor.constraint(equalTo: safe.trailingAnchor)
        ]
        NSLayoutConstraint.activate(safeEdges)
        NSLayoutConstraint.activate([
            tabBarTop,
            tabs.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabs.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabs.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            topFill.topAnchor.constraint(equalTo: view.topAnchor), topFill.bottomAnchor.constraint(equalTo: safe.topAnchor),
            topFill.leadingAnchor.constraint(equalTo: view.leadingAnchor), topFill.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomFill.bottomAnchor.constraint(equalTo: view.bottomAnchor), bottomFill.topAnchor.constraint(equalTo: safe.bottomAnchor),
            bottomFill.leadingAnchor.constraint(equalTo: view.leadingAnchor), bottomFill.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            addressHeight,
            address.topAnchor.constraint(equalTo: safe.topAnchor),
            address.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            address.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            errorStack.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            errorStack.centerYAnchor.constraint(equalTo: safe.centerYAnchor),
            errorStack.widthAnchor.constraint(lessThanOrEqualTo: safe.widthAnchor, constant: -40),
            indicator.topAnchor.constraint(equalTo: address.bottomAnchor),
            indicator.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            indicator.trailingAnchor.constraint(equalTo: safe.trailingAnchor)
        ])
        progress = browser.observe(\.estimatedProgress, options: [.new]) { [weak self] web, _ in
            self?.indicator.progress = Float(web.estimatedProgress)
            self?.indicator.isHidden = web.estimatedProgress >= 1
        }
        openHome()
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        syncSafeArea()
    }

    private var tabHeight: CGFloat { traitCollection.verticalSizeClass == .compact ? 44 : 49 }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let tabBarTop, tabBarTop.constant != -tabHeight else { return }
        tabBarTop.constant = -tabHeight
        syncSafeArea()
    }

    func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
        guard edgeMode, destinations.indices.contains(item.tag) else { return }
        browser.callAsyncJavaScript("""
            if (location.origin !== 'https://sandbox.juosta.app') return;
            window.__juostaSelectTab?.(destination);
            """, arguments: ["destination": destinations[item.tag]], in: nil, in: .defaultClient, completionHandler: nil)
    }

    private func syncSafeArea() {
        guard edgeMode, let browser, browser.url?.host == home.host else { return }
        let inset = view.safeAreaInsets
        let values = ["top": Double(inset.top), "bottom": Double(inset.bottom), "tab-height": Double(tabHeight),
                      "left": Double(inset.left), "right": Double(inset.right)]
        browser.callAsyncJavaScript("""
            if (location.origin !== 'https://sandbox.juosta.app') return;
            for (const [side, points] of Object.entries(insets)) {
                document.documentElement.style.setProperty('--jp-native-' + side, points + 'px');
            }
            """, arguments: ["insets": values], in: nil, in: .defaultClient, completionHandler: nil)
    }

    func stopForFreshSignIn() {
        popup?.stopLoading()
        browser?.stopLoading()
        dismiss(animated: false)
    }

    private func setEdgeMode(_ edge: Bool) {
        guard edgeMode != edge else { return }
        edgeMode = edge
        tabs.isHidden = !edge
        NSLayoutConstraint.deactivate(edge ? safeEdges : contentEdges)
        NSLayoutConstraint.activate(edge ? contentEdges : safeEdges)
    }

    fileprivate func deviceMessage(_ message: WKScriptMessage) {
        let origin = message.frameInfo.securityOrigin
        guard message.webView === browser, message.frameInfo.isMainFrame,
              origin.protocol == "https", origin.host == home.host,
              browser.url?.host == home.host,
              let payload = message.body as? [String: String] else { return }
        switch payload["action"] {
        case "ready":
            setEdgeMode(true)
            syncSafeArea()
            if let color = cssColor(payload["rail"]) { topFill.backgroundColor = color }
            if let color = cssColor(payload["surface"]) {
                bottomFill.backgroundColor = color
                view.backgroundColor = color
                browser.underPageBackgroundColor = color
                let appearance = UITabBarAppearance()
                appearance.configureWithOpaqueBackground()
                appearance.backgroundColor = color
                tabs.standardAppearance = appearance
                tabs.scrollEdgeAppearance = appearance
            }
            if let color = cssColor(payload["ink"]) { tabs.tintColor = color }
            if let color = cssColor(payload["mute"]) { tabs.unselectedItemTintColor = color }
            lightStatus = payload["status"] != "dark"
            setNeedsStatusBarAppearanceUpdate()
            gate?.authenticatedPage()
        case "brand":
            guard let encoded = payload["image"], encoded.count < 100_000,
                  let data = Data(base64Encoded: encoded),
                  let source = UIImage(data: data) else { return }
            let size = CGSize(width: 25, height: 25)
            let image = UIGraphicsImageRenderer(size: size).image { _ in
                source.draw(in: CGRect(origin: .zero, size: size))
            }.withRenderingMode(.alwaysTemplate)
            tabs.items?.first?.image = image
        case "tab":
            if let selected = payload["selected"], let index = destinations.firstIndex(of: selected) {
                tabs.selectedItem = tabs.items?[index]
            }
        case "sheet":
            tabs.isHidden = !edgeMode || payload["visible"] == "true"
        case "manage": gate?.manage()
        case "app-icon":
            guard presentedViewController == nil, view.window?.isKeyWindow == true else { return }
            present(UIHostingController(rootView: AppIconPicker()), animated: true)
        case "exit": setEdgeMode(false)
        default: break
        }
    }

    private func cssColor(_ value: String?) -> UIColor? {
        guard let value, value.hasPrefix("rgb("), value.hasSuffix(")") else { return nil }
        let fields = value.dropFirst(4).dropLast().split(separator: ",").compactMap {
            Double($0.trimmingCharacters(in: .whitespaces))
        }
        guard fields.count == 3, fields.allSatisfy({ (0...255).contains($0) }) else { return nil }
        return UIColor(red: CGFloat(fields[0] / 255), green: CGFloat(fields[1] / 255),
                       blue: CGFloat(fields[2] / 255), alpha: 1)
    }

    private func resource(_ name: String, _ ext: String) -> String? {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Mobile") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    private func javascriptString(_ value: String) -> String? {
        guard let data = try? JSONEncoder().encode(value) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func configure(_ web: WKWebView) {
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.scrollView.contentInsetAdjustmentBehavior = .never
    }

    @objc private func openHome() {
        status.superview?.isHidden = true
        browser.isHidden = false
        browser.load(URLRequest(url: home))
    }

    private func showError(_ error: Error, for web: WKWebView) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        // WebKit uses this error when it hands a navigation to its download handler.
        if (error as NSError).domain == "WebKitErrorDomain", (error as NSError).code == 102 { return }
        if web === popup { tell("Page couldn’t load", error.localizedDescription); return }
        guard web === browser else { return }
        status.text = "Juosta couldn’t load.\n" + error.localizedDescription
        browser.isHidden = true
        indicator.isHidden = true
        retry.isHidden = false
        status.superview?.isHidden = false
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { showError(error, for: webView) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { showError(error, for: webView) }
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        guard let host = webView.url?.host else { return }
        if webView === popup {
            (presentedViewController as? UINavigationController)?.topViewController?.title = host
            return
        }
        setEdgeMode(false)
        lightStatus = true
        topFill.backgroundColor = accent
        setNeedsStatusBarAppearanceUpdate()
        let showHost = host != home.host
        address.text = host
        address.accessibilityLabel = "Website: " + host
        address.isHidden = !showHost
        addressHeight.constant = showHost ? 32 : 0
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if action.shouldPerformDownload { decisionHandler(.download); return }
        if url.scheme == "https" || url.scheme == "about" || url.scheme == "blob" || url.scheme == "data" {
            if action.navigationType == .linkActivated, url.host == "juosta.app", action.targetFrame?.isMainFrame != false {
                decisionHandler(.cancel)
                front.present(SFSafariViewController(url: url), animated: true)
                return
            }
            decisionHandler(.allow)
        } else {
            decisionHandler(.cancel)
            if action.navigationType == .linkActivated, ["mailto", "tel"].contains(url.scheme ?? "") {
                UIApplication.shared.open(url)
            }
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let disposition = (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        let download = disposition.lowercased().hasPrefix("attachment") || !response.canShowMIMEType
        decisionHandler(download ? .download : .allow)
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard navigationAction.targetFrame == nil, popup == nil else { return nil }
        let child = WKWebView(frame: .zero, configuration: configuration)
        configure(child)
        let screen = UIViewController()
        screen.view = child
        screen.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(closePopup))
        let sheet = UINavigationController(rootViewController: screen)
        sheet.modalPresentationStyle = .fullScreen
        popup = child
        present(sheet, animated: true)
        return child
    }
    func webViewDidClose(_ webView: WKWebView) { if webView === popup { closePopup() } }
    @objc private func closePopup() {
        guard popup != nil else { return }
        popup?.stopLoading()
        popup = nil
        dismiss(animated: true)
    }
    private var front: UIViewController {
        var screen: UIViewController = self
        while let next = screen.presentedViewController { screen = next }
        return screen
    }
    private func tell(_ title: String, _ message: String, done: @escaping () -> Void = {}) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in done() })
        front.present(alert, animated: true)
    }
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        tell(frame.securityOrigin.host, message, done: completionHandler)
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: frame.securityOrigin.host, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        front.present(alert, animated: true)
    }
    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: frame.securityOrigin.host, message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak alert] _ in completionHandler(alert?.textFields?.first?.text) })
        front.present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { download.delegate = self }
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String,
                  completionHandler: @escaping (URL?) -> Void) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let name = (suggestedFilename as NSString).lastPathComponent
            let file = folder.appendingPathComponent(["", ".", "..", "/"].contains(name) ? "Juosta Export" : name)
            files[ObjectIdentifier(download)] = file
            completionHandler(file)
        } catch { completionHandler(nil); tell("Export unavailable", error.localizedDescription) }
    }
    func downloadDidFinish(_ download: WKDownload) {
        guard let url = files.removeValue(forKey: ObjectIdentifier(download)) else { return }
        let share = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        share.popoverPresentationController?.sourceView = front.view
        share.completionWithItemsHandler = { _, _, _, _ in try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        front.present(share, animated: true)
    }
    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        if let url = files.removeValue(forKey: ObjectIdentifier(download)) { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        tell("Export couldn’t finish", error.localizedDescription)
    }
}

private final class WorkspaceBridge: NSObject, WKScriptMessageHandler {
    weak var owner: WorkspaceViewController?
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        owner?.deviceMessage(message)
    }
}
