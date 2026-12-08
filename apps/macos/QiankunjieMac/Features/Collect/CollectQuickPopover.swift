import AppKit
import QiankunjieCollect
import QiankunjieDesignSystem
import SwiftUI

/// 采集历史等次级入口的快速采集弹窗；与菜单栏面板共用同一张 490pt 卡片。
struct CollectQuickPopoverView: View {
    @Bindable var model: CollectModel
    /// 未登录时点击「登录」：关闭弹窗并打开登录面板。
    var onRequestLogin: () -> Void = {}
    /// 提交成功后关闭弹窗。
    var onFinished: () -> Void = {}
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        QuickCollectCard(
            model: model,
            authModel: nil,
            onRequestLogin: onRequestLogin,
            onFinished: onFinished,
            showsBorder: false,
            onClose: onFinished
        )
        .background(palette.popoverSurface)
    }
}
