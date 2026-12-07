#if DEBUG
import QiankunjieLibrary
import QiankunjieCore
import QiankunjieDesignSystem
import QiankunjieReader
import SwiftUI

/// 任务行的可用动作只由固定夹具状态推导，UI Lab 中的按钮不会访问真实仓储。
struct UILabTaskActionAvailability: Equatable, Sendable {
    let canOpenArticle: Bool
    let canRetry: Bool
    let canDelete: Bool
}

enum UILabAppearance: String, Sendable {
    case light
    case dark

    var colorScheme: ColorScheme {
        switch self {
        case .light: .light
        case .dark: .dark
        }
    }

    static func commandLineColorScheme(arguments: [String] = CommandLine.arguments) -> ColorScheme? {
        guard
            let index = arguments.firstIndex(of: "--ui-lab-appearance"),
            arguments.indices.contains(index + 1),
            let appearance = UILabAppearance(rawValue: arguments[index + 1])
        else {
            return nil
        }
        return appearance.colorScheme
    }
}

/// UI Lab 专用的主题选择参数，便于分别截图两套主题。
enum UILabTheme: String, Sendable {
    case classicJade = "classic-jade"
    case obsidianGold = "obsidian-gold"

    var style: AppThemeStyle {
        switch self {
        case .classicJade: .classicJade
        case .obsidianGold: .obsidianGold
        }
    }

    static func commandLineStyle(arguments: [String] = CommandLine.arguments) -> AppThemeStyle {
        guard
            let index = arguments.firstIndex(of: "--ui-lab-theme"),
            arguments.indices.contains(index + 1),
            let theme = UILabTheme(rawValue: arguments[index + 1])
        else {
            return .classicJade
        }
        return theme.style
    }
}

/// UI Lab 仅服务 Debug 视觉验收；Release 构建不包含这些类型和入口。
enum UILabScenario: String, CaseIterable, Hashable, Identifiable, Sendable {
    case login
    case library
    case deepAnalysisLibrary = "deep-analysis-library"
    case empty
    case loading
    case offline
    case reader
    case readerWelcome = "reader-welcome"
    case deepAnalysisConfirmation = "deep-analysis-confirmation"
    case deepAnalysisReport = "deep-analysis-report"
    case deepAnalysisWorkspace = "deep-analysis-workspace"
    case deepAnalysisInline = "deep-analysis-inline"
    case collect
    case commandPalette = "command-palette"
    case tasks
    case collectFailure = "collect-failure"
    case settings
    case aiSettings = "ai-settings"
    case update
    case updateNotice = "update-notice"
    case currentVersion = "current-version"
    case categoryPicker = "category-picker"
    case categoryManagement = "category-management"
    case readerCategoryUnavailable = "reader-category-unavailable"
    case categoryCreateCancel = "category-create-cancel"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .login: "登录"
        case .library: "三栏资料库"
        case .deepAnalysisLibrary: "深度解析栏目"
        case .empty: "空态"
        case .loading: "加载"
        case .offline: "离线"
        case .reader: "阅读器"
        case .readerWelcome: "欢迎画布"
        case .deepAnalysisConfirmation: "深度报告确认"
        case .deepAnalysisReport: "深度报告预览"
        case .deepAnalysisWorkspace: "三栏深度报告"
        case .deepAnalysisInline: "深度报告内嵌"
        case .collect: "快速采集"
        case .commandPalette: "命令与搜索"
        case .tasks: "任务"
        case .collectFailure: "采集失败诊断"
        case .settings: "设置"
        case .aiSettings: "AI 模型设置"
        case .update: "更新"
        case .updateNotice: "更新完成"
        case .currentVersion: "当前版本更新"
        case .categoryPicker: "分类选择器"
        case .categoryManagement: "分类管理"
        case .readerCategoryUnavailable: "阅读器分类失效"
        case .categoryCreateCancel: "创建分类取消"
        }
    }

    static func commandLineScenario(arguments: [String]) -> UILabScenario? {
        guard
            let index = arguments.firstIndex(of: "--ui-lab"),
            arguments.indices.contains(index + 1)
        else { return nil }

        return UILabScenario(rawValue: arguments[index + 1])
    }

    static func fromCommandLine(arguments: [String] = CommandLine.arguments) -> UILabScenario? {
        commandLineScenario(arguments: arguments)
    }

    static func taskActionAvailability(for job: CollectJob) -> UILabTaskActionAvailability {
        UILabTaskActionAvailability(
            canOpenArticle: job.status == "completed" && job.articleId != nil,
            canRetry: job.status == "failed",
            canDelete: job.isTerminal
        )
    }
}

