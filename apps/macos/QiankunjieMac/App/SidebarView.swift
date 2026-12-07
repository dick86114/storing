import QiankunjieAuth
import QiankunjieDesignSystem
import AppKit
import SwiftUI

struct SidebarView: View {
    @Bindable var model: AppModel
    let destinationSelection: Binding<AppDestination>
    /// 账号菜单里「关于」的动作。
    var onShowAbout: () -> Void = {}
    @Environment(\.qiankunjiePalette) private var palette
    @State private var showsAccountMenu = false
    @State private var showsCollectPopover = false
    @State private var isArchiveCategoriesExpanded = true
    @FocusState private var isSidebarFocused: Bool

    var body: some View {
        List(selection: destinationSelection) {
            Section("资料库") {
                ForEach(AppDestination.sidebarDestinations, id: \.self) { destination in
                    if destination == .archive {
                        SidebarArchiveCategoryGroup(
                            model: model,
                            isExpanded: $isArchiveCategoriesExpanded
                        )
                    } else {
                        sidebarRow(destination)
                    }
                }
            }

            Section("系统管理") {
                ForEach(
                    AppDestination.visibleUtilitySidebarDestinations(
                        isAdmin: model.user?.role == "admin"
                    ),
                    id: \.self
                ) { destination in
                    sidebarRow(destination)
                }
            }
        }
        .listStyle(.sidebar)
        .focused($isSidebarFocused)
        .background(palette.sidebarTint)
        .safeAreaInset(edge: .top) {
            topControls
        }
        .safeAreaInset(edge: .bottom) {
            bottomControls
        }
        .onAppear(perform: restoreSidebarFocusAfterShellRebuild)
    }

    /// 侧栏进入搜索或单栏布局时仍可能被重建，新列表不会自动继承第一响应者；
    /// 主动补回焦点可避免选中行先显示为非活动灰色。
    private func restoreSidebarFocusAfterShellRebuild() {
        Task { @MainActor in
            await Task.yield()
            guard NSApp.isActive else { return }
            isSidebarFocused = true
        }
    }

    @ViewBuilder
    private func sidebarRow(_ destination: AppDestination) -> some View {
        let isSelected = destinationSelection.wrappedValue == destination
            && !(destination == .archive && model.selectedCategoryID != nil)

        if isSelected {
            sidebarRowContent(destination, isSelected: isSelected)
                .tag(destination)
        } else {
            sidebarRowContent(destination, isSelected: isSelected)
                .foregroundStyle(palette.inkPrimary)
                .tag(destination)
        }
    }

    private func sidebarRowContent(
        _ destination: AppDestination,
        isSelected: Bool
    ) -> some View {
        HStack(spacing: 8) {
            sidebarIcon(destination, isSelected: isSelected)
                .frame(width: 18)

            // 显式展示文本，避免窄侧栏时 SwiftUI Label 隐藏栏目名。
            Text(destination.title)
                .lineLimit(1)

            Spacer(minLength: 0)

            if let count = destination.libraryView.flatMap({ model.libraryModel.count(for: $0) }) {
                Text("\(count)")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(palette.inkMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func sidebarIcon(
        _ destination: AppDestination,
        isSelected: Bool
    ) -> some View {
        SidebarDestinationIcon(destination: destination, isSelected: isSelected)
    }

    private var topControls: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                BrandAssetName.qiankunjieMark.image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 16, height: 16)
                    .accessibilityHidden(true)

                Text("乾坤戒")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.inkPrimary)

                Spacer(minLength: 8)

                topCollectButton
            }

            searchField
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(.clear)
    }

