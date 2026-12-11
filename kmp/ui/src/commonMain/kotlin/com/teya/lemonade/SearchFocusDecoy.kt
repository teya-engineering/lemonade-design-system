package com.teya.lemonade

import androidx.compose.foundation.focusGroup
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusDirection
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester

/**
 * Invisible focus target for dismissing text fields on Android 8.1 and below.
 *
 * There the framework undoes [androidx.compose.ui.focus.FocusManager.clearFocus] within the same
 * frame and focuses the first field when a window opens. Dismissal moves focus here instead of
 * clearing it, and [claimFocusOnEntry] absorbs the window-open grant.
 */
@Composable
internal fun SearchFocusDecoy(
    focusRequester: FocusRequester,
    claimFocusOnEntry: Boolean,
    modifier: Modifier = Modifier,
) {
    Box(
        modifier = modifier
            .focusRequester(focusRequester = focusRequester)
            .focusable(),
    )

    if (claimFocusOnEntry) {
        LaunchedEffect(Unit) {
            focusRequester.requestFocus()
        }
    }
}

/** Hands the focus Android 8.1 and below re-assign after a clear to the decoy behind [decoyRequester]. */
internal fun Modifier.absorbReassignedFocus(decoyRequester: FocusRequester): Modifier =
    if (reassignsClearedFocus()) {
        focusProperties {
            onEnter = {
                if (requestedFocusDirection == FocusDirection.Down) {
                    decoyRequester.requestFocus()
                }
            }
        }.focusGroup()
    } else {
        this
    }