@MainActor
struct UILabRootView: View {
    let scenario: UILabScenario
    private let themeStyle: AppThemeStyle
    @State private var stateLibraryModel: LibraryModel?
    @State private var presentationMode: ArticleListPresentationMode = .compactList
    @State private var selectedCollectJobID: Int?
    @Environment(\.colorScheme) private var colorScheme

    init(scenario: UILabScenario) {
        self.scenario = scenario
        self.themeStyle = UILabTheme.commandLineStyle()
        _selectedCollectJobID = State(
            initialValue: scenario == .collectFailure ? UILabFixtures.failedCollectJobID : nil
        )
    }

    var body: some View {
        let resolvedColorScheme = UILabAppearance.commandLineColorScheme() ?? colorScheme
        let palette = ResolvedThemePalette.resolve(
            style: themeStyle,
            colorScheme: resolvedColorScheme
        )
        let content = Group {
            switch scenario {
            case .login:
                LoginView(
                    authModel: UILabFixtures.authModel,
                    onAuthenticated: {}
                )
            case .library:
                library
            case .deepAnalysisLibrary:
                library
                    .onAppear {
                        UILabFixtures.appModel.selectDestination(.deepAnalysis)
                    }
            case .empty:
                productionLibrary(.empty)
            case .loading:
                productionLibrary(.loading)
            case .offline:
                productionLibrary(.offline)
            case .reader:
                reader(networkClient: UILabFixtures.readerDeepAnalysisClient)
            case .readerWelcome:
                ReaderWelcomeView(
                    pendingCount: 12,
                    lastRead: UILabFixtures.readingActivity.lastRead,
                    onOpenLastRead: { _ in },
                    onCollect: {},
                    onSearch: {},
                    onCollectHistory: {},
                    onOpenSettings: {}
                )
            case .deepAnalysisConfirmation:
                reader(showsDeepAnalysisConfirmation: true)
            case .deepAnalysisReport:
                DeepAnalysisInspector.Root(
                    record: UILabFixtures.deepAnalysisRecord,
                    summary: UILabFixtures.deepAnalysisSummary,
                    article: UILabFixtures.deepAnalysisArticle,
                    offline: false,
                    onClose: {},
                    onGenerate: {},
                    onRetry: {},
                    onDelete: {}
                )
            case .deepAnalysisWorkspace:
                deepAnalysisWorkspace
            case .deepAnalysisInline:
                reader(
                    networkClient: UILabFixtures.readerDeepAnalysisClient,
                    showsDeepAnalysisReport: true
                )
            case .collect:
                QuickCollectCard(
                    model: UILabFixtures.collectModel,
                    authModel: UILabFixtures.authModel,
                    readsSystemClipboard: false,
                    initialURL: "https://mp.weixin.qq.com/s/uilab-collect"
                )
            case .commandPalette:
                CommandPaletteOverlay(
                    searchModel: UILabFixtures.paletteSearchModel,
                    commands: [
                        CommandPaletteCommand(
                            id: "collect",
                            title: "快速采集",
                            subtitle: "粘贴链接收纳入戒",
                            systemImage: "plus.rectangle.on.rectangle",
                            shortcut: "⌥⌘S",
                            action: {}
                        ),
                        CommandPaletteCommand(
                            id: "theme",
                            title: "切换主题",
                            subtitle: "黛青墨玉 / 星曜鎏金",
                            systemImage: "paintpalette",
                            shortcut: "F",
                            action: {}
                        ),
                        CommandPaletteCommand(
                            id: "appearance",
                            title: "切换深浅色",
                            subtitle: "浅色 / 深色",
                            systemImage: "circle.lefthalf.filled",
                            shortcut: "T",
                            action: {}
                        ),
                        CommandPaletteCommand(
                            id: "focus",
                            title: "专注模式",
                            subtitle: "隐藏侧栏与列表",
                            systemImage: "arrow.up.left.and.arrow.down.right",
                            shortcut: "⌘\\",
                            action: {}
                        ),
                        CommandPaletteCommand(
                            id: "settings",
                            title: "打开外观设置",
                            subtitle: "外观与主题",
                            systemImage: "gearshape",
                            shortcut: "⌘,",
                            action: {}
                        ),
                    ],
                    initialQuery: "macOS",
                    onSelectArticle: { _ in },
                    onClose: {}
                )
            case .tasks, .collectFailure:
                tasks
            case .settings:
                SettingsView(
                    model: UILabFixtures.appModel,
                    menuBarController: nil,
                    onLogin: {},
                    updateCheckRequestID: 0
                )
            case .aiSettings:
                AiSettingsView(previewModel: UILabFixtures.aiSettingsModel)
            case .update:
                UpdateAndAboutSettingsPanel(
                    updateCheckRequestID: 1,
                    updateService: UILabFixtures.updateService,
                    updateDefaults: UILabFixtures.preferences
                )
            case .updateNotice:
                UpdateCompletionNoticeView(
                    notice: UILabFixtures.updateCompletionNotice,
                    presentation: .updateCompleted,
                    onOpenFullNotes: {},
                    onDismiss: {}
                )
            case .currentVersion:
                UpdateCompletionNoticeView(
                    notice: UILabFixtures.currentVersionNotice,
                    presentation: .currentVersion,
                    loadNotes: { @Sendable in
                        await MainActor.run { UILabFixtures.refreshedCurrentVersionNotes }
                    },
                    onOpenFullNotes: {},
                    onDismiss: {}
                )
            case .categoryPicker:
                UILabCategoryPickerScene()
            case .categoryManagement:
                CategoryManagementView(catalog: UILabFixtures.categoryCatalog)
            case .readerCategoryUnavailable:
                readerCategoryUnavailable
            case .categoryCreateCancel:
                CategoryManagementView(catalog: UILabFixtures.categoryCreateCancelCatalog)
            }
        }

        QiankunjieTheme(style: themeStyle, colorScheme: resolvedColorScheme) {
            content
                .frame(minWidth: 960, minHeight: 620)
                .background(palette.canvasBackground)
                .foregroundStyle(palette.inkPrimary)
                .preferredColorScheme(UILabAppearance.commandLineColorScheme())
                .navigationTitle("UI Lab · \(scenario.displayName)")
        }
    }