    private var bottomControls: some View {
        accountButton
            .popover(isPresented: $showsAccountMenu, arrowEdge: .bottom) {
                AccountMenuView(
                    user: model.user,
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
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
    }

    /// 顶部品牌行右侧的轻量采集入口，点击立即弹出，不做人为延迟或脉冲动画。
    private var topCollectButton: some View {
        Button {
            showsCollectPopover = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.accentGold)
                .frame(width: 24, height: 24)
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
        .popover(isPresented: $showsCollectPopover) {
            CollectQuickPopoverView(
                model: model.collectModel,
                onRequestLogin: {
                    showsCollectPopover = false
                    model.presentLogin()
                },
                onFinished: {
                    showsCollectPopover = false
                }
            )
        }
    }

    private var accountButton: some View {
        Button {
            showsAccountMenu = true
        } label: {
            HStack(spacing: 9) {
                accountAvatar

                VStack(alignment: .leading, spacing: 2) {
                    Text(model.user?.username ?? "未登录")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.inkPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(model.user == nil ? "登录以同步资料" : "乾坤戒账号")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.inkMuted)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.up")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(palette.inkMuted)
            }
            .padding(7)
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )
            .background {
                RoundedRectangle(
                    cornerRadius: QiankunjieRadius.card,
                    style: .continuous
                )
                .fill(palette.elevatedSurface.opacity(0.72))
                .overlay {
                    RoundedRectangle(
                        cornerRadius: QiankunjieRadius.card,
                        style: .continuous
                    )
                    .strokeBorder(palette.hairline)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .help("账号操作")
        .accessibilityLabel("账号操作")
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

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(palette.inkMuted)

            TextField("搜索文章", text: searchBinding)
                .textFieldStyle(.plain)
                .onSubmit(submitSearch)
                .accessibilityLabel("搜索关键词")

            if !model.libraryModel.searchDraft.isEmpty {
                Button {
                    clearSearch()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(palette.inkMuted)
                }
                .buttonStyle(QiankunjiePlainButtonStyle())
                .help("清除搜索")
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 32)
        .background(palette.elevatedSurface.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control, style: .continuous)
                .strokeBorder(palette.hairline)
        }
        .help("搜索文章")
    }

    private var searchBinding: Binding<String> {
        Binding(
            get: { model.libraryModel.searchDraft },
            set: { model.libraryModel.searchDraft = $0 }
        )
    }

    private func submitSearch() {
        model.submitLibrarySearch()
        reloadLibrary()
    }

    private func clearSearch() {
        model.clearLibrarySearch()
        reloadLibrary()
    }

    private func reloadLibrary() {
        Task {
            await model.libraryModel.load(reset: true)
        }
    }
}

private struct AccountMenuView: View {
    let user: AuthenticatedUser?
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

            if user == nil {
                menuButton("登录", systemImage: "person.badge.key", action: onLogin)
            }

            menuButton("关于", systemImage: "info.circle", action: onAbout)
        }
        .padding(6)
        .frame(width: 216)
        .background(palette.popoverSurface)
    }

    private func menuButton(
        _ title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: systemImage)
                    .font(.system(size: 13))
                    .frame(width: 18)

                Text(title)
                    .font(.system(size: 13))

                Spacer(minLength: 0)
            }
            .foregroundStyle(palette.inkPrimary)
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(QiankunjiePlainButtonStyle())
        .background {
            RoundedRectangle(cornerRadius: QiankunjieRadius.control)
                .fill(Color.clear)
        }
    }
}

/// 侧栏栏目图标：空心/实心随选中状态切换，只有「刚被选中」时跳动一次。
private struct SidebarDestinationIcon: View {
    let destination: AppDestination
    let isSelected: Bool
    @State private var bounceToken = 0

    var body: some View {
        Image(systemName: destination.selectedSystemImage(isSelected: isSelected))
            // 只有「变成激活」才做实心替换与弹跳；取消选中时图标瞬间变回空心，不做任何动画，
            // 否则上一个栏目也会跟着动一下。
            .contentTransition(isSelected ? .symbolEffect(.replace) : .identity)
            .symbolEffect(.bounce, options: .speed(1.35), value: bounceToken)
            .animation(isSelected ? .easeOut(duration: 0.16) : nil, value: isSelected)
            .onChange(of: isSelected) { _, newValue in
                // 取消选中不跳动，只有变成激活项才触发一次。
                if newValue {
                    bounceToken += 1
                }
            }
    }
}
