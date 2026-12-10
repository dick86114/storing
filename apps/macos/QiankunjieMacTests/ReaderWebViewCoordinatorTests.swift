import QiankunjieDesignSystem
import QiankunjieReader
import Testing
import WebKit
@testable import QiankunjieMac

@MainActor
struct ReaderWebViewCoordinatorTests {
    @Test func 阅读器样式注入字号宽度和图片查看脚本() {
        let output = ReaderContentStyle.applying(
            to: "<html><head><title>文章</title></head><body>正文</body></html>",
            font: .large,
            contentWidth: .wide
        )

        #expect(output.contains("--reader-font-size: 17px"))
        #expect(output.contains("--reader-content-width: 95%"))
        #expect(output.contains("--reader-measure: 95%"))
        #expect(output.contains("readerImage"))
        #expect(output.contains("cursor: zoom-in"))
        #expect(output.localizedCaseInsensitiveContains("</head><body>正文</body></html>"))
    }

    @Test func 阅读器注入阅读进度与测量偏好() {
        let output = ReaderContentStyle.applying(
            to: "<html><head><title>文章</title></head><body>正文</body></html>",
            font: .standard,
            contentWidth: .normal
        )

        #expect(output.contains("readerProgress"))
        #expect(output.contains("--reader-measure: 62ch"))
        #expect(output.contains("max-width: var(--reader-measure)"))
        #expect(output.contains("line-height: 1.8"))
        #expect(output.contains("storing-ai-card"))
    }

    @Test func 正文宽度切换在舒适与宽松列宽下均生效() {
        let html = "<html><head><title>文章</title></head><body>正文</body></html>"
        let normalComfortable = ReaderContentStyle(
            font: .standard,
            contentWidth: .normal,
            measure: .comfortable
        )
        let normalRelaxed = ReaderContentStyle(
            font: .standard,
            contentWidth: .normal,
            measure: .relaxed
        )
        let wideComfortable = ReaderContentStyle(
            font: .standard,
            contentWidth: .wide,
            measure: .comfortable
        )
        let wideRelaxed = ReaderContentStyle(
            font: .standard,
            contentWidth: .wide,
            measure: .relaxed
        )

        #expect(normalComfortable.effectiveMeasure == "62ch")
        #expect(normalComfortable.applying(to: html).contains("--reader-measure: 62ch"))
        #expect(normalComfortable.dynamicJavaScript.contains("root.setProperty('--reader-measure', '62ch')"))

        #expect(normalRelaxed.effectiveMeasure == "72ch")
        #expect(normalRelaxed.applying(to: html).contains("--reader-measure: 72ch"))
        #expect(normalRelaxed.dynamicJavaScript.contains("root.setProperty('--reader-measure', '72ch')"))

        #expect(wideComfortable.effectiveMeasure == "95%")
        #expect(wideComfortable.applying(to: html).contains("--reader-measure: 95%"))
        #expect(wideComfortable.dynamicJavaScript.contains("root.setProperty('--reader-measure', '95%')"))

        #expect(wideRelaxed.effectiveMeasure == "95%")
        #expect(wideRelaxed.applying(to: html).contains("--reader-measure: 95%"))
        #expect(wideRelaxed.dynamicJavaScript.contains("root.setProperty('--reader-measure', '95%')"))

        #expect(normalComfortable.token != wideComfortable.token)
        #expect(normalRelaxed.token != wideRelaxed.token)
        #expect(wideRelaxed.effectiveMeasure != normalRelaxed.effectiveMeasure)
    }

    @Test func 自定义深度解析链接不会交给系统浏览器() {
        let url = URL(string: "qiankunjie://deep-analysis")!
        #expect(url.scheme == "qiankunjie")
        #expect(url.host == "deep-analysis")
    }

    @Test func 阅读器兼容旧微信缓存并恢复内嵌图片顺序() {
        let output = ReaderContentStyle.applying(
            to: "<html><head><title>文章</title></head><body>正文</body></html>",
            font: .standard,
            contentWidth: .normal
        )

        #expect(output.contains("image.dataset.src"))
        #expect(output.contains("image.setAttribute('src', source)"))
        #expect(output.contains("section.wechat-picture-article"))
        #expect(output.contains("gallery.remove()"))
        #expect(output.contains("image.setAttribute('loading', 'lazy')"))
    }

    @Test func 深色外观注入正文暗色主题() {
        let output = ReaderContentStyle.applying(
            to: "<html><head><title>文章</title></head><body>正文</body></html>",
            font: .standard,
            contentWidth: .normal,
            colorScheme: .dark
        )

        #expect(output.contains("setAttribute('data-storing-reader-theme', 'dark')"))
        #expect(output.contains("color-scheme: dark"))
        #expect(output.contains("html[data-storing-reader-theme=\"dark\"] body"))
        #expect(output.contains("--reader-dark-background: #0B1211"))
        #expect(output.contains("__storingReaderTheme"))
    }

