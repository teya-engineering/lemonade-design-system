# Figma Code Connect

Maps Lemonade Figma components to their call sites, so Figma Dev Mode and MCP-driven
agents emit real Lemonade code instead of raw layer output. One Figma component, three
labels: `Compose`, `SwiftUI` and `React`.

## Layout

```
figma.compose.config.json   label "Compose", language "kotlin",     reads connect/
figma.swiftui.config.json   label "SwiftUI", language "swift",      reads connect-swiftui/
figma.react.config.json     label "React",   language "typescript", reads connect-react/
icons.manifest.json         Figma icon name -> node id        (Compose and SwiftUI)
flags.manifest.json         Figma flag name -> node id        (Compose and SwiftUI)
brand-logos.manifest.json   Figma brand logo name -> node id  (Compose and SwiftUI)
connect/                    Compose templates
connect-swiftui/            SwiftUI templates
  icons/                    GENERATED — do not edit
  flags/                    GENERATED — do not edit
  brand-logos/              GENERATED — do not edit
connect-react/              React templates
shared/                     helpers templates import: slots, time pickers, bottom sheets
scripts/generate-asset-templates.mjs
scripts/check-templates.mjs           Kotlin and Swift snippets resolve
scripts/check-react-snippets.mjs      React snippets type-check
```

## Assets

Icons, country flags and brand logos are enums in code and plain property-less
components in Figma, so their 1,200 mappings are generated rather than written:

```bash
node scripts/generate-asset-templates.mjs                # everything
node scripts/generate-asset-templates.mjs flags swiftui  # one of each
```

It cross-checks each manifest against that platform's enum **in both directions**
and fails rather than emitting a broken mapping. Only checking manifest → enum
would catch a deleted asset but stay silent on an added one, which is the
direction that actually happens: an icon lands in code and quietly has no
mapping.

Every generated template carries the repo's `DO NOT MODIFY THIS FILE MANUALLY`
banner, and the directories are marked `linguist-generated` in `.gitattributes`,
so GitHub collapses them in diffs and leaves them out of language statistics. They
stay committed on purpose — what is published to Figma should be inspectable in
git, and `git diff --exit-code` after regenerating is what proves the two agree.

A code enum entry with no Figma component is recorded in the manifest's
`knownUnmapped` list, so the gap stays visible instead of being tolerated
silently. Today that is one flag, `CD-congo-democratic-republic`.

Brand logos are not one-to-one: Figma ships a `-dark` component per brand, and
`BrandLogo` resolves the dark artwork from the theme, so both nodes reference
the same enum entry — 50 templates over 25 entries.

Each asset emits a bare enum reference (`LemonadeIcons.Search`,
`LemonadeCountryFlag.aCAscensionIsland`), because that is what every consumer
takes. Templates whose parameter is a composable or view slot wrap it
themselves.

Each label is published separately from its own config, which is the structure
Figma documents for multi-framework repos.

The `React` label reads `connect-react/` and emits TypeScript, written the same way as the
other two: Code Connect v2 dropped the framework-specific parsers, so React is not a native
parser here either — every label is `parser: "html"` with tagged templates.

Web has no asset templates: an icon reaches a React call site as a name, not an enum entry,
so there is nothing to map one-to-one. The React `Icon` template reads the swapped
instance's name instead of running its template, which is what Compose does. Figma names its
icon components exactly as the package names the files, so no translation is needed — and
because a name that failed to read would fall back to another valid icon and type-check
anyway, the checker stubs a distinctive glyph and fails if a template that asks for the
swapped asset does not emit it.

`npm run check` renders every React template for every combination of its enum and boolean
properties and hands the snippets to `tsc` against the component sources, so a prop the
component does not take, an enum spelled the platform's way, or a placeholder that is not a
valid expression fails offline. It derives the combinations from each template's own
`getEnum` maps and reports the total it checked, so a vocabulary added in Figma is covered
without editing the checker.

