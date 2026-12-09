package com.idickies.storing.uilab

import com.idickies.storing.library.ArticleCard
import com.idickies.storing.library.ArticleCategory
import com.idickies.storing.library.ArticleDetail
import com.idickies.storing.library.DeepAnalysisAction
import com.idickies.storing.library.DeepAnalysisAiWriting
import com.idickies.storing.library.DeepAnalysisAiWritingSignal
import com.idickies.storing.library.DeepAnalysisArgument
import com.idickies.storing.library.DeepAnalysisFact
import com.idickies.storing.library.DeepAnalysisReport
import com.idickies.storing.library.DeepAnalysisReportRecord
import com.idickies.storing.library.DeepAnalysisSummary
import com.idickies.storing.library.DeepAnalysisViewpoint

internal object UiLabFixtures {
  private val parsed = DeepAnalysisSummary(hasDeepAnalysis = true, status = "succeeded", version = 1)
  private fun localCover(name: String) =
    "android.resource://${com.idickies.storing.BuildConfig.APPLICATION_ID}/drawable/$name"

  val library = listOf(
    ArticleCard(
      id = 1,
      title = "Orca 的 Bot，不是用来写代码的",
      source = "微信公众号",
      originalUrl = "https://mp.weixin.qq.com/s/orca-bot",
      coverImage = localCover("ui_lab_cover_orca"),
      author = "刘小排r",
      createdAt = "2026-12-03T07:33:00+08:00",
      aiSummary = "作者指出：Bot 定位是日报、工单分诊等外围协作，重代码应回到 Worktree。",
      aiTags = listOf("AI编程工具", "Worktree"),
      deepAnalysis = parsed,
    ),
    ArticleCard(
      id = 2,
      isUnread = true,
      title = "Google 开源前端审美 Skill 拆解：加上门槛后质感拉满",
      source = "少数派",
      originalUrl = "https://sspai.com/post/google-skill",
      author = "安卓开发之道",
      createdAt = "2026-12-06T21:51:00+08:00",
      aiSummary = "拆解版式比例、字体克制与自检清单，解释为什么加一道审美门槛反而更快。",
      aiTags = listOf("前端", "设计系统"),
      deepAnalysis = parsed,
    ),
    ArticleCard(
      id = 3,
      title = "NAS 家庭影音全自动刮削架构：一句话找片与入库",
      source = "少数派",
      originalUrl = "https://sspai.com/post/nas-media",
      coverImage = localCover("ui_lab_cover_design"),
      author = "可爱的LittleCherry",
      createdAt = "2026-12-05T19:20:00+08:00",
      aiSummary = "从命名规范到自动刮削，搭建一套一句话就能找片、入库的家庭影音流水线。",
      aiTags = listOf("NAS", "自动化"),
      deepAnalysis = parsed,
    ),
    ArticleCard(
      id = 4,
      title = "深入理解 Swift 6 并发隔离与跨平台同步模型",
      source = "少数派",
      originalUrl = "https://sspai.com/post/swift6",
      author = "码农手札",
      createdAt = "2026-12-04T14:15:00+08:00",
      aiSummary = "从 Sendable 检查到 Actor 边界划分，理解 Swift 6 并发模型在跨平台项目里的落地方式。",
      aiTags = listOf("Swift", "并发"),
    ),
  )

  /** 归档页夹具：全部已读、已归档，用于验证紧凑行不再保留 16dp 未读占位缩进。 */
  val archive = library.mapIndexed { index, card ->
    card.copy(isArchived = true, isUnread = false, id = 100 + index)
  }

  val categories = listOf(
    ArticleCategory(id = 1, name = "待整理", description = "AI 无法明确归类的文章会进入这里。", sortOrder = 0, isSystem = true, color = "#6B7088"),
    ArticleCategory(id = 2, name = "工作", description = "产品、协作与职业成长相关内容。", includeExamples = listOf("产品复盘", "团队协作"), sortOrder = 10, color = "#2F6A4F"),
    ArticleCategory(id = 3, name = "产品设计", description = "界面、交互与设计系统相关内容。", includeExamples = listOf("交互设计", "设计系统"), sortOrder = 20, color = "#536CCB"),
    ArticleCategory(id = 4, name = "技术", description = "工程实践与工具链。", includeExamples = listOf("Android", "架构"), sortOrder = 30, color = "#3E7C83"),
    ArticleCategory(id = 5, name = "旧分类", sortOrder = 40, isActive = false, color = "#9B7250"),
  )
  val categoryCounts = mapOf("1" to 12, "2" to 8, "3" to 5, "4" to 23, "5" to 0)

  const val readerTitle = "把真正重要的内容留下来：从稍后读到个人知识空间"
  const val readerSummary = "这是一段固定摘要，用来验证标题、摘要卡片、正文节奏、图片占位和操作栏在不同屏幕尺寸下的视觉表现。"
  val readerBody = """
    阅读体验并不是把网页直接嵌进手机屏幕。它需要在保存原始内容和提升移动端可读性之间找到边界。

    在 UI Lab 中，正文、摘要、任务和分享页面都使用固定夹具，因此每次截图都可复现，不受真实服务端数据、网络状态或采集进度影响。

    后续设计评审会在这里完成浅色、深色、空态、加载态、长内容和失败态的视觉验证，再进入真实资料库和小米 / 澎湃 OS 真机验收。
  """.trimIndent()

