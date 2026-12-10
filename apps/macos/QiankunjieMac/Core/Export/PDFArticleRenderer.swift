import AppKit
import Foundation
import WebKit

@MainActor
final class PDFArticleRenderer: NSObject, WKNavigationDelegate {
    private var continuation: CheckedContinuation<Void, Error>?
    private var webView: WKWebView?

    func render(_ document: ArticleExportDocument, to url: URL) async throws {
        let html = HTMLArticleRenderer().render(document)
        let baseURL = document.webExportBaseURL
        let configuration = WKWebViewConfiguration()
        let webView = WKWebView(
            frame: NSRect(x: 0, y: 0, width: 794, height: 1123),
            configuration: configuration
        )
        webView.navigationDelegate = self
        self.webView = webView
        defer {
            // WebContent 崩溃、用户取消或正常完成后都释放 WebView，避免一直挂着进程。
            webView.navigationDelegate = nil
            webView.stopLoading()
            self.webView = nil
            self.continuation = nil
        }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                self.continuation = continuation
                webView.loadHTMLString(html, baseURL: baseURL)
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.resume(throwing: CancellationError())
                self?.webView?.stopLoading()
            }
        }

        let pdfConfiguration = WKPDFConfiguration()
        let data = try await webView.pdf(configuration: pdfConfiguration)
        try data.write(to: url, options: .atomic)
    }

    private func resume(throwing error: (any Error)? = nil) {
        guard let continuation else { return }
        self.continuation = nil
        if let error {
            continuation.resume(throwing: error)
        } else {
            continuation.resume()
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        resume()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        resume(throwing: error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        resume(throwing: error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        resume(throwing: PDFArticleRendererError.webContentProcessTerminated)
    }
}

enum PDFArticleRendererError: LocalizedError {
    case webContentProcessTerminated

    var errorDescription: String? {
        "PDF 导出失败：网页渲染进程已退出，请重试。"
    }
}
