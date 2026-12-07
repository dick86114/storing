import Combine
import QiankunjieAuth
import QiankunjieDesignSystem
import AppKit
import SwiftUI

extension Notification.Name {
    /// 欢迎页等位置复用同一个快速采集浮窗。
    static let qiankunjieOpenCollect = Notification.Name("qiankunjie.openCollect")
    static let qiankunjieToggleFavorite = Notification.Name("qiankunjie.toggleFavorite")
    static let qiankunjieArchiveArticle = Notification.Name("qiankunjie.archiveArticle")
    static let qiankunjieRefetchArticle = Notification.Name("qiankunjie.refetchArticle")
}

/// 侧栏导航选中态的唯一来源：所有栏目、归档主行和分类行共用同一套实心填充、
/// 描边、前景色与 160ms easeOut 动效，避免出现只变色不实心或部分项无动效。
enum SidebarSelectionStyle {
    static let animationDuration: TimeInterval = 0.16

    static func fill(_ palette: ResolvedThemePalette) -> Color {
        palette.accentSoftPill
    }

    static func border(_ palette: ResolvedThemePalette) -> Color {
        palette.accentBorder
    }

    static func foreground(_ palette: ResolvedThemePalette) -> Color {
        palette.accentGold
    }
}

struct SidebarView: View {
    @Bindable var model: AppModel
    let destinationSelection: Binding<AppDestination>
    let readingActivity: ReadingActivityStore
    /// 账号菜单里「关于」的动作。
    var onShowAbout: () -> Void = {}
    var onToggleSidebar: () -> Void = {}
    @Environment(\.qiankunjiePalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsAccountMenu = false
    @State private var isArchiveCategoriesExpanded = true

    var body: some View {
        VStack(spacing: 0) {
            windowTrafficLightSpacer
            brandHeader

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    sectionHeader("资料库")

                    ForEach(AppDestination.sidebarDestinations, id: \.self) { destination in
                        if destination == .archive {
                            SidebarArchiveCategoryGroup(
                                model: model,
                                selectedDestination: destinationSelection.wrappedValue,
                                selectedCategoryID: destinationSelection.wrappedValue == .archive
                                    ? model.selectedCategoryID
                                    : nil,
                                isExpanded: $isArchiveCategoriesExpanded
                            )
                        } else {
                            sidebarRow(destination)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.hidden)

            if model.settingsModel.showMomentumRing {
                momentumCard
                    .padding(.horizontal, 10)
                    .padding(.top, 6)
                    .padding(.bottom, 8)
            }

            footer
        }
        .onChange(of: model.libraryModel.articles, initial: true) { _, _ in
            model.syncDeepAnalysisSidebarCount()
        }
        .onChange(of: model.libraryModel.isLoading) { _, _ in
            model.syncDeepAnalysisSidebarCount()
        }
        .background {
            ZStack {
                Rectangle()
                    .fill(.regularMaterial)
                Rectangle()
                    .fill(palette.sidebarTint)
            }
            .ignoresSafeArea()
        }
    }

    // MARK: - Brand

    /// 预留红黄绿交通灯安全顶距并提供侧栏收起与窗体拖拽区域。
    private var windowTrafficLightSpacer: some View {
        HStack {
            Spacer(minLength: 0)

            Button(action: onToggleSidebar) {
                Image(systemName: "sidebar.left")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.inkMuted)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(QiankunjiePlainButtonStyle())
            .help("隐藏侧栏")
            .accessibilityLabel("隐藏侧栏")
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(MainWindowDragArea())
    }

    private var brandHeader: some View {
        HStack(spacing: 9) {
            BrandAssetName.brandLogo.image
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 28)
                .accessibilityLabel(BrandAssetName.brandLogo.accessibilityLabel)

            VStack(alignment: .leading, spacing: 1) {
                Text("乾坤戒")
                    .font(.system(size: 14.5, weight: .bold))
                    .tracking(-0.2)
                    .foregroundStyle(palette.inkPrimary)
                Text("秘境手札")
                    .font(.system(size: 10.5, weight: .medium))
                    .tracking(0.6)
                    .foregroundStyle(palette.accentGold.opacity(0.9))
            }

            Spacer(minLength: 8)

            topCollectButton
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(MainWindowDragArea())
    }

    /// 顶部品牌行右侧的轻量采集入口，点击立即弹出，不做人为延迟或脉冲动画。
    private var topCollectButton: some View {
        Button {
            NotificationCenter.default.post(name: .qiankunjieOpenCollect, object: nil)
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(palette.accentGold)
                .frame(width: 27, height: 27)
                .background(
                    palette.accentSoftPill,
                    in: RoundedRectangle(
                        cornerRadius: QiankunjieRadius.control,
                        style: .continuous
                    )
                )
                .overlay {
                    RoundedRectangle(
                        cornerRadius: QiankunjieRadius.control,
                        style: .continuous
                    )
                    .strokeBorder(palette.accentBorder, lineWidth: 1)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .help("采集（⌥⌘S）")
        .accessibilityLabel("采集")
    }

    // MARK: - Navigation

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(palette.inkMuted)
            .padding(.horizontal, 9)
            .padding(.top, 12)
            .padding(.bottom, 5)
    }

    @ViewBuilder
    private func sidebarRow(_ destination: AppDestination) -> some View {
        let isSelected = destinationSelection.wrappedValue == destination

        Button {
            destinationSelection.wrappedValue = destination
        } label: {
            HStack(spacing: 8) {
                Image(systemName: destination.selectedSystemImage(isSelected: isSelected))
                    .frame(width: 16)
                    // 所有栏目统一用柔和的实心/空心淡入淡出，避免只有部分图标弹跳。
                    .contentTransition(.opacity)

                Text(destination.title)
                    .lineLimit(1)

                Spacer(minLength: 0)

                if let count = sidebarCount(for: destination) {
                    Text("\(count)")
                        .font(.system(size: 11.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? palette.accentGold : palette.inkMuted)
                }
            }
            .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
            .foregroundStyle(
                isSelected ? SidebarSelectionStyle.foreground(palette) : palette.inkSecondary
            )
            .padding(.horizontal, 9)
            .frame(height: 32)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(
                    cornerRadius: QiankunjieRadius.control,
                    style: .continuous
                )
                .fill(isSelected ? SidebarSelectionStyle.fill(palette) : .clear)
            }
            .overlay {
                // 描边常驻挂载，只动画颜色，避免选中瞬间插入/销毁造成硬切闪烁。
                RoundedRectangle(
                    cornerRadius: QiankunjieRadius.control,
                    style: .continuous
                )
                .strokeBorder(
                    isSelected ? SidebarSelectionStyle.border(palette) : Color.clear
                )
            }
            .contentShape(Rectangle())
            .animation(
                reduceMotion ? nil : .easeOut(duration: SidebarSelectionStyle.animationDuration),
                value: isSelected
            )
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func sidebarCount(for destination: AppDestination) -> Int? {
        if destination == .deepAnalysis {
            return model.isAuthenticated ? model.knownDeepAnalysisCount : nil
        }
        return destination.libraryView.flatMap { model.libraryModel.count(for: $0) }
    }

    // MARK: - Momentum

    private var momentumCard: some View {
        let today = readingActivity.todayReadCount
        let streak = readingActivity.streakDays
        let goal = 5.0

        return HStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(palette.hairlineStrong, lineWidth: 3)
                Circle()
                    .trim(from: 0, to: min(1, max(0.02, Double(today) / goal)))
                    .stroke(
                        LinearGradient(
                            colors: [palette.accentGoldDeep, palette.accentGold],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                Text("\(min(today, 99))")
                    .font(.system(size: 10, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.accentGold)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text("今日阅历")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.inkPrimary)
                Text("连续 \(streak) 天 · 已阅 \(today) 篇")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.inkMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 10)
        .background(palette.aiGlowWash)
        .background(palette.accentSoftPill.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.card, style: .continuous)
                .strokeBorder(palette.accentBorder, lineWidth: 1)
        }
        .overlay(alignment: .top) {
            LinearGradient(
                colors: [.clear, palette.goldShimmer, .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1)
            .padding(.horizontal, 14)
        }
        .padding(.horizontal, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("今日阅历，连续 \(streak) 天，已阅 \(today) 篇")
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 2) {
            Rectangle()
                .fill(palette.hairline)
                .frame(height: 1)
                .padding(.bottom, 6)

            HStack(spacing: 5) {
                Circle()
                    .fill(palette.accentJade)
                    .frame(width: 6, height: 6)
                    .shadow(color: palette.accentJade.opacity(0.55), radius: 3)
                Text(model.isAuthenticated ? "已同步 · 刚刚" : "本地模式")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.inkMuted)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .padding(.top, 7)
            .padding(.bottom, 2)

            accountButton
                .padding(.top, 6)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
        .background(.clear)
    }

    private var accountButton: some View {
        Button {
            showsAccountMenu = true
        } label: {
            HStack(spacing: 9) {
                accountAvatar

                VStack(alignment: .leading, spacing: 2) {
                    Text(model.user?.username ?? "未登录")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(palette.inkPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(model.user == nil ? "登录以同步资料" : "乾坤戒账号")
                        .font(.system(size: 10.5))
                        .foregroundStyle(palette.inkMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.up")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(palette.inkMuted)
            }
            .padding(7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(
                    cornerRadius: QiankunjieRadius.control,
                    style: .continuous
                )
                .fill(palette.subtleFill)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .help("账号操作")
        .accessibilityLabel("账号操作")
        .popover(isPresented: $showsAccountMenu, arrowEdge: .top) {
            AccountMenuView(
                user: model.user,
                showsCollectFailureDot: model.hasUnresolvedFailedCollectJobs,
                onCollectHistory: {
                    showsAccountMenu = false
                    destinationSelection.wrappedValue = .collectHistory
                },
                onSettings: {
                    showsAccountMenu = false
                    destinationSelection.wrappedValue = .settings
                },
                onLogin: {
                    showsAccountMenu = false
                    model.presentLogin()
                },
                onAbout: {
                    showsAccountMenu = false
                    onShowAbout()
                }
            )
        }
    }

    private var accountAvatar: some View {
        Circle()
            .fill(palette.accentSoftPill)
            .frame(width: 26, height: 26)
            .overlay {
                if let user = model.user {
                    Text(String(user.username.prefix(1)).uppercased())
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.accentGold)
                } else {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: 15))
                        .foregroundStyle(palette.accentGold)
                }
            }
    }
}

private struct AccountMenuView: View {
    let user: AuthenticatedUser?
    var showsCollectFailureDot = false
    let onCollectHistory: () -> Void
    let onSettings: () -> Void
    let onLogin: () -> Void
    let onAbout: () -> Void
    @Environment(\.qiankunjiePalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Circle()
                    .fill(palette.accentSoftPill)
                    .frame(width: 34, height: 34)
                    .overlay {
                        if let user {
                            Text(String(user.username.prefix(1)).uppercased())
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(palette.accentGold)
                        } else {
                            Image(systemName: "person.crop.circle")
                                .font(.system(size: 19))
                                .foregroundStyle(palette.accentGold)
                        }
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(user?.username ?? "未登录")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.inkPrimary)
                        .lineLimit(1)

                    Text(user == nil ? "登录后可同步文章" : "乾坤戒账号")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.inkMuted)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)

            Divider()
                .padding(.vertical, 4)

            menuButton(
                "采集历史",
                systemImage: "clock.arrow.circlepath",
                shortcut: nil,
                showsFailureDot: showsCollectFailureDot,
                action: onCollectHistory
            )

            menuButton(
                "设置",
                systemImage: "gearshape",
                shortcut: "⌘,",
                action: onSettings
            )

            if user == nil {
                menuButton("登录", systemImage: "person.badge.key", action: onLogin)
            }

            Divider()
                .padding(.vertical, 4)

            menuButton("关于", systemImage: "info.circle", action: onAbout)
        }
        .padding(6)
        .frame(width: 224)
        .background(palette.popoverSurface)
    }

    private func menuButton(
        _ title: String,
        systemImage: String,
        shortcut: String? = nil,
        showsFailureDot: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: systemImage)
                    .font(.system(size: 13))
                    .frame(width: 18)

                Text(title)
                    .font(.system(size: 13))
                    .lineLimit(1)

                Spacer(minLength: 8)

                if showsFailureDot {
                    Circle()
                        .fill(palette.semanticError)
                        .frame(width: 6, height: 6)
                        .shadow(color: palette.semanticError.opacity(0.6), radius: 3)
                        .accessibilityLabel("有采集失败任务")
                }

                if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(palette.inkMuted)
                }
            }
            .foregroundStyle(palette.inkPrimary)
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
    }
}
