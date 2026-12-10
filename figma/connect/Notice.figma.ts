// url=<LEMONADE_COMPONENTS>?node-id=6556-430
// source=kmp/ui/src/commonMain/kotlin/com/teya/lemonade/Notice.kt
// component=Notice
import figma from 'figma'
import { renderer } from '../shared/render'

const instance = figma.selectedInstance
const { quote } = renderer(instance, figma.kotlin)

const content = instance.getString('✍️ Content')

const voice = instance.getEnum('◇ Voice', {
  Info: 'Info',
  Positive: 'Positive',
  Warning: 'Warning',
  Critical: 'Critical',
  Neutral: 'Neutral',
})

// Two properties gate the title; the variant axis is the authoritative one.
const withTitle = instance.getEnum('◇ Variant', {
  'Title + Description': true,
  'Description only': false,
})
const title = withTitle ? instance.getString('↪ ✍️ Title') : undefined

const showIcon = instance.getBoolean('◉ Show Icon')

// Only Neutral binds its icon to the swap; the other voices bake theirs into
// the variant. Neutral's default heart is the code's default, so it is omitted.
const glyph = showIcon && voice === 'Neutral' ? instance.getInstanceSwap('↪ 🧩 Icon') : undefined
const iconCode =
  glyph && glyph.type === 'INSTANCE' && glyph.codeConnectId() !== 'icon-heart'
    ? glyph.executeTemplate().example
    : undefined

const actionLabel = instance.getBoolean('◉ Show Action')
  ? instance.getString('↪ ✍️ Action Label')
  : undefined

export default {
  example: figma.kotlin`LemonadeUi.Notice(
    content = "${quote(content)}",
    voice = NoticeVoice.${voice},${title ? `
    title = "${quote(title)}",` : ''}${showIcon ? '' : `
    showIcon = false,`}${iconCode ? figma.kotlin`
    icon = ${iconCode},` : ''}${actionLabel ? `
    actionLabel = "${quote(actionLabel)}",
    onActionClick = { },` : ''}
)`,
  imports: [
    'import com.teya.lemonade.LemonadeUi',
    'import com.teya.lemonade.Notice',
    'import com.teya.lemonade.core.NoticeVoice',
    ...(iconCode ? ['import com.teya.lemonade.core.LemonadeIcons'] : []),
  ],
  id: 'notice',
  metadata: { nestable: true },
}
