package com.idickies.storing.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.AdminPanelSettings
import androidx.compose.material.icons.outlined.Block
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.DeleteOutline
import androidx.compose.material.icons.outlined.History
import androidx.compose.material.icons.outlined.LockReset
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.PersonAdd
import androidx.compose.material.icons.outlined.Security
import androidx.compose.material.icons.outlined.Shield
import androidx.compose.material.icons.outlined.Tune
import androidx.compose.material.icons.outlined.WarningAmber
import androidx.compose.material3.AssistChip
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import com.idickies.storing.admin.AdminAuditLog
import com.idickies.storing.admin.AdminMcpClient
import com.idickies.storing.admin.AdminMcpRequestLog
import com.idickies.storing.admin.AdminTrashBulkResult
import com.idickies.storing.admin.AdminUser
import com.idickies.storing.admin.AdminViewModel
import com.idickies.storing.admin.adminTrashBulkFailureText
import com.idickies.storing.admin.adminTrashBulkHeadline
import com.idickies.storing.admin.adminTrashBulkSummary
import com.idickies.storing.ui.components.liquidGlassSurfaceColor

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AdminScreen(
  onBack: () -> Unit,
  viewModel: AdminViewModel = hiltViewModel(),
) {
  val state by viewModel.state.collectAsStateWithLifecycle()
  var selectedTab by remember { mutableIntStateOf(0) }
  var showCreateUser by remember { mutableStateOf(false) }
  var editingUser by remember { mutableStateOf<AdminUser?>(null) }
  var pendingDeletionUser by remember { mutableStateOf<AdminUser?>(null) }

  BackHandler(onBack = onBack)

  Scaffold(
    topBar = {
      TopAppBar(
        colors = TopAppBarDefaults.topAppBarColors(containerColor = liquidGlassSurfaceColor()),
        title = { Text("管理员后台") },
        navigationIcon = { IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "返回设置") } },
      )
    },
  ) { padding ->
    Column(modifier = Modifier.fillMaxSize().padding(padding)) {
      TabRow(selectedTabIndex = selectedTab) {
        Tab(selected = selectedTab == 0, onClick = { selectedTab = 0 }, text = { Text("用户(${state.users.size})") }, icon = { Icon(Icons.Outlined.Person, contentDescription = null, modifier = Modifier.size(18.dp)) })
        Tab(selected = selectedTab == 1, onClick = { selectedTab = 1 }, text = { Text("MCP 平台") }, icon = { Icon(Icons.Outlined.Security, contentDescription = null, modifier = Modifier.size(18.dp)) })
        Tab(selected = selectedTab == 2, onClick = { selectedTab = 2 }, text = { Text("审计日志") }, icon = { Icon(Icons.Outlined.History, contentDescription = null, modifier = Modifier.size(18.dp)) })
        Tab(selected = selectedTab == 3, onClick = { selectedTab = 3 }, text = { Text("回收站(${state.trashItems.size})") }, icon = { Icon(Icons.Outlined.DeleteOutline, contentDescription = null, modifier = Modifier.size(18.dp)) })
      }

      when {
        state.loading -> Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) { CircularProgressIndicator() }
        state.forbidden -> Column(Modifier.fillMaxSize().padding(24.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
          Icon(Icons.Outlined.Block, contentDescription = null, tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(48.dp))
          Spacer(Modifier.height(12.dp))
          Text("需要管理员权限", style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.error)
        }
        else -> when (selectedTab) {
          0 -> AdminUsersTab(
            users = state.users,
            onCreateClick = { showCreateUser = true },
            onEditUser = { editingUser = it },
          )
          1 -> AdminMcpTab(
            clients = state.mcpClients,
            logs = state.mcpLogs,
            limits = state.mcpLimits,
            submitting = state.submitting,
            onUpdateLimits = { perMin, perDay, concurrent -> viewModel.updateMcpLimits(perMin, perDay, concurrent) },
          )
          2 -> AdminAuditTab(logs = state.auditLogs)
          3 -> AdminTrashTab(
            items = state.trashItems,
            orphans = state.trashOrphans,
            bulkResult = state.trashBulkResult,
            submitting = state.submitting,
            onRefresh = { viewModel.load() },
            onRestore = { viewModel.restoreTrash(it) },
            onPurge = { viewModel.purgeTrash(it) },
            onAdoptOrphan = { viewModel.adoptTrashOrphan(it) },
            onClearTrash = { viewModel.clearTrash() },
            onClearTrashOrphans = { viewModel.clearTrashOrphans() },
            onDismissBulkResult = { viewModel.dismissTrashBulkResult() },
          )
        }
      }

      state.notice?.let { notice ->
        Surface(color = MaterialTheme.colorScheme.primaryContainer, modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp), shape = MaterialTheme.shapes.small) {
          Text(notice, color = MaterialTheme.colorScheme.onPrimaryContainer, style = MaterialTheme.typography.bodySmall, modifier = Modifier.padding(12.dp))
        }
      }
      state.error?.let { error ->
        Surface(color = MaterialTheme.colorScheme.errorContainer, modifier = Modifier.fillMaxWidth().padding(16.dp), shape = MaterialTheme.shapes.small) {
          Text(error, color = MaterialTheme.colorScheme.onError, style = MaterialTheme.typography.bodySmall, modifier = Modifier.padding(12.dp))
        }
      }
    }
  }

  if (showCreateUser) {
    CreateUserDialog(
      submitting = state.submitting,
      onDismiss = { showCreateUser = false },
      onCreate = { username, password, role ->
        viewModel.createUser(username, password, role)
        showCreateUser = false
      },
    )
  }

  editingUser?.let { user ->
    EditUserDialog(
      user = user,
      submitting = state.submitting,
      onDismiss = { editingUser = null },
      onUpdate = { username, role, status, password ->
        viewModel.updateUser(user.id, username, role, status, password)
        editingUser = null
      },
      onRequestDelete = {
        editingUser = null
        pendingDeletionUser = user
      },
    )
  }

  pendingDeletionUser?.let { user ->
    val wasDeleted = state.users.none { it.id == user.id }
    LaunchedEffect(wasDeleted) {
      if (wasDeleted) pendingDeletionUser = null
    }
    if (!wasDeleted) {
      DeleteUserDialog(
        user = user,
        submitting = state.submitting,
        onDismiss = { pendingDeletionUser = null },
        onDelete = { confirmation -> viewModel.deleteUser(user.id, confirmation) },
      )
    }
  }
}