**No config is named `figma.config.json` on purpose.** That is the CLI's
default filename, so a bare `figma connect publish` would silently publish just
that one platform and report success. Always pass `--config`.

Templates are **parserless** — they emit Kotlin, Swift or TypeScript as strings via a
tagged template. The pinned CLI exposes `code`, `html`, `kotlin`, `swift` and `tsx`; there
is no `typescript`, and an undefined tag throws inside Figma, which publishes as an empty
snippet rather than failing the upload. React uses `` figma.code`...` ``. Nothing is added to `kmp/ui` or
`swiftui/Sources`, so this has no effect on either published API surface or the
Binary Compatibility Validator baseline.

File keys live only in `documentUrlSubstitutions`; templates reference
`<LEMONADE_COMPONENTS>`, `<LEMONADE_ICONS>` and `<LEMONADE_FLAGS>`.

## Validate

```bash
cd figma && npm ci
npm run check
FIGMA_ACCESS_TOKEN="$FIGMA_CODE_CONNECT_TOKEN" npm run validate
```

`npm run check` needs no token. It reads the templates against the Kotlin and
Swift sources and fails when a snippet would not compile as pasted: an import
that does not resolve, a Lemonade name used without its import, a Compose named
argument no overload takes, a Swift labelled argument out of declaration order,
or a `// source=` link to a missing file. It reads template source rather than
running templates, so it cannot tell which conditional arguments appear
together — a Swift call needing two closures that are emitted under separate
conditions passes.

`--dry-run` writes nothing, but it **still needs a token** — it resolves nodes
against the file before reporting, and exits 1 without one. CI therefore needs
the token as a secret.

Two other things it will not do:

- A config whose `include` glob matches **zero** templates is an error, not a
  no-op. Both `connect/` and `connect-swiftui/` must contain at least one
  template for validation to pass.
- It cannot catch Figma-side drift, and neither can `check`. If a designer
  renames a property, `getEnum` silently returns `undefined` and the snippet
  degrades without failing.

## Publish

Needs a Figma personal access token with `file_code_connect:write` and
`file_content:read`. See the `publish-figma-connect` skill for the full
procedure, including first-run setup on a new machine.

```bash
FIGMA_ACCESS_TOKEN="$FIGMA_CODE_CONNECT_TOKEN" npm run publish:compose
FIGMA_ACCESS_TOKEN="$FIGMA_CODE_CONNECT_TOKEN" npm run publish:swiftui
```

Publishing writes to the shared team library. **Publish both labels**, and never
a platform's components without its assets — Figma resolves a nested icon by
node, and a label with no template for that node falls back to another label's,
so a missing SwiftUI icon renders the *Kotlin* snippet inside a Swift call.

Labels are independent namespaces, so publishing `React` from here owns that label
outright, replacing any mapping another repo set. That is intended: the web components
live here now. Until a template exists under `connect-react/`, the config matches
nothing and `publish:react` errors rather than publishing an empty label.

## A note on auditing coverage

Do not audit Figma-against-code by matching names. Several components differ in
name between the two without being unmapped: `Selection List Item` is
`SelectListItem` in code, and `Divider` is `HorizontalDivider` and
`VerticalDivider`. A name-matching pass reports both as missing on one side. Any
"this exists in Figma but not in code" claim needs checking by hand before it is
acted on.

## Components

Forty components on both platforms, seven Compose-only ones (`Dropdown`,
`DropdownItem`, `BottomTabBar`, `BottomSheet`, `TimePicker`, `TimeInput`,
`TimePickerDialog`), and ten internal parts they nest, all hand-written. A few
needed more than a property lookup:

