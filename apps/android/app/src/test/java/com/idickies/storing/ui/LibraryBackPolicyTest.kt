package com.idickies.storing.ui

import org.junit.Assert.assertEquals
import org.junit.Test

class LibraryBackPolicyTest {
  @Test
  fun `batch mode back exits batch instead of asking to quit the app`() {
    assertEquals(
      LibraryBackAction.ExitBatchMode,
      LibraryBackPolicy.resolve(
        batchMode = true,
        bulkMenuExpanded = false,
        categoryPickerOpen = false,
        archivePickerOpen = false,
      ),
    )
  }

  @Test
  fun `open bulk menu is closed before leaving batch mode`() {
    assertEquals(
      LibraryBackAction.CloseBulkMenu,
      LibraryBackPolicy.resolve(
        batchMode = true,
        bulkMenuExpanded = true,
        categoryPickerOpen = false,
        archivePickerOpen = false,
      ),
    )
  }

  @Test
  fun `pickers take precedence over exiting batch mode`() {
    assertEquals(
      LibraryBackAction.CloseCategoryPicker,
      LibraryBackPolicy.resolve(true, false, categoryPickerOpen = true, archivePickerOpen = true),
    )
    assertEquals(
      LibraryBackAction.CloseArchivePicker,
      LibraryBackPolicy.resolve(true, false, categoryPickerOpen = false, archivePickerOpen = true),
    )
  }

  @Test
  fun `plain list delegates to the exit confirmation`() {
    assertEquals(
      LibraryBackAction.ExitApplication,
      LibraryBackPolicy.resolve(false, false, false, false),
    )
  }
}
