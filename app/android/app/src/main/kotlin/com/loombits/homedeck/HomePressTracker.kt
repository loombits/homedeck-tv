package com.loombits.homedeck

/**
 * Tells a Home press while HomeDeck is on screen apart from coming back to HomeDeck from another app.
 * Both arrive as a HOME intent in onNewIntent, and in both the activity is paused at that moment
 * (Android pauses an activity before handing it a new intent), so "resumed" cannot tell them apart.
 * What differs is whether another app covered HomeDeck: only then is HomeDeck stopped first.
 * Pure (no Android types) so it runs as a JVM unit test.
 */
class HomePressTracker {
    private var stoppedSinceResume = false

    fun onResume() {
        stoppedSinceResume = false
    }

    fun onStop() {
        stoppedSinceResume = true
    }

    /** True when a HOME intent means the user pressed Home while looking at HomeDeck. */
    fun isHomePress(isHomeIntent: Boolean): Boolean = isHomeIntent && !stoppedSinceResume
}