- `SegmentedControl` numbers the selected segment from 1 in Figma while
  `selectedTab` is a 0-based index; the template converts. Its tabs resolve
  through `SegmentedControlTab{Large,Small}`, which map the internal `_Button`
  components onto `TabButtonProperties`, so the snippet carries the designer's
  real labels and icons. Those are the only internal `_` components worth
  connecting — the child has a genuine code representation the parent cannot
  otherwise obtain. It falls back to `"Tab 1".."Tab n"` if no tab resolves.
- `TextFieldWithSelector` maps like `TextField`, and its selector becomes the
  `leadingContent` the code leaves to the caller: the designer's asset (flag,
  icon or brand logo), the selector text and a chevron, laid out as in the
  component's KDoc. The template reads those straight off the nested
  `Selector Type` and `Asset` instances, so the parts need no templates of their
  own. An `Image` asset has no source to carry over and emits a placeholder.
- `Toast`'s message is a plain text layer rather than a property, read with
  `findText('Label')`. Its icon is baked into the Success and Error variants, so
  the swap is only emitted for Neutral.
- `Notice` binds its icon swap only on the Neutral variants; the other voices
  bake their icon in. A Neutral swap becomes `icon`, except the default heart,
  which the code already draws when `icon` is left out.
- `Chip` folds disabled into `Interaction State` instead of a separate flag, and
  has no slot overload — its Figma slots map onto `leadingIcon`/`trailingIcon`.
  The trailing slot holds the internal `Chip Trailing Options`, which has no
  code equivalent, so only `leadingIcon` is emitted.
- SwiftUI rejects a trailing comma in an argument list, so those templates
  compose optional arguments with a **leading** comma. Kotlin permits either.
- `TextField.input` is a `Binding` on SwiftUI, so the snippet emits
  `.constant("…")` — it keeps the designed text visible and compiles as written;
  swap it for real `@State` when wiring the screen up. `TextArea` does the same.
- `TextArea`'s counter is a text property ("0/1000"), so the template reads the
  number after the slash as `maxLength`, and emits a `// TODO:` when the text has
  no number. The leading and trailing slots it inherited from `TextField` have no
  code equivalent and are not read.
- `ProgressStepper`'s `value` ("2/3") becomes `completedSteps`, the number before
  the slash. With `hasStepTitle?` on, the template reads each `.Stepper Item`'s
  title and subheading; with it off, it emits three empty items. The library
  only has three-step variants, so a stepper of any other length can't come
  from Figma.

- `SearchField`'s query and placeholder are text layers rather than properties,
  read with `findText('Value')` / `findText('Placeholder')`. In the filled
  variant Figma hides the placeholder layer, so the snippet carries no
  `placeholder` there — faithful to the design, but a real field usually wants
  one.
- `BoxSelection`'s `◇ Background` includes `N/A`, which is the Outlined variant
  where the background does not apply. That maps to omitting the argument rather
  than inventing a value.

- `SymbolContainer` has four content modes and both platforms have four matching
  overloads, but they do not line up one-to-one. Icon and Text map directly;
  **Brand Logo** has no overload of its own and renders through the content slot
  as a nested `BrandLogo`; **Image** has no source in Figma to carry over, so the
  slot is emitted with a TODO for the developer to fill.
- Figma calls SymbolContainer's amber voice **`Caution`** while the enum calls
  it `Warning`. The template maps across it, but the library disagreeing with
  itself is worth fixing at source — and a rename is exactly the change
  `getEnum` degrades to `undefined` on, silently, until someone republishes.
- `Symbol Container (Themed)` is a separate Figma set that maps to the `theme:`
  overloads, Icon and Text only. `◇ Theme` value `Violet Subtle` becomes
  `ThemedHue.Violet.subtle` / `.violet.subtle`. The Compose overloads are
  `@ExperimentalLemonadeApi`, so its snippet carries a NOTE about opting in.
  `Tag (Themed)` works the same way and maps to Tag's `theme:` overload.

