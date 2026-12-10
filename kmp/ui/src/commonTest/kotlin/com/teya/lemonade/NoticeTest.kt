package com.teya.lemonade

import com.teya.lemonade.core.LemonadeIcons
import com.teya.lemonade.core.NoticeVoice
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class NoticeTest {
    @Test
    fun withoutACustomIconEachVoiceShowsItsOwn() {
        assertEquals(
            mapOf(
                NoticeVoice.Info to LemonadeIcons.CircleInfo,
                NoticeVoice.Positive to LemonadeIcons.CircleCheck,
                NoticeVoice.Warning to LemonadeIcons.TriangleAlert,
                NoticeVoice.Critical to LemonadeIcons.TriangleAlert,
                NoticeVoice.Neutral to LemonadeIcons.Heart,
            ),
            NoticeVoice.entries.associateWith { voice -> voice.resolveIcon(showIcon = true, icon = null) },
        )
    }

    @Test
    fun aCustomIconReplacesTheVoiceIcon() {
        NoticeVoice.entries.forEach { voice ->
            assertEquals(
                LemonadeIcons.Snowflake,
                voice.resolveIcon(showIcon = true, icon = LemonadeIcons.Snowflake),
            )
        }
    }

    @Test
    fun hidingTheIconWinsOverACustomIcon() {
        assertNull(NoticeVoice.Neutral.resolveIcon(showIcon = false, icon = LemonadeIcons.Snowflake))
        assertNull(NoticeVoice.Neutral.resolveIcon(showIcon = false, icon = null))
    }
}
