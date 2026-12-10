package com.idickies.storing.network

import okhttp3.HttpUrl.Companion.toHttpUrl
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StoringCredentialsPolicyTest {
  private val apiBaseUrl = "https://storing.idickies.cc/api/v1/"

  @Test
  fun officialHttpsHostMayReceiveCredentials() {
    assertTrue(
      shouldAttachStoringCredentials("https://storing.idickies.cc/api/v1/articles".toHttpUrl(), apiBaseUrl),
    )
  }

  @Test
  fun githubReleaseMustNotReceiveCredentials() {
    assertFalse(
      shouldAttachStoringCredentials(
        "https://github.com/dick86114/storing/releases/download/v1/app.apk".toHttpUrl(),
        apiBaseUrl,
      ),
    )
  }

  @Test
  fun mirrorHostMustNotReceiveCredentials() {
    assertFalse(
      shouldAttachStoringCredentials("https://ghproxy.com/https://github.com/x.apk".toHttpUrl(), apiBaseUrl),
    )
  }

  @Test
  fun plainHttpToSameHostIsRejected() {
    assertFalse(shouldAttachStoringCredentials("http://storing.idickies.cc/api".toHttpUrl(), apiBaseUrl))
  }

  @Test
  fun lookalikeSubdomainIsRejected() {
    assertFalse(shouldAttachStoringCredentials("https://evil.storing.idickies.cc/api".toHttpUrl(), apiBaseUrl))
  }
}