  val deepAnalysisArticle = ArticleDetail(
    id = 9002,
    title = readerTitle,
    source = "少数派",
    author = "少数派",
    originalUrl = "https://sspai.com/post/deep-analysis-reader",
    publishTime = "2026-12-06T13:51:00Z",
    aiSummary = readerSummary,
    aiTags = listOf("阅读", "产品设计"),
    deepAnalysis = com.idickies.storing.library.DeepAnalysisSummary(
      hasDeepAnalysis = true,
      status = "succeeded",
      version = 2,
      generatedAt = "2026-12-07T09:20:00Z",
    ),
  )

  val deepAnalysisReport = DeepAnalysisReport(
    executiveSummary = "文章主张移动端阅读器应把注意力还给正文：用克制的排版、稳定的内容结构和原生操作层，替代把桌面网页直接缩小的做法。",
    coreArguments = listOf(
      DeepAnalysisArgument(
        claim = "移动阅读的价值来自稳定的正文结构",
        evidence = "作者以图片、引用、表格和长链接为例，说明移动约束应只解决阅读问题。",
        quoteAnchor = "正文第一节",
      ),
      DeepAnalysisArgument(
        claim = "操作层不应打断注意力",
        evidence = "底部操作栏与进度条被描述为轻量壳层，而不是正文的一部分。",
        quoteAnchor = "正文第三节",
      ),
    ),
    reasoningChain = listOf(
      "先承认采集保存的是原网页结构，而不是重新创作内容。",
      "再指出桌面横向布局在手机上会造成溢出，需要移动端约束。",
      "最后把约束限定在排版与操作层，避免改写作者表达。",
    ),
    keyFacts = listOf(
      DeepAnalysisFact(fact = "正文包含图片、引用、表格和外部链接四类结构。", basis = "source", quoteAnchor = "正文示例"),
      DeepAnalysisFact(fact = "固定夹具不访问真实账号或线上正文。", basis = "source"),
    ),
    viewpoints = listOf(
      DeepAnalysisViewpoint(stance = "support", summary = "克制排版更利于长文阅读", reasoning = "把注意力留给正文，减少壳层干扰。"),
      DeepAnalysisViewpoint(stance = "conditional", summary = "约束应有边界", reasoning = "只处理溢出与可读性，不改写作者表达。"),
      DeepAnalysisViewpoint(stance = "oppose", summary = "泛化约束可能误伤长文", reasoning = "需要结合文章来源与读者目标判断。"),
    ),
    risks = listOf("过度简化可能损失原网页的重要结构。", "外链与表格仍需保留可操作性。"),
    actions = listOf(
      DeepAnalysisAction(action = "先检查正文首屏的标题、封面与摘要层级。", condition = "适用于长文阅读器评审。"),
      DeepAnalysisAction(action = "再验证外链只在真实点击时跳出。", condition = "适用于 WebView 阅读器回归。"),
    ),
    questions = listOf("移动端约束如何在不改写作者表达的前提下保持稳定？"),
    readingPath = listOf("从标题与摘要建立预期", "进入正文结构示例", "回到操作层与阅读进度"),
    aiWriting = DeepAnalysisAiWriting(
      score = 62,
      summary = "文本结构清晰、段落节奏均匀，存在少量模板化过渡句，但不能据此判断作者身份。",
      signals = listOf(
        DeepAnalysisAiWritingSignal(label = "结构均匀", detail = "段落长度和过渡方式较为一致。", leaning = "ai"),
        DeepAnalysisAiWritingSignal(label = "具体例证", detail = "包含可核对的图片、表格与引用。", leaning = "human"),
      ),
    ),
  )

  val deepAnalysisRecord = DeepAnalysisReportRecord(
    version = 2,
    reportJson = deepAnalysisReport,
    providerSnapshot = "deepseek",
    modelSnapshot = "deepseek-chat",
    promptTokens = 1820,
    completionTokens = 640,
    totalTokens = 2460,
    durationMs = 18400,
    generatedAt = "2026-12-07T09:20:00Z",
  )

  val posterArticle = ArticleDetail(
    id = 240,
    title = "炸裂！5.5k Star anydoc 一锅端，Word、PPT、Excel、PDF",
    author = "小华",
    source = "公众号",
    coverImage = "https://images.unsplash.com/photo-1515879218367-8466d910aaa4?auto=format&fit=crop&w=1200&q=85",
    publishTime = "2026-08-07T15:59:00Z",
    aiSummary = "一个统一处理 Word、PPT、Excel 与 PDF 的开源工具，适合需要在多种文档格式间转换、提取和整理内容的工作流。这里使用更长的固定摘要验证内容不会进入底部二维码区域。",
    isPublished = true,
  )
}
