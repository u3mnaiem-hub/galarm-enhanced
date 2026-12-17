package com.galarmenhanced.app.stickynote

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.content.pm.PackageManager
import android.view.accessibility.AccessibilityEvent

/**
 * Detects triple-taps on the home screen (or anywhere when configured) to open
 * StickyNoteCaptureActivity, and tracks whether the user is on the Launcher home screen.
 */
class StickyNoteAccessibilityService : AccessibilityService() {

    private val tapTimestamps = mutableListOf<Long>()
    private var launcherPackages: Set<String> = emptySet()
    private var currentPackage: String = ""

    override fun onServiceConnected() {
        super.onServiceConnected()
        refreshLauncherPackages()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return

        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            val pkg = event.packageName?.toString() ?: return
            if (pkg != currentPackage && pkg != packageName) {
                currentPackage = pkg
                val isHome = pkg in launcherPackages
                StickyNoteOverlayService.notifyHomeState(this, isHome)
            }
            return
        }

        if (event.eventType == AccessibilityEvent.TYPE_TOUCH_INTERACTION_START ||
            event.eventType == AccessibilityEvent.TYPE_VIEW_CLICKED
        ) {
            if (!StickyNoteStore.isTripleTapEnabled(this)) return
            val homeOnly = StickyNoteStore.isHomeScreenOnly(this)
            if (homeOnly && currentPackage.isNotEmpty() && currentPackage !in launcherPackages) {
                return
            }

            val now = System.currentTimeMillis()
            tapTimestamps.removeAll { now - it > 650L }
            tapTimestamps.add(now)

            if (tapTimestamps.size >= 3) {
                tapTimestamps.clear()
                val captureIntent = Intent(this, StickyNoteCaptureActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                }
                startActivity(captureIntent)
            }
        }
    }

    override fun onInterrupt() {
        tapTimestamps.clear()
    }

    private fun refreshLauncherPackages() {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val resolveInfos = packageManager.queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY)
        launcherPackages = resolveInfos.mapNotNull { it.activityInfo?.packageName }.toSet()
    }
}