    private var tasks: some View {
        let model = UILabFixtures.collectModel
        let selectedJob = model.jobs.first { $0.id == selectedCollectJobID }
        return LibraryWorkspaceView(overrideWidth: nil, onCommitWidth: { _ in }) {
            CollectHistoryView(
                model: model,
                onSelectJob: { selectedCollectJobID = $0.id },
                selectedArticleID: selectedJob?.articleId,
                selectedFailedJobID: selectedJob?.status == "failed" ? selectedJob?.id : nil
            )
        } reader: {
            if let selectedJob, selectedJob.status == "failed" {
                CollectFailureDetailView(
                    job: selectedJob,
                    isRetrying: model.mutatingJobIDs.contains(selectedJob.id),
                    onRetry: {
                        Task { await model.retry(jobID: selectedJob.id) }
                    },
                    onClose: { selectedCollectJobID = nil }
                )
                .id(selectedJob.id)
            } else {
                ContentUnavailableView("请选择采集任务", systemImage: "clock")
            }
        }
        .task { await model.refreshJobs() }
    }

    private var library: some View {
        libraryWorkspace {
            reader
        }
    }

    private var deepAnalysisWorkspace: some View {
        libraryWorkspace {
            reader(
                networkClient: UILabFixtures.readerDeepAnalysisClient,
                showsDeepAnalysisReport: true
            )
        }
    }

    private func libraryWorkspace<Detail: View>(
        @ViewBuilder detail: () -> Detail
    ) -> some View {
        NavigationSplitView {
            SidebarView(
                model: UILabFixtures.appModel,
                destinationSelection: Binding(
                    get: { UILabFixtures.appModel.destination },
                    set: { UILabFixtures.appModel.selectDestination($0) }
                ),
                readingActivity: UILabFixtures.readingActivity
            )
            .navigationSplitViewColumnWidth(min: 196, ideal: 220, max: 260)
        } content: {
            CompactArticleListView(
                model: UILabFixtures.appModel.libraryModel,
                categoryCatalog: UILabFixtures.categoryCatalog,
                readingActivity: UILabFixtures.readingActivity,
                selectedCategoryID: UILabFixtures.appModel.selectedCategoryID,
                onSelectCategory: { UILabFixtures.appModel.selectCategory($0) },
                selection: .constant(UILabFixtures.article.id),
                presentationMode: $presentationMode,
                listTitle: UILabFixtures.appModel.destination == .deepAnalysis
                    ? "深度解析"
                    : UILabFixtures.appModel.destination.title,
                contentFilter: UILabFixtures.appModel.destination == .deepAnalysis
                    ? .deepAnalysis
                    : .all
            )
            .task {
                await UILabFixtures.libraryModel.load(reset: true)
            }
            .navigationSplitViewColumnWidth(min: 300, ideal: 360, max: 460)
        } detail: {
            detail()
        }
        .navigationSplitViewStyle(.balanced)
        .task {
            UILabFixtures.appModel.collectModel.prepareUser(userID: UILabFixtures.user.id)
            await UILabFixtures.appModel.collectModel.refreshJobs()
            await UILabFixtures.categoryCatalog.load()
        }
    }

