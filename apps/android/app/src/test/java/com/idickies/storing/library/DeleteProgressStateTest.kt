package com.idickies.storing.library

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DeleteProgressStateTest {
  @Test
  fun `single and bulk deletes advance from zero through intermediate to one`() {
    val started = DeleteProgressPolicy.start(setOf(1, 2, 3), isPermanent = false)
    assertEquals(0f, started.progress, 0.001f)
    assertEquals(3, started.totalCount)
    assertFalse(started.finished)
    assertEquals("正在清理 0 / 3 篇…", started.message)

    val intermediate = DeleteProgressPolicy.advance(started, completedCount = 2)
    assertEquals(2f / 3f, intermediate.progress, 0.001f)
    assertEquals("正在清理 2 / 3 篇…", intermediate.message)

    val done = DeleteProgressPolicy.finish(intermediate, deletedCount = 2)
    assertEquals(1f, done.progress, 0.001f)
    assertTrue(done.finished)
    assertEquals("已删除 2 篇", done.message)
  }

  @Test
  fun `empty selection stays at zero progress`() {
    val started = DeleteProgressPolicy.start(emptySet(), isPermanent = true)
    assertEquals(0f, DeleteProgressPolicy.progressFor(0, 0), 0.001f)
    assertTrue(started.message.startsWith("正在永久删除"))
  }

  @Test
  fun `rollback keeps only the ids that were not deleted`() {
    val started = DeleteProgressPolicy.start(setOf(1, 2, 3), isPermanent = false)
    assertEquals(setOf(2, 3), DeleteProgressPolicy.rollbackTargets(started, succeeded = listOf(1)))
  }
}
