import SwiftUI
import WebKit

private struct WebViewWrapperIOS: UIViewRepresentable {
    let initialURL: URL
    @Binding var currentURLString: String
    @Binding var pageTitle: String
    @Binding var progress: Double
    @Binding var isLoading: Bool
    @Binding var hasInitialLoaded: Bool
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    @Binding var hasError: Bool
    @Binding var failedURLString: String
    @Binding var desktopMode: Bool
    @Binding var pendingExternalURL: URL?
    @Binding var pendingDownloadURL: URL?
    let onBindWebView: (WKWebView) -> Void

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.navigationDelegate = context.coordinator
        wv.allowsBackForwardNavigationGestures = true
        context.coordinator.observe(wv)
        DispatchQueue.main.async {
            onBindWebView(wv)
        }
        wv.load(URLRequest(url: initialURL))
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        let desiredUA = desktopMode
            ? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
            : nil
        if uiView.customUserAgent != desiredUA {
            uiView.customUserAgent = desiredUA
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let parent: WebViewWrapperIOS
        private var progressObs: NSKeyValueObservation?
        private var titleObs: NSKeyValueObservation?
        private var loadingObs: NSKeyValueObservation?

        init(parent: WebViewWrapperIOS) {
            self.parent = parent
        }

        func observe(_ wv: WKWebView) {
            progressObs = wv.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                DispatchQueue.main.async {
                    self?.parent.progress = view.estimatedProgress
                    if view.estimatedProgress >= 0.88 {
                        self?.parent.hasInitialLoaded = true
                    }
                }
            }
            titleObs = wv.observe(\.title, options: [.new]) { [weak self] view, _ in
                DispatchQueue.main.async {
                    if let t = view.title, !t.isEmpty {
                        self?.parent.pageTitle = t
                    }
                }
            }
            loadingObs = wv.observe(\.isLoading, options: [.new]) { [weak self] view, _ in
                DispatchQueue.main.async {
                    self?.parent.isLoading = view.isLoading
                    self?.parent.canGoBack = view.canGoBack
                    self?.parent.canGoForward = view.canGoForward
                }
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }
            let raw = url.absoluteString
            if UrlDetectorIOS.isBlockedScheme(raw) {
                decisionHandler(.cancel)
                return
            }
            let scheme = url.scheme?.lowercased() ?? ""
            if scheme == "https" || scheme == "http" {
                decisionHandler(.allow)
                return
            }
            DispatchQueue.main.async {
                self.parent.pendingExternalURL = url
            }
            decisionHandler(.cancel)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
        ) {
            if !navigationResponse.canShowMIMEType, let dlUrl = navigationResponse.response.url {
                DispatchQueue.main.async {
                    self.parent.pendingDownloadURL = dlUrl
                }
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.hasError = false
                if let urlStr = webView.url?.absoluteString, !UrlDetectorIOS.isBlockedScheme(urlStr) {
                    self.parent.currentURLString = urlStr
                    self.parent.failedURLString = urlStr
                }
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.hasInitialLoaded = true
                self.parent.canGoBack = webView.canGoBack
                self.parent.canGoForward = webView.canGoForward
                if let urlStr = webView.url?.absoluteString, !UrlDetectorIOS.isBlockedScheme(urlStr) {
                    self.parent.currentURLString = urlStr
                }
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code == NSURLErrorCancelled { return }
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.hasError = true
                self.parent.failedURLString = webView.url?.absoluteString ?? self.parent.currentURLString
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code == NSURLErrorCancelled { return }
            DispatchQueue.main.async {
                self.parent.isLoading = false
                self.parent.hasError = true
            }
        }
    }
}

struct TelefamInAppBrowserView: View {
    let initialURLString: String
    let isDark: Bool
    let onToast: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var currentURLString: String = ""
    @State private var addressDraft: String = ""
    @State private var editingAddress = false
    @State private var pageTitle: String = "Telefam Browser"
    @State private var progress: Double = 0.1
    @State private var isLoading = true
    @State private var hasInitialLoaded = false
    @State private var canGoBack = false
    @State private var canGoForward = false
    @State private var hasError = false
    @State private var failedURLString: String = ""
    @State private var desktopMode = false
    @State private var refreshSpinDeg: Double = 0
    @State private var webViewRef: WKWebView? = nil
    @State private var pendingExternalURL: URL? = nil
    @State private var pendingDownloadURL: URL? = nil

    private var initialSafeURL: URL? {
        UrlDetectorIOS.validateSafeHttpURL(initialURLString)
    }

    private var isHTTPS: Bool {
        currentURLString.lowercased().hasPrefix("https://")
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top Browser Toolbar
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(width: 40, height: 40)
                    }
                    Button { webViewRef?.goBack() } label: {
                        Image(systemName: "chevron.left")
                            .frame(width: 34, height: 40)
                    }
                    .disabled(!canGoBack)

                    Button { webViewRef?.goForward() } label: {
                        Image(systemName: "chevron.right")
                            .frame(width: 34, height: 40)
                    }
                    .disabled(!canGoForward)