internal data class AdminUserDeletionPresentation(
  val title: String,
  val requiredConfirmation: String,
  val warning: String,
)

internal fun canDeleteAdminUser(user: AdminUser): Boolean = user.role != "admin"

internal fun adminUserDeletionPresentation(user: AdminUser): AdminUserDeletionPresentation =
  AdminUserDeletionPresentation(
    title = "永久删除用户",
    requiredConfirmation = user.username,
    warning = "将清理该用户的资料库内容、采集任务、设备登录和 MCP 连接。此操作不可恢复。",
  )

@Composable
private fun AdminUsersTab(users: List<AdminUser>, onCreateClick: () -> Unit, onEditUser: (AdminUser) -> Unit) {
  LazyColumn(
    contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
    verticalArrangement = Arrangement.spacedBy(8.dp),
  ) {
    item {
      OutlinedButton(onClick = onCreateClick, modifier = Modifier.fillMaxWidth()) {
        Icon(Icons.Outlined.PersonAdd, contentDescription = null, modifier = Modifier.size(18.dp))
        Spacer(Modifier.size(8.dp))
        Text("创建用户")
      }
    }
    items(users, key = { it.id }) { user ->
      AdminUserRow(user = user, onEdit = { onEditUser(user) })
    }
  }
}

@Composable
private fun AdminUserRow(user: AdminUser, onEdit: () -> Unit) {
  val isActive = user.status == "active"
  Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = MaterialTheme.shapes.medium, modifier = Modifier.fillMaxWidth().padding(vertical = 2.dp)) {
    Row(Modifier.padding(horizontal = 14.dp, vertical = 12.dp), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
      Icon(
        if (isActive) Icons.Outlined.Person else Icons.Outlined.Block,
        contentDescription = null,
        tint = if (isActive) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.error,
        modifier = Modifier.size(22.dp),
      )
      Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
          Text(user.username, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
          AssistChip(onClick = {}, label = { Text(user.role, style = MaterialTheme.typography.labelSmall) })
          if (!isActive) AssistChip(onClick = {}, label = { Text("已禁用", style = MaterialTheme.typography.labelSmall) }, leadingIcon = { Icon(Icons.Outlined.Block, contentDescription = null, modifier = Modifier.size(14.dp)) })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
          Text("收件箱 ${user.inboxCount}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
          Text("收藏 ${user.favoriteCount}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
          Text("归档 ${user.archiveCount}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
          Text("MCP ${user.mcpClientCount}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
      }
      IconButton(onClick = onEdit) { Icon(Icons.Outlined.Tune, contentDescription = "编辑用户") }
    }
  }
}

@Composable
private fun AdminMcpTab(
  clients: List<AdminMcpClient>,
  logs: List<AdminMcpRequestLog>,
  limits: com.idickies.storing.admin.AdminMcpPlatformLimits?,
  submitting: Boolean,
  onUpdateLimits: (Int, Int, Int) -> Unit,
) {
  var showEditLimits by remember { mutableStateOf(false) }

  LazyColumn(
    contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
    verticalArrangement = Arrangement.spacedBy(10.dp),
  ) {
    if (limits != null) {
      item {
        Surface(color = MaterialTheme.colorScheme.primaryContainer, shape = MaterialTheme.shapes.medium, modifier = Modifier.fillMaxWidth()) {
          Row(Modifier.padding(16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Outlined.Shield, contentDescription = null, tint = MaterialTheme.colorScheme.onPrimaryContainer, modifier = Modifier.size(24.dp))
            Column(Modifier.weight(1f)) {
              Text("平台默认配额", style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.onPrimaryContainer)
              Text("每分钟 ${limits.rateLimitPerMinute} · 每日 ${limits.rateLimitPerDay} · 并发 ${limits.concurrentCollectLimit}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onPrimaryContainer)
            }
            OutlinedButton(onClick = { showEditLimits = true }) { Text("修改") }
          }
        }
      }
    }

    item { Text("所有 MCP Clients（${clients.size}）", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary, modifier = Modifier.padding(start = 4.dp)) }

    items(clients, key = { it.id }) { client ->
      Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = MaterialTheme.shapes.medium, modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
          Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(client.name, style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f))
            Text(client.ownerUsername ?: "用户#${client.ownerUserId}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            if (client.enabled) AssistChip(onClick = {}, label = { Text("启用") }, leadingIcon = { Icon(Icons.Outlined.CheckCircle, contentDescription = null, modifier = Modifier.size(14.dp)) })
            else AssistChip(onClick = {}, label = { Text("停用") })
          }
          Text("scopes: ${client.scopes.joinToString(", ")}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
      }
    }

    if (logs.isNotEmpty()) {
      item { Text("平台调用日志（最近 ${logs.size} 条）", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary, modifier = Modifier.padding(start = 4.dp, top = 8.dp)) }
      items(logs.take(20), key = { it.id }) { log ->
        val isError = log.status == "error" || log.status == "failed"
        Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = MaterialTheme.shapes.small, modifier = Modifier.fillMaxWidth()) {
          Row(Modifier.padding(horizontal = 12.dp, vertical = 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.Top) {
            Icon(if (isError) Icons.Outlined.WarningAmber else Icons.Outlined.CheckCircle, contentDescription = null, modifier = Modifier.size(16.dp), tint = if (isError) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary)
            Column(Modifier.weight(1f)) {
              Text(log.toolName, style = MaterialTheme.typography.labelMedium)
              log.url?.let { Text(it, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis) }
              Text("${log.status} · ${log.durationMs ?: 0}ms · ${log.createdAt?.take(19) ?: ""}", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
          }
        }
      }
    }
  }

  if (showEditLimits && limits != null) {
    var perMin by remember { mutableStateOf(limits.rateLimitPerMinute.toString()) }
    var perDay by remember { mutableStateOf(limits.rateLimitPerDay.toString()) }
    var concurrent by remember { mutableStateOf(limits.concurrentCollectLimit.toString()) }
    QiankunjieAlertDialog(
      onDismissRequest = { showEditLimits = false },
      icon = { Icon(Icons.Outlined.Tune, contentDescription = null, tint = MaterialTheme.colorScheme.primary) },
      title = { Text("修改平台默认配额") },
      text = {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
          OutlinedTextField(value = perMin, onValueChange = { perMin = it.filter { c -> c.isDigit() } }, label = { Text("每分钟限额") }, singleLine = true, modifier = Modifier.fillMaxWidth())
          OutlinedTextField(value = perDay, onValueChange = { perDay = it.filter { c -> c.isDigit() } }, label = { Text("每日限额") }, singleLine = true, modifier = Modifier.fillMaxWidth())
          OutlinedTextField(value = concurrent, onValueChange = { concurrent = it.filter { c -> c.isDigit() } }, label = { Text("并发采集数") }, singleLine = true, modifier = Modifier.fillMaxWidth())
        }
      },
      confirmButton = { Button(onClick = { onUpdateLimits(perMin.toIntOrNull() ?: 0, perDay.toIntOrNull() ?: 0, concurrent.toIntOrNull() ?: 0); showEditLimits = false }, enabled = !submitting) { Text("保存") } },
      dismissButton = { TextButton(onClick = { showEditLimits = false }) { Text("取消") } },
    )
  }
}

@Composable
private fun AdminAuditTab(logs: List<AdminAuditLog>) {
  LazyColumn(
    contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
    verticalArrangement = Arrangement.spacedBy(8.dp),
  ) {
    items(logs, key = { it.id }) { log ->
      Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = MaterialTheme.shapes.small, modifier = Modifier.fillMaxWidth()) {
        Row(Modifier.padding(horizontal = 12.dp, vertical = 10.dp), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.Top) {
          Icon(Icons.Outlined.History, contentDescription = null, modifier = Modifier.size(18.dp), tint = MaterialTheme.colorScheme.primary)
          Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(log.action, style = MaterialTheme.typography.labelMedium)
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
              log.actorUsername?.let { Text("操作者：$it", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant) }
              log.targetUsername?.let { Text("目标：$it", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant) }
            }
            log.articleTitle?.let { Text("文章：$it", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis) }
            log.detailText?.let { Text(it, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant) }
            Text(log.createdAt?.take(19) ?: "", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
          }
        }
      }
    }
  }
}

@Composable
private fun AdminTrashTab(
  items: List<com.idickies.storing.admin.AdminTrashItem>,
  orphans: List<com.idickies.storing.admin.AdminTrashOrphan>,
  bulkResult: AdminTrashBulkResult?,
  submitting: Boolean,
  onRefresh: () -> Unit,
  onRestore: (Int) -> Unit,
  onPurge: (Int) -> Unit,
  onAdoptOrphan: (Int) -> Unit,
  onClearTrash: () -> Unit,
  onClearTrashOrphans: () -> Unit,
  onDismissBulkResult: () -> Unit,
) {
  var pendingPurge by remember { mutableStateOf<com.idickies.storing.admin.AdminTrashItem?>(null) }
  var detailItem by remember { mutableStateOf<com.idickies.storing.admin.AdminTrashItem?>(null) }
  var showOrphans by remember { mutableStateOf(false) }
  var detailOrphan by remember { mutableStateOf<com.idickies.storing.admin.AdminTrashOrphan?>(null) }
  var pendingPurgeOrphan by remember { mutableStateOf<com.idickies.storing.admin.AdminTrashOrphan?>(null) }
  var pendingClearTrash by remember { mutableStateOf(false) }
  var pendingClearOrphans by remember { mutableStateOf(false) }

  bulkResult?.let { result ->
    AdminTrashBulkResultDialog(
      result = result,
      onDismiss = onDismissBulkResult,
    )
  }

  if (items.isEmpty() && orphans.isEmpty()) {
    Column(modifier = Modifier.fillMaxSize().padding(24.dp)) {
      Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
        Text("回收站", style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
        TextButton(onClick = onRefresh, enabled = !submitting) { Text("刷新") }
      }
      Column(
        modifier = Modifier.fillMaxWidth().weight(1f),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(10.dp, Alignment.CenterVertically),
      ) {
        Icon(Icons.Outlined.DeleteOutline, contentDescription = null, modifier = Modifier.size(40.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
        Text("回收站是空的", style = MaterialTheme.typography.titleMedium)
        Text("用户删除的文章会进入这里，可以恢复或彻底删除。", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
      }
    }
    return
  }

  Column(modifier = Modifier.fillMaxSize()) {
    Row(
      modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 4.dp),
      horizontalArrangement = Arrangement.spacedBy(10.dp),
      verticalAlignment = Alignment.CenterVertically,
    ) {
      Text(if (showOrphans) "孤儿文章（${orphans.size} 条）" else "已删除（${items.size} 条）", style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
      TextButton(onClick = onRefresh, enabled = !submitting) { Text("刷新") }
      FilterChip(selected = !showOrphans, onClick = { showOrphans = false }, label = { Text("已删除") }, enabled = !submitting)
      FilterChip(selected = showOrphans, onClick = { showOrphans = true }, label = { Text("孤儿文章") }, enabled = !submitting)
      TextButton(
        onClick = { if (showOrphans) pendingClearOrphans = true else pendingClearTrash = true },
        enabled = !submitting && if (showOrphans) orphans.isNotEmpty() else items.isNotEmpty(),
      ) {
        Text(if (showOrphans) "清空孤儿文章" else "清空已删除", color = MaterialTheme.colorScheme.error)
      }
    }
    if (showOrphans) {
      LazyColumn(
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
      ) {
        items(orphans, key = { it.articleId }) { item ->
          Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = MaterialTheme.shapes.small, modifier = Modifier.fillMaxWidth()) {
            Column(Modifier.padding(horizontal = 12.dp, vertical = 10.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
              Text(item.title ?: "未命名文章", style = MaterialTheme.typography.bodyMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
              Text(
                listOfNotNull(item.source, item.author, item.createdAt?.take(19)).joinToString(" · "),
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
              )
              Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                TextButton(onClick = { onAdoptOrphan(item.articleId) }, enabled = !submitting) { Text("领养") }
                TextButton(onClick = { onPurge(item.articleId) }, enabled = !submitting) {
                  Text("彻底删除", color = MaterialTheme.colorScheme.error)
                }
              }
            }
          }
        }
      }
    } else {
      LazyColumn(
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
      ) {
        items(items, key = { "${it.articleId}-${it.userId}" }) { item ->
          Surface(color = MaterialTheme.colorScheme.surfaceVariant, shape = MaterialTheme.shapes.small, modifier = Modifier.fillMaxWidth()) {
            Row(Modifier.padding(horizontal = 12.dp, vertical = 10.dp), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.Top) {
              Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(item.title ?: "未命名文章", style = MaterialTheme.typography.bodyMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(
                  listOfNotNull(
                    item.source,
                    item.username?.let { "用户：$it" } ?: "用户 #${item.userId}",
                    item.deletedAt?.take(19),
                  ).joinToString(" · "),
                  style = MaterialTheme.typography.labelSmall,
                  color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
              }
              Column(verticalArrangement = Arrangement.spacedBy(6.dp), horizontalAlignment = Alignment.End) {
                TextButton(onClick = { detailItem = item }) { Text("详情") }
                TextButton(onClick = { onRestore(item.articleId) }, enabled = !submitting) { Text("恢复") }
                TextButton(onClick = { onPurge(item.articleId) }, enabled = !submitting) {
                  Text("彻底删除", color = MaterialTheme.colorScheme.error)
                }
              }
            }
          }
        }
      }
    }
  }

  pendingPurge?.let { item ->
    QiankunjieAlertDialog(
      onDismissRequest = { if (!submitting) pendingPurge = null },
      icon = { Icon(Icons.Outlined.WarningAmber, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
      title = { Text("彻底删除「${item.title ?: "未命名文章"}」？") },
      text = {
        Text("正文、媒体引用和所有用户的记录都会从服务器清除，此操作无法恢复。", style = MaterialTheme.typography.bodySmall)
      },
      confirmButton = {
        Button(onClick = { pendingPurge = null; onPurge(item.articleId) }, enabled = !submitting, colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error)) {
          Text("彻底删除")
        }
      },
      dismissButton = { TextButton(onClick = { pendingPurge = null }, enabled = !submitting) { Text("取消") } },
    )
  }

  if (pendingClearTrash) {
    QiankunjieAlertDialog(
      onDismissRequest = { if (!submitting) pendingClearTrash = false },
      icon = { Icon(Icons.Outlined.WarningAmber, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
      title = { Text("确认清空已删除文章") },
      text = {
        Text(
          "将处理 ${items.size} 条已删除记录。仍被其他用户保留的文章只清除删除记录；没有任何保留者的文章会物理删除全局内容。操作无法恢复。",
          style = MaterialTheme.typography.bodySmall,
        )
      },
      confirmButton = {
        Button(
          onClick = { pendingClearTrash = false; onClearTrash() },
          enabled = !submitting,
          colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error),
        ) { Text("确认清空") }
      },
      dismissButton = { TextButton(onClick = { pendingClearTrash = false }, enabled = !submitting) { Text("取消") } },
    )
  }

  if (pendingClearOrphans) {
    QiankunjieAlertDialog(
      onDismissRequest = { if (!submitting) pendingClearOrphans = false },
      icon = { Icon(Icons.Outlined.WarningAmber, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
      title = { Text("确认清空孤儿文章") },
      text = {
        Text(
          "将处理 ${orphans.size} 篇孤儿文章。这些文章没有任何用户记录，原始内容会从服务器物理删除。操作无法恢复。",
          style = MaterialTheme.typography.bodySmall,
        )
      },
      confirmButton = {
        Button(
          onClick = { pendingClearOrphans = false; onClearTrashOrphans() },
          enabled = !submitting,
          colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error),
        ) { Text("确认清空") }
      },
      dismissButton = { TextButton(onClick = { pendingClearOrphans = false }, enabled = !submitting) { Text("取消") } },
    )
  }

  detailItem?.let { item ->
    QiankunjieAlertDialog(
      onDismissRequest = { detailItem = null },
      icon = { Icon(Icons.Outlined.DeleteOutline, contentDescription = null, tint = MaterialTheme.colorScheme.primary) },
      title = { Text(item.title ?: "未命名文章", maxLines = 2, overflow = TextOverflow.Ellipsis) },
      text = {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
          Text(
            listOfNotNull(item.source, item.author, "用户：${item.username ?: "#${item.userId}"}", item.deletedAt?.take(19)).joinToString(" · "),
            style = MaterialTheme.typography.labelSmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
          )
          item.aiSummary?.takeIf { it.isNotBlank() }?.let {
            Text("AI 摘要：$it", style = MaterialTheme.typography.bodySmall, maxLines = 3, overflow = TextOverflow.Ellipsis)
          }
          Text(
            item.contentPreview?.takeIf { it.isNotBlank() } ?: "（无正文）",
            style = MaterialTheme.typography.bodySmall,
            maxLines = 8,
            overflow = TextOverflow.Ellipsis,
          )
        }
      },
      confirmButton = { Button(onClick = { detailItem = null }) { Text("关闭") } },
    )
  }
}

@Composable
private fun AdminTrashBulkResultDialog(
  result: AdminTrashBulkResult,
  onDismiss: () -> Unit,
) {
  QiankunjieAlertDialog(
    onDismissRequest = onDismiss,
    icon = {
      Icon(
        Icons.Outlined.CheckCircle,
        contentDescription = null,
        tint = if (result.failed > 0) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary,
      )
    },
    title = { Text("清空结果") },
    text = {
      Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(adminTrashBulkHeadline(result.scope, result.succeeded, result.failed), style = MaterialTheme.typography.bodySmall)
        Text(adminTrashBulkSummary(result.deletedArticles), style = MaterialTheme.typography.bodySmall)
        if (result.failures.isNotEmpty()) {
          Text("失败明细：", style = MaterialTheme.typography.labelMedium)
          result.failures.forEach { failure ->
            Text(adminTrashBulkFailureText(failure), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.error)
          }
        }
      }
    },
    confirmButton = { Button(onClick = onDismiss) { Text("知道了") } },
  )
}

@Composable
private fun CreateUserDialog(submitting: Boolean, onDismiss: () -> Unit, onCreate: (String, String, String) -> Unit) {
  var username by remember { mutableStateOf("") }
  var password by remember { mutableStateOf("") }
  var role by remember { mutableStateOf("user") }
  QiankunjieAlertDialog(
    onDismissRequest = { if (!submitting) onDismiss() },
    icon = { Icon(Icons.Outlined.PersonAdd, contentDescription = null, tint = MaterialTheme.colorScheme.primary) },
    title = { Text("创建用户") },
    text = {
      Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        OutlinedTextField(value = username, onValueChange = { username = it }, label = { Text("用户名") }, singleLine = true, enabled = !submitting, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(value = password, onValueChange = { password = it }, label = { Text("密码（至少 12 位）") }, singleLine = true, enabled = !submitting, modifier = Modifier.fillMaxWidth())
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
          listOf("user" to "普通用户", "admin" to "管理员", "service" to "服务").forEach { (value, label) ->
            FilterChip(selected = role == value, onClick = { role = value }, label = { Text(label, style = MaterialTheme.typography.labelSmall) })
          }
        }
      }
    },
    confirmButton = { Button(onClick = { onCreate(username.trim(), password, role) }, enabled = !submitting && username.trim().length >= 2 && password.length >= 12) { Text("创建") } },
    dismissButton = { TextButton(onClick = onDismiss, enabled = !submitting) { Text("取消") } },
  )
}

@Composable
private fun EditUserDialog(
  user: AdminUser,
  submitting: Boolean,
  onDismiss: () -> Unit,
  onUpdate: (String?, String?, String?, String?) -> Unit,
  onRequestDelete: () -> Unit,
) {
  var username by remember { mutableStateOf(user.username) }
  var role by remember { mutableStateOf(user.role) }
  var status by remember { mutableStateOf(user.status) }
  var password by remember { mutableStateOf("") }
  var confirmPassword by remember { mutableStateOf("") }
  var showPasswordFields by remember { mutableStateOf(false) }
  var confirmAction by remember { mutableStateOf<String?>(null) }

  val action = confirmAction
  if (action != null) {
    QiankunjieAlertDialog(
      onDismissRequest = { confirmAction = null },
      icon = { Icon(Icons.Outlined.WarningAmber, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
      title = { Text(action) },
      text = { Text("确认对用户「${user.username}」执行此操作？", color = MaterialTheme.colorScheme.onSurfaceVariant) },
      confirmButton = { Button(onClick = {
        val newPassword = if (showPasswordFields && password.length >= 12 && password == confirmPassword) password else null
        val newStatus = if (status != user.status) status else null
        val newRole = if (role != user.role) role else null
        val newUsername = if (username.trim() != user.username) username.trim() else null
        onUpdate(newUsername, newRole, newStatus, newPassword)
        confirmAction = null
      }) { Text("确认") } },
      dismissButton = { TextButton(onClick = { confirmAction = null }) { Text("取消") } },
    )
  } else {
    QiankunjieAlertDialog(
      onDismissRequest = { if (!submitting) onDismiss() },
      icon = { Icon(Icons.Outlined.Tune, contentDescription = null, tint = MaterialTheme.colorScheme.primary) },
      title = { Text("编辑用户「${user.username}」") },
      text = {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
          OutlinedTextField(value = username, onValueChange = { username = it }, label = { Text("用户名") }, singleLine = true, enabled = !submitting, modifier = Modifier.fillMaxWidth())
          Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf("user" to "普通用户", "admin" to "管理员", "service" to "服务").forEach { (value, label) ->
              FilterChip(selected = role == value, onClick = { role = value }, label = { Text(label, style = MaterialTheme.typography.labelSmall) })
            }
          }
          Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf("active" to "正常", "disabled" to "禁用").forEach { (value, label) ->
              FilterChip(selected = status == value, onClick = { status = value }, label = { Text(label, style = MaterialTheme.typography.labelSmall) })
            }
          }
          if (showPasswordFields) {
            OutlinedTextField(value = password, onValueChange = { password = it }, label = { Text("新密码（至少 12 位）") }, singleLine = true, enabled = !submitting, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = confirmPassword, onValueChange = { confirmPassword = it }, label = { Text("确认新密码") }, singleLine = true, enabled = !submitting, modifier = Modifier.fillMaxWidth())
          } else {
            OutlinedButton(onClick = { showPasswordFields = true }, enabled = !submitting) {
              Icon(Icons.Outlined.LockReset, contentDescription = null, modifier = Modifier.size(18.dp))
              Spacer(Modifier.size(8.dp))
              Text("重置密码")
            }
          }
          if (canDeleteAdminUser(user)) {
            Spacer(Modifier.height(4.dp))
            OutlinedButton(
              onClick = onRequestDelete,
              enabled = !submitting,
              modifier = Modifier.fillMaxWidth(),
              colors = ButtonDefaults.outlinedButtonColors(contentColor = MaterialTheme.colorScheme.error),
            ) {
              Icon(Icons.Outlined.DeleteOutline, contentDescription = null, modifier = Modifier.size(18.dp))
              Spacer(Modifier.size(8.dp))
              Text("删除用户")
            }
          }
        }
      },
      confirmButton = { Button(onClick = {
        val needsConfirm = status != user.status || role != user.role || (showPasswordFields && password.isNotBlank())
        if (needsConfirm) confirmAction = "确认修改"
        else {
          val newUsername = if (username.trim() != user.username) username.trim() else null
          if (newUsername != null) onUpdate(newUsername, null, null, null) else onDismiss()
        }
      }, enabled = !submitting) { Text("保存") } },
      dismissButton = { TextButton(onClick = onDismiss, enabled = !submitting) { Text("取消") } },
    )
  }
}

@Composable
private fun DeleteUserDialog(
  user: AdminUser,
  submitting: Boolean,
  onDismiss: () -> Unit,
  onDelete: (String) -> Unit,
) {
  val presentation = adminUserDeletionPresentation(user)
  var confirmation by remember(user.id) { mutableStateOf("") }
  val canConfirm = confirmation.trim() == presentation.requiredConfirmation && !submitting

  QiankunjieAlertDialog(
    onDismissRequest = { if (!submitting) onDismiss() },
    icon = { Icon(Icons.Outlined.WarningAmber, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
    title = { Text(presentation.title) },
    text = {
      Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text("确定要删除用户「${user.username}」吗？", color = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(presentation.warning, color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall)
        OutlinedTextField(
          value = confirmation,
          onValueChange = { confirmation = it },
          label = { Text("输入「${presentation.requiredConfirmation}」确认") },
          singleLine = true,
          enabled = !submitting,
          modifier = Modifier.fillMaxWidth(),
        )
      }
    },
    confirmButton = {
      Button(
        onClick = { onDelete(confirmation.trim()) },
        enabled = canConfirm,
        colors = ButtonDefaults.buttonColors(
          containerColor = MaterialTheme.colorScheme.error,
          contentColor = MaterialTheme.colorScheme.onError,
        ),
      ) {
        if (submitting) {
          CircularProgressIndicator(
            modifier = Modifier.size(18.dp),
            color = MaterialTheme.colorScheme.onError,
            strokeWidth = 2.dp,
          )
          Spacer(Modifier.size(8.dp))
          Text("删除中")
        } else {
          Text("永久删除")
        }
      }
    },
    dismissButton = { TextButton(onClick = onDismiss, enabled = !submitting) { Text("取消") } },
  )
}
