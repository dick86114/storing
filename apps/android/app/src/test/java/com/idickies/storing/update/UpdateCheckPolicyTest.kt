package com.idickies.storing.update

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class UpdateCheckPolicyTest {
  @Test
  fun `cold start requests exactly once per process`() {
    val first = UpdateCheckPolicy.resolveLaunchCheck(hasCheckedOnLaunch = false, force = false)
    assertTrue(first.shouldRequest)
    assertTrue(first.markConsumed)

    val second = UpdateCheckPolicy.resolveLaunchCheck(hasCheckedOnLaunch = true, force = false)
    assertFalse(second.shouldRequest)
  }

  @Test
  fun `manual checks always bypass the per-process dedupe`() {
    val manual = UpdateCheckPolicy.resolveLaunchCheck(hasCheckedOnLaunch = true, force = true)
    assertTrue(manual.shouldRequest)
  }

  @Test
  fun `failed request never overwrites the persisted check timestamp`() {
    val previous = 1_000L
    assertEquals(previous, UpdateCheckPolicy.nextLastCheck(previous, requestSucceeded = false, nowEpochMs = 9_999L))
    assertEquals(9_999L, UpdateCheckPolicy.nextLastCheck(previous, requestSucceeded = true, nowEpochMs = 9_999L))
  }

  @Test
  fun `ignored release is skipped only when it can be ignored`() {
    assertTrue(UpdateCheckPolicy.isIgnoredRelease(ignoredVersionCode = 42, releaseVersionCode = 42, canIgnore = true))
    assertFalse(UpdateCheckPolicy.isIgnoredRelease(ignoredVersionCode = 42, releaseVersionCode = 43, canIgnore = true))
    assertFalse(UpdateCheckPolicy.isIgnoredRelease(ignoredVersionCode = 42, releaseVersionCode = 42, canIgnore = false))
    assertFalse(UpdateCheckPolicy.isIgnoredRelease(ignoredVersionCode = 0, releaseVersionCode = 42, canIgnore = true))
  }
}
