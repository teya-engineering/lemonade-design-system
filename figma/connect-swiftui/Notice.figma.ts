// url=<LEMONADE_COMPONENTS>?node-id=6556-430
// source=swiftui/Sources/Lemonade/Components/LemonadeNotice.swift
// component=Notice
import figma from 'figma'
import { renderer } from '../shared/render'

const instance = figma.selectedInstance
const { quote } = renderer(instance, figma.swift)

const content = instance.getString('✍️ Content')

const voice = instance.getEnum('◇ Voice', {
  Info: 'info',
  Positive: 'positive',
  Warning: 'warning',
  Critical: 'critical',
  Neutral: 'neutral',
})

const withTitle = instance.getEnum('◇ Variant', {
  'Title + Description': true,
  'Description only': false,
})
const title = withTitle ? instance.getString('↪ ✍️ Title') : undefined

const showIcon = instance.getBoolean('◉ Show Icon')

// Only Neutral binds its icon to the swap; the other voices bake theirs into
// the variant. Neutral's default heart is the code's default, so it is omitted.
const glyph = showIcon && voice === 'neutral' ? instance.getInstanceSwap('↪ 🧩 Icon') : undefined
const iconCode =
  glyph && glyph.type === 'INSTANCE' && glyph.codeConnectId() !== 'icon-heart'
    ? glyph.executeTemplate().example
    : undefined

const actionLabel = instance.getBoolean('◉ Show Action')
  ? instance.getString('↪ ✍️ Action Label')
  : undefined

export default {
  example: figma.swift`LemonadeUi.Notice(
    content: "${quote(content)}",
    voice: .${voice}${title ? `,
    title: "${quote(title)}"` : ''}${showIcon ? '' : `,
    showIcon: false`}${iconCode ? figma.swift`,
    icon: ${iconCode}` : ''}${actionLabel ? `,
    actionLabel: "${quote(actionLabel)}",
    onActionClick: { }` : ''}
)`,
  id: 'notice',
  metadata: { nestable: true },
}