    private var reader: some View {
        reader(networkClient: UILabFixtures.readerClient)
    }

    private var readerCategoryUnavailable: some View {
        reader(networkClient: UILabFixtures.readerCategoryUnavailableClient)
    }

    private func reader(
        networkClient: any ReaderNetworkClient = UILabFixtures.readerClient,
        showsDeepAnalysisConfirmation: Bool = false,
        showsDeepAnalysisReport: Bool = false
    ) -> some View {
            ReaderPaneView(
                selection: ReaderSelection(
                    articleID: UILabFixtures.article.id,
                    publicID: nil,
                    isGuest: false
                ),
                userID: UILabFixtures.user.id,
                categoryCatalog: UILabFixtures.categoryCatalog,
                appFont: .standard,
                readerContentWidth: .normal,
                positionStore: UILabFixtures.appModel.readerPositionStore,
                articleCache: UILabFixtures.appModel.readerArticleCache,
                webCache: UILabFixtures.appModel.readerWebCache,
                networkClient: networkClient,
                readingActivity: UILabFixtures.readingActivity,
                breadcrumbTitle: "收件箱",
                inboxCount: 12,
                onClose: {},
                onLibraryDidChange: {},
                showsDeepAnalysisConfirmationOnAppear: showsDeepAnalysisConfirmation,
                showsDeepAnalysisReportOnAppear: showsDeepAnalysisReport
            )
    }

    private func productionLibrary(_ state: FixtureLibraryState) -> some View {
        Group {
            if let model = stateLibraryModel {
                CompactArticleListView(
                    model: model,
                    categoryCatalog: UILabFixtures.categoryCatalog,
                    readingActivity: UILabFixtures.readingActivity,
                    selectedCategoryID: nil,
                    onSelectCategory: { _ in },
                    selection: .constant(nil),
                    presentationMode: $presentationMode
                )
            } else {
                let model = UILabFixtures.libraryModel(for: state)
                CompactArticleListView(
                    model: model,
                    categoryCatalog: UILabFixtures.categoryCatalog,
                    readingActivity: UILabFixtures.readingActivity,
                    selectedCategoryID: nil,
                    onSelectCategory: { _ in },
                    selection: .constant(nil),
                    presentationMode: $presentationMode
                )
                    .onAppear { stateLibraryModel = model }
            }
        }
        .task {
            if stateLibraryModel == nil {
                stateLibraryModel = UILabFixtures.libraryModel(for: state)
            }
            await stateLibraryModel?.load(reset: true)
        }
    }
}

@MainActor
private struct UILabCategoryPickerScene: View {
    @State private var model: CategoryPickerModel
    @Environment(\.colorScheme) private var colorScheme

    init() {
        _model = State(initialValue: CategoryPickerModel(
            catalog: UILabFixtures.categoryCatalog,
            selectedCategoryID: 3,
            targetCount: 3
        ))
    }

    var body: some View {
        CategoryPickerContent(
            model: model,
            title: "归档到哪里？",
            subtitle: "分类只用于归档文章。选择分类后，文章会移入「归档」；也可以让 AI 判断。",
            onSelectCategory: { category in
                分类结果(for: category)
            },
            onSelectAI: {
                .failure(message: "网络连接失败，请检查网络后重试")
            },
            onDismiss: {}
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(QiankunjieColors.surfaceVariant(for: colorScheme))
    }

    /// 固定场景用不同分类触发成功与部分成功，便于人工检查完整文案和布局。
    private func 分类结果(for category: ArticleCategory) -> CategoryAssignmentOutcome {
        if category.name == "生活" || category.name == "项目复盘" {
            return .partial(
                succeededCount: 1,
                skippedCount: 1,
                failedCount: 1,
                message: "成功 1 篇，跳过 1 篇，失败 1 篇；1 篇文章已被其他操作锁定，请稍后重试"
            )
        }
        return .success(succeededCount: 3, skippedCount: 0)
    }
}
#endif