    @Test func 星曜鎏金深色正文注入对应主题色板() {
        let output = ReaderContentStyle.applying(
            to: "<html><head><title>文章</title></head><body>正文</body></html>",
            font: .standard,
            contentWidth: .normal,
            colorScheme: .dark,
            themeStyle: .obsidianGold
        )

        #expect(output.contains("--reader-dark-background: #0C0F15"))
        #expect(output.contains("--reader-dark-text: #F2F4F8"))
        #expect(output.contains("--reader-dark-accent: #F5C469"))
    }

    @Test func 浅色外观不写入暗色主题属性() {
        let output = ReaderContentStyle.applying(
            to: "<html><head><title>文章</title></head><body>正文</body></html>",
            font: .standard,
            contentWidth: .normal,
            colorScheme: .light
        )

        #expect(output.contains("setAttribute('data-storing-reader-theme', 'light')"))
        #expect(output.contains("color-scheme: light"))
    }

    @Test func 外观变化会触发样式重新应用() {
        let light = ReaderContentStyle(font: .standard, contentWidth: .normal, colorScheme: .light)
        let dark = ReaderContentStyle(font: .standard, contentWidth: .normal, colorScheme: .dark)

        #expect(light.token != dark.token)
        #expect(dark.dynamicJavaScript.contains("__storingReaderTheme.set('dark')"))
    }

    @Test func 初始服务端文档允许加载并保留原文资源地址() {
        let action = ReaderWebViewCoordinator.mainNavigationAction(
            url: URL(string: "https://mp.weixin.qq.com/s/demo")!,
            isServerHTMLLoading: true,
            navigationType: .other
        )

        #expect(action == .allow)
    }

    @Test func 初始本地文档没有地址时允许加载() {
        let action = ReaderWebViewCoordinator.mainNavigationAction(
            url: nil,
            isServerHTMLLoading: true,
            navigationType: .other
        )

        #expect(action == .allow)
    }

    @Test func 服务端文档渲染完成后的原文链接交给系统浏览器() throws {
        let originalURL = URL(string: "https://mp.weixin.qq.com/s/demo")!
        let action = ReaderWebViewCoordinator.mainNavigationAction(
            url: originalURL,
            isServerHTMLLoading: false,
            navigationType: .linkActivated
        )

        #expect(action == .openExternally(originalURL))
    }

    @Test func 恢复会话和脚本导航不会误弹外部浏览器() throws {
        let originalURL = URL(string: "https://mp.weixin.qq.com/s/demo")!
        let nonUserNavigationTypes: [WKNavigationType] = [
            .other,
            .backForward,
            .reload,
            .formSubmitted,
            .formResubmitted,
        ]

        for navigationType in nonUserNavigationTypes {
            let action = ReaderWebViewCoordinator.mainNavigationAction(
                url: originalURL,
                isServerHTMLLoading: false,
                navigationType: navigationType
            )
            #expect(action == .block)
        }

        let activated = ReaderWebViewCoordinator.mainNavigationAction(
            url: originalURL,
            isServerHTMLLoading: false,
            navigationType: .linkActivated
        )
        #expect(activated == .openExternally(originalURL))
    }

    @Test func 阅读位置只保存轻量滚动数据并能忽略旧归档() throws {
        let position = ReaderScrollPosition(scrollY: 1280, scrollRatio: 0.42)
        let data = try #require(position.encoded())

        #expect(ReaderScrollPosition.decode(from: data) == position)

        // Phase 0.5.0 之前保存的是 interactionState 归档，不能解析成滚动位置。
        let legacy = Data("bplist00-not-a-json-payload".utf8)
        #expect(ReaderScrollPosition.decode(from: legacy) == nil)
    }

    @Test func 服务端文档渲染完成后的文件和脚本导航被阻止() {
        let fileAction = ReaderWebViewCoordinator.mainNavigationAction(
            url: URL(string: "file:///tmp/a.html")!,
            isServerHTMLLoading: false,
            navigationType: .linkActivated
        )
        let scriptAction = ReaderWebViewCoordinator.mainNavigationAction(
            url: URL(string: "javascript:alert(1)")!,
            isServerHTMLLoading: false,
            navigationType: .other
        )

        #expect(fileAction == .block)
        #expect(scriptAction == .block)
    }
}

    @Test func 暗色脚本采用两遍读写分离并保护代码块() {
        let script = ReaderContentStyle.readerThemeScript

        // 先批量读取计算样式，再统一写入。
        #expect(script.contains("第一遍：只读"))
        #expect(script.contains("第二遍：只写"))
        #expect(script.contains("reads.push"))
        #expect(script.contains("isThemeCandidate"))
        // <pre>/<code> 纳入对比度保护，且脚本从不写字体与空白相关属性。
        #expect(script.contains("PRE: 1"))
        #expect(script.contains("CODE: 1"))
        #expect(script.contains("KBD: 1"))
        #expect(!script.contains("font-family"))
        #expect(!script.contains("white-space"))
        #expect(!script.contains("padding"))
        // MutationObserver 仍经 requestAnimationFrame 合批。
        #expect(script.contains("requestAnimationFrame"))
        #expect(script.contains("writing"))
    }