                    // URL / Title Pill
                    HStack(spacing: 6) {
                        Image(systemName: isHTTPS ? "lock.fill" : "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundColor(isHTTPS ? Color(hex: 0x16A34A) : .orange)
                        if editingAddress {
                            TextField("URL", text: $addressDraft)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.caption)
                                .submitLabel(.go)
                                .onSubmit {
                                    editingAddress = false
                                    loadAddress(addressDraft)
                                }
                        } else {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(pageTitle)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                Text(currentURLString)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                addressDraft = currentURLString
                                editingAddress = true
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 40)
                    .background(Color.secondary.opacity(0.14))
                    .cornerRadius(12)

                    Button {
                        if isLoading {
                            webViewRef?.stopLoading()
                        } else if hasError {
                            loadAddress(failedURLString)
                        } else {
                            webViewRef?.reload()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .rotationEffect(.degrees(refreshSpinDeg))
                            .frame(width: 36, height: 40)
                    }

                    Button {
                        ExternalIntentHandlerIOS.shareText(currentURLString)
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .frame(width: 36, height: 40)
                    }

                    Menu {
                        Button {
                            UIPasteboard.general.string = currentURLString
                            onToast("Link copied")
                        } label: {
                            Label("Copy Link", systemImage: "doc.on.doc")
                        }
                        Button {
                            ExternalIntentHandlerIOS.openExternalBrowser(currentURLString)
                        } label: {
                            Label("Open in Safari", systemImage: "safari")
                        }
                        Button {
                            desktopMode.toggle()
                            webViewRef?.reload()
                        } label: {
                            Label(desktopMode ? "Mobile Website" : "Desktop Website", systemImage: "desktopcomputer")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .frame(width: 36, height: 40)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)

                // Smooth Progress Bar
                GeometryReader { geo in
                    if isLoading {
                        Rectangle()
                            .fill(TelefamColors.crimson)
                            .frame(width: max(16, geo.size.width * progress), height: 3)
                            .animation(.easeInOut(duration: 0.22), value: progress)
                    }
                }
                .frame(height: 3)
            }
            .background(TelefamColors.surface(isDark: isDark))

            // Web Viewport + Skeleton + Error
            ZStack {
                if let url = initialSafeURL {
                    WebViewWrapperIOS(
                        initialURL: url,
                        currentURLString: $currentURLString,
                        pageTitle: $pageTitle,
                        progress: $progress,
                        isLoading: $isLoading,
                        hasInitialLoaded: $hasInitialLoaded,
                        canGoBack: $canGoBack,
                        canGoForward: $canGoForward,
                        hasError: $hasError,
                        failedURLString: $failedURLString,
                        desktopMode: $desktopMode,
                        pendingExternalURL: $pendingExternalURL,
                        pendingDownloadURL: $pendingDownloadURL,
                        onBindWebView: { wv in webViewRef = wv }
                    )
                    .opacity(hasInitialLoaded && !hasError ? 1.0 : 0.0)
                    .animation(.easeInOut(duration: 0.25), value: hasInitialLoaded)
                }

                if !hasInitialLoaded && !hasError {
                    VStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.18)).frame(height: 24)
                        RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.18)).frame(height: 180)
                        RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.18)).frame(height: 16)
                        RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.18)).frame(height: 16)
                        Spacer()
                    }
                    .padding(20)
                }

                if hasError {
                    VStack(spacing: 12) {
                        Image(systemName: "wifi.exclamationmark")
                            .font(.system(size: 42))
                            .foregroundColor(TelefamColors.crimson)
                        Text("Unable to load page")
                            .font(.headline)
                        Text(failedURLString)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                        HStack(spacing: 10) {
                            Button("Open in Safari") {
                                ExternalIntentHandlerIOS.openExternalBrowser(failedURLString)
                            }
                            .buttonStyle(.bordered)
                            Button("Retry") {
                                loadAddress(failedURLString)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(TelefamColors.crimson)
                        }
                    }
                    .padding(24)
                }
            }
        }
        .onAppear {
            currentURLString = initialSafeURL?.absoluteString ?? initialURLString
            failedURLString = currentURLString
            pageTitle = initialSafeURL?.host ?? "Telefam Browser"
            hasError = initialSafeURL == nil
        }
        .onChange(of: isLoading) { _, loading in
            if loading {
                withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
                    refreshSpinDeg = 360
                }
            } else {
                withAnimation(.easeOut(duration: 0.15)) {
                    refreshSpinDeg = 0
                }
            }
        }
        .alert("Open external app?", isPresented: Binding(
            get: { pendingExternalURL != nil },
            set: { if !$0 { pendingExternalURL = nil } }
        )) {
            Button("Cancel", role: .cancel) { pendingExternalURL = nil }
            Button("Open") {
                if let u = pendingExternalURL {
                    UIApplication.shared.open(u)
                }
                pendingExternalURL = nil
            }
        } message: {
            Text(pendingExternalURL?.absoluteString ?? "")
        }
        .alert("Download file?", isPresented: Binding(
            get: { pendingDownloadURL != nil },
            set: { if !$0 { pendingDownloadURL = nil } }
        )) {
            Button("Cancel", role: .cancel) { pendingDownloadURL = nil }
            Button("Download in Safari") {
                if let u = pendingDownloadURL {
                    UIApplication.shared.open(u)
                }
                pendingDownloadURL = nil
            }
        } message: {
            Text(pendingDownloadURL?.absoluteString ?? "")
        }
    }

    private func loadAddress(_ raw: String) {
        guard let url = UrlDetectorIOS.validateSafeHttpURL(raw) else {
            onToast("Unsupported URL")
            return
        }
        hasError = false
        isLoading = true
        currentURLString = url.absoluteString
        failedURLString = url.absoluteString
        webViewRef?.load(URLRequest(url: url))
    }
}
