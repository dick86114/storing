import Foundation
import Testing
@testable import QiankunjieMac

struct InteractionTests {
    @Test func 全应用统一使用自定义按钮样式() throws {
        let repositoryRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let sourceRoot = repositoryRoot.appendingPathComponent("QiankunjieMac")
        let files = try FileManager.default.subpathsOfDirectory(atPath: sourceRoot.path)
            .filter { $0.hasSuffix(".swift") }

        var plainButtonFiles: [String] = []
        for relativePath in files {
            let source = try String(
                contentsOf: sourceRoot.appendingPathComponent(relativePath),
                encoding: .utf8
            )
            if source.contains(".buttonStyle(.plain)") {
                plainButtonFiles.append(relativePath)
            }
        }

        #expect(plainButtonFiles.isEmpty)
    }

    @Test func 交互层不再使用水波纹全局手型光标或缩放洗白() throws {
        let repositoryRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let interaction = try String(
            contentsOf: repositoryRoot.appendingPathComponent(
                "QiankunjieMac/DesignSystem/Interaction.swift"
            ),
            encoding: .utf8
        )
        let app = try String(
            contentsOf: repositoryRoot.appendingPathComponent(
                "QiankunjieMac/App/QiankunjieApp.swift"
            ),
            encoding: .utf8
        )

        #expect(!interaction.contains("InteractiveClickFeedbackView"))
        #expect(!interaction.contains("NSCursor.pointingHand"))
        #expect(!interaction.contains("AXUIElementCopyElementAtPosition"))
        #expect(!interaction.contains("scaleEffect"))
        #expect(!interaction.contains(".brightness("))
        #expect(!app.contains("AppInteractionCoordinator"))
    }

    @Test func 普通按钮使用柔和主题悬停底色() throws {
        let repositoryRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let interaction = try String(
            contentsOf: repositoryRoot.appendingPathComponent(
                "QiankunjieMac/DesignSystem/Interaction.swift"
            ),
            encoding: .utf8
        )

        #expect(interaction.contains("palette.subtleFill"))
        #expect(interaction.contains("QiankunjiePlainButtonStyle"))
        #expect(interaction.contains(".easeOut(duration: 0.16)"))
    }
}