- `Tabs` resolves its tab children the way SegmentedControl does, through a
  `TabItem` template on the internal `_Tab Item` component. Its `◇ Items` variant
  tops out at `5+`, but the tabs are real named instances, so the count comes
  from resolving them — the `5+` variant lays out nine. Selection is a property
  of each tab in Figma and an index on the parent, so the child surfaces it
  through `metadata.props` and the parent folds it into `selectedIndex`.

- **Slots.** Interpolating `getSlot()` into a Kotlin or Swift snippet emits
  React-shaped `<LeadingSlot_1 />`, because Figma hoists an instance-bearing
  `SLOT` into nested functions. Templates read slots through
  `shared/render.ts` instead, which renders the Lemonade components listed in
  `getSlot(name).connectedInstances` into the lambda. A slot holding none of
  them (empty, text, an unconnected internal part, or a component mapped only
  under another label, which has no `codeConnectId()` here) keeps its `/* … */`
  placeholder; SwiftUI's required closures take `{ EmptyView() }` when the slot
  is hidden. The helper also covers two platform quirks:
  - A nested snippet keeps its own indentation, so the `CODE` sections of each
    example are re-indented before interpolating.
  - Figma passes imports up only one level: a child's result carries its own
    imports but not its children's. The helper collects the imports of every
    child it renders for the template to re-export, and a template that
    interpolates an asset swap lists that asset's enum import itself. Without
    both, a Card holding a ListItem holding an Icon would lose the Icon's
    imports.

  An enum-typed parameter reads the glyph of the Icon its slot holds, which is
  how `Tile` fills its required `icon` and `Chip` its `leadingIcon`.
  `INSTANCE_SWAP` properties inline directly. Templates are bundled at publish
  time, so a helper import costs nothing at runtime; helpers must live under
  `figma/` outside the `connect*/**/*.figma.ts` globs.
- `Tooltip` maps all thirteen indicator placements. `History Timeline` reads
  its rows from `Items Slot`. An Events row reads its text from the nested
  content instance and its voice and current flag from its indicator, and the
  current row becomes `currentIndex`. A Steps row reports its indicator's
  Completed, Current, Error or Next state instead; `shared/history.ts` folds
  those into `currentIndex`, and an Error row gets `voice = Critical`.

- `SwipeActionRow` maps its placement onto `leadingActions` or
  `trailingActions`, and renders its row content from the `Sliding Item` slot.
  The actions list stays empty with a TODO: the actions are `SwipeAction` data
  objects, which the `.Icon Button Circular` buttons the design draws them with
  cannot carry.

- `.Icon Button Circular` is `IconButton` with `shape = Circular`. It shares its
  mapping with `Icon Button` through `shared/icon-button.ts`. `BottomTabBar`
  renders its `Action Slot` into `floatingActionButton` when `◉ Show Action` is
  on; a ghost action gets a NOTE, because the design draws it on `bgDefault`
  with the Xlarge shadow and `IconButton` has no parameter for either.

- `Divider` is one Figma component over two composables: `Orientation` picks
  between `HorizontalDivider` and `VerticalDivider` rather than being a
  parameter. Only the horizontal one takes a label, which is why the labelled
  variant has no vertical counterpart in code.
- Figma merges a nested child's imports into its parent's snippet, so a child
  template owns the imports for what it emits and the parent does not repeat
  them. A nested component mapped only under another label leaks that label's
  imports into the parent: an unmapped component degrades its parents' snippets
  as well as losing its own.

- `Card` reads its header and footer from the nested `Card Heading` and
  `Card Footer Action` instances, which map onto `CardHeaderConfig` and
  `CardFooterActionConfig`. Code Connect skips hidden layers, and the library's
  own Card variants hide both, so a header or footer only appears in snippets for
  instances with `◉ Show Heading` / `◉ Show Footer Action` switched on.

