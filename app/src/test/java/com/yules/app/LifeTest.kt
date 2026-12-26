package com.yules.app

import android.app.Application
import android.app.KeyguardManager
import android.view.View
import android.view.ViewGroup
import android.webkit.WebView
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

/** Opening, leaving, locking and coming back, on a simulated phone. */
@Suppress("DEPRECATION")
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], application = Application::class)
class LifeTest {
    private val phone = RuntimeEnvironment.getApplication()
    private fun root(page: Page) = page.findViewById<ViewGroup>(android.R.id.content).getChildAt(0) as ViewGroup
    private fun web(page: Page) = root(page).getChildAt(0) as WebView

    @Test fun inAndOut() {
        val life = Robolectric.buildActivity(Page::class.java).setup()
        repeat(3) { life.pause().stop().start().resume() }
        life.recreate()
        assertEquals("only one page", 1, root(life.get()).childCount)
        life.pause().stop().destroy()
    }

    @Test fun nothingBehindTheLockCanBeTapped() {
        Store.write(phone, "lock", "true")
        shadowOf(phone.getSystemService(KeyguardManager::class.java)).setIsDeviceSecure(true)
        val page = Robolectric.buildActivity(Page::class.java).setup().get()
        assertEquals("the lock lies on top", 2, root(page).childCount)
        assertEquals(View.INVISIBLE, web(page).visibility)
        val before = shadowOf(web(page)).lastEvaluatedJavascript
        page.onBackPressed()
        assertEquals("back reaches the page", before, shadowOf(web(page)).lastEvaluatedJavascript)
        assertEquals("the lock is gone", 2, root(page).childCount)
        assertFalse(page.isFinishing)
    }
}