- The list-item family keeps its strings in **text layers**, not properties, so
  `ListItem`, `ResourceListItem` and `ActionListItem` all read them with
  `findText`. The booleans beside them only toggle visibility. Layer names are
  case-sensitive and inconsistent — `Top label` and `Support text` are not
  title-cased the way `Label` and `Description` are.

- `SelectListItem` is `Selection List Item` in Figma, and its borderless variant
  is `Ghost` there against `Plain` in the enum. Neither is a gap, but both are
  the kind of near-miss that a name-based audit reports as missing — see below.

- `DatePicker` carries one decision and no data. Its Figma component has no
  properties of its own: the calendar is assembled from building blocks, and the
  locale data the code needs — a `monthFormatter` and `weekdayAbbreviations` —
  is not something a design can express. What the design does say is whether a
  range is selected, which lives on the week building blocks, so those are
  connected to surface it and the picker resolves to `DatePicker` or
  `DateRangePicker` accordingly. `.Date Picker /Months` is left unconnected: the
  code has no grid of months to pick from.

- `PinCode` has a disabled state in Figma that neither platform implements, so a
  disabled design carries a NOTE saying so rather than a silently normal snippet.

- The skeletons are three Figma components over three composables. Figma names
  the `Single Line` heights one step above `LemonadeSkeletonSize` — its `Small`
  is the `size-400` line the code calls `XSmall` — so the template matches on the
  height token rather than the name, and the code's `XXXLarge` has no Figma
  variant. The circle has no size property and is drawn at 40px, which is
  `XXLarge`; a resized instance does not carry its size over. `BlockSkeleton` has
  a fixed height and radius, so every `Block` variant emits a NOTE.

- A Compose-only component still gets a SwiftUI template, a one-line NOTE
  saying there is no SwiftUI equivalent. A label with no template for a node
  falls back to another label's, so without it the SwiftUI panel would show a
  foreign snippet.

- `findLayers` with `traverseInstances: true` returns layers **last to first**.
  Templates that list children in order (`BottomTabBar`'s tabs, `Dropdown`'s
  items, `HistoryTimeline`'s rows) search one level at a time without it, which
  keeps document order. `Dropdown` walks its sections, then each section's
  items, and flattens them: the code has no sections, so a design with headings,
  dividers or item support text gets a NOTE.

- The time pickers map Figma's Android sets. Each snippet opens with the
  `rememberLemonadeTimePickerState` call the component needs, seeded with the
  designed hour and minute: a 12-hour design is converted to the code's 0-23
  hour through its AM/PM toggle, and `◇ Format` sets `is24Hour`. The dialog's
  Dial and Input sets pick `initialDisplayMode`. Its two accessibility labels
  have no source in the design, so they are emitted as English literals, and
  the dial's `◇ Orientation` is left to the component, which lays itself out
  by window size.
- Code Connect names the time fields inside the dial's nested `Time Input`
  after that component's own building block, not the one Figma shows there, so
  `shared/time.ts` matches either name.

- `BottomSheet` is one composable over two Figma sets: `Sheet - Full Screen`
  adds `skipPartiallyExpanded = true`. The code sheet has no header, so the Top
  Bar's title and subheading become `Text` in the content, as in the
  component's KDoc, and its grabber drives `showDragHandle`. The body slot holds
  a placeholder frame in the library and stays a placeholder; the iOS-only
  `Stacked` variant, keyboard and home indicator have no code equivalent.

### Deliberately unmapped

- `◇ Interaction State` and `📱 Device` everywhere — the former is runtime state
  driven by `interactionSource`, the latter has no code equivalent.
- `Link`'s `Show Indicator` — no code equivalent.
- `SearchField`'s trailing slot — it holds the clear button, which the code owns
  through `dismissible` / `onInputClear` rather than exposing as content.
- `optionalIndicator = "Optional"` maps Figma's boolean onto a `String?`.
  "Optional" is the literal every call site in the repo uses, on both platforms.
  Note the snippet therefore emits English copy that a consumer shipping in
  another locale has to replace.
