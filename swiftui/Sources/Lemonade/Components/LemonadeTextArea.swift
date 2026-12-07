import SwiftUI

// MARK: - TextArea Component

public extension LemonadeUi {
    /// Text Area component for multi-line text input, with optional label, support text,
    /// character counter, and error state. The box keeps a fixed height and scrolls its
    /// content once the text outgrows it. To size the box to its text instead, use the
    /// overload that takes `lineLimits`.
    ///
    /// The return key inserts a new line, so on iOS a "Done" button above the keyboard closes it.
    /// Hide the button with `.lemonadeKeyboardDoneButton(false)`.
    ///
    /// ## Usage
    /// ```swift
    /// LemonadeUi.TextArea(
    ///     input: $text,
    ///     label: "What happened",
    ///     optionalIndicator: "Optional",
    ///     placeholderText: "For example: I didn't make this payment",
    ///     maxLength: 1000
    /// )
    /// ```
    ///
    /// - Parameters:
    ///   - input: The inputted text (Binding)
    ///   - onInputChanged: Callback when the user inputs content
    ///   - label: Label displayed above the text area
    ///   - optionalIndicator: Optional text displayed on the right of the label
    ///   - supportText: Support text displayed below the text area
    ///   - placeholderText: Placeholder text when the text area is empty
    ///   - errorMessage: Error message displayed when error is true
    ///   - maxLength: Shows a `count/maxLength` counter below the text area, in UTF-16 code
    ///     units (an emoji can count as 2). Input is never blocked: past the limit the counter
    ///     turns critical, and the caller should show an `errorMessage` and hold back submission
    ///     until the text is shortened
    ///   - height: Height of the input box, excluding the label and the text below it
    ///   - error: Whether the text area has an error
    ///   - enabled: Whether the text area is enabled
    /// - Returns: A styled TextArea view
    static func TextArea(
        input: Binding<String>,
        onInputChanged: ((String) -> Void)? = nil,
        label: String? = nil,
        optionalIndicator: String? = nil,
        supportText: String? = nil,
        placeholderText: String? = nil,
        errorMessage: String? = nil,
        maxLength: Int? = nil,
        height: CGFloat = 180,
        error: Bool = false,
        enabled: Bool = true
    ) -> some View {
        LemonadeTextAreaView(
            input: input,
            onInputChanged: onInputChanged,
            label: label,
            optionalIndicator: optionalIndicator,
            supportText: supportText,
            placeholderText: placeholderText,
            errorMessage: errorMessage,
            maxLength: maxLength,
            height: height,
            lineLimits: nil,
            error: error,
            enabled: enabled
        )
    }

    /// Text Area component for multi-line text input that grows with its text, with optional
    /// label, support text, character counter, and error state. The box is never shorter than
    /// the first value of `lineLimits` or taller than the last. Past the last line its content
    /// scrolls. While the field is empty the box keeps the first value, and a longer
    /// placeholder is cut to fit it.
    ///
    /// The return key inserts a new line, so on iOS a "Done" button above the keyboard closes it.
    /// Hide the button with `.lemonadeKeyboardDoneButton(false)`.
    ///
    /// ## Usage
    /// ```swift
    /// LemonadeUi.TextArea(
    ///     input: $text,
    ///     lineLimits: 1...5,
    ///     placeholderText: "Write a message"
    /// )
    /// ```
    ///
    /// - Parameters:
    ///   - input: The inputted text (Binding)
    ///   - lineLimits: The fewest and most lines of text the box shows. The range must start
    ///     at 1 or more
    ///   - onInputChanged: Callback when the user inputs content
    ///   - label: Label displayed above the text area
    ///   - optionalIndicator: Optional text displayed on the right of the label
    ///   - supportText: Support text displayed below the text area
    ///   - placeholderText: Placeholder text when the text area is empty
    ///   - errorMessage: Error message displayed when error is true
    ///   - maxLength: Shows a `count/maxLength` counter below the text area, in UTF-16 code
    ///     units (an emoji can count as 2). Input is never blocked: past the limit the counter
    ///     turns critical, and the caller should show an `errorMessage` and hold back submission
    ///     until the text is shortened
    ///   - error: Whether the text area has an error
    ///   - enabled: Whether the text area is enabled
    /// - Returns: A styled TextArea view
    static func TextArea(
        input: Binding<String>,
        lineLimits: ClosedRange<Int>,
        onInputChanged: ((String) -> Void)? = nil,
        label: String? = nil,
        optionalIndicator: String? = nil,
        supportText: String? = nil,
        placeholderText: String? = nil,
        errorMessage: String? = nil,
        maxLength: Int? = nil,
        error: Bool = false,
        enabled: Bool = true
    ) -> some View {
        precondition(lineLimits.lowerBound >= 1, "TextArea lineLimits must start at 1 or more, was \(lineLimits)")
        return LemonadeTextAreaView(
            input: input,
            onInputChanged: onInputChanged,
            label: label,
            optionalIndicator: optionalIndicator,
            supportText: supportText,
            placeholderText: placeholderText,
            errorMessage: errorMessage,
            maxLength: maxLength,
            height: nil,
            lineLimits: lineLimits,
            error: error,
            enabled: enabled
        )
    }
}

// MARK: - Internal TextArea View

private struct LemonadeTextAreaView: View {
    @Binding var input: String
    let onInputChanged: ((String) -> Void)?
    let label: String?
    let optionalIndicator: String?
    let supportText: String?
    let placeholderText: String?
    let errorMessage: String?
    let maxLength: Int?
    let height: CGFloat?
    let lineLimits: ClosedRange<Int>?
    let error: Bool
    let enabled: Bool

    @State private var localFocus = false
    @Environment(\.lemonadeTextFieldFocus) private var externalFocus

    private var focusBinding: Binding<Bool> { externalFocus ?? $localFocus }
    private var isFocused: Bool { focusBinding.wrappedValue }
    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: LemonadeTheme.spaces.spacing50) {
            TextFieldLabelRow(label: label, optionalIndicator: optionalIndicator, enabled: enabled)
                .accessibilityHidden(true)

            fieldContainer
                .environment(
                    \.lemonadeFieldAccessibilityLabel,
                    textFieldAccessibilityLabel(label: label, optionalIndicator: optionalIndicator, placeholder: placeholderText)
                )

            TextFieldSupportText(
                supportText: supportText,
                errorMessage: errorMessage,
                error: error,
                enabled: enabled,
                counter: maxLength.map { limit in "\(input.utf16.count)/\(limit)" },
                counterOverLimit: maxLength.map { limit in input.utf16.count > limit } ?? false
            )
        }
        .animation(.easeInOut(duration: 0.15), value: isFocused)
        .animation(.easeInOut(duration: 0.15), value: error)
    }

    @ViewBuilder
    private var fieldContainer: some View {
        if let lineLimits {
            TextAreaLineLimitsSizer(text: textAreaSizingText(input: input), lineLimits: lineLimits)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .overlay(alignment: .topLeading) { fieldContent }
                .padding(LemonadeTheme.spaces.spacing400)
                .modifier(containerModifier(minHeight: 0))
        } else {
            let height = height ?? 180
            fieldContent
                .padding(LemonadeTheme.spaces.spacing400)
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .topLeading)
                .modifier(containerModifier(minHeight: height))
        }
    }

    private var fieldContent: some View {
        ZStack(alignment: .topLeading) {
            if input.isEmpty, let placeholderText = placeholderText {
                LemonadeUi.Text(
                    placeholderText,
                    textStyle: LemonadeTypography.shared.bodyMediumRegular,
                    color: LemonadeTheme.colors.content.contentSecondary,
                    maxLines: lineLimits?.lowerBound
                )
                .accessibilityHidden(true)
            }

            LemonadeTextAreaInput(
                input: $input,
                isFocused: focusBinding,
                enabled: enabled,
                onInputChanged: onInputChanged
            )
        }
    }

    private func containerModifier(minHeight: CGFloat) -> TextFieldContainerModifier {
        TextFieldContainerModifier(
            backgroundColor: textFieldBackgroundColor(enabled: enabled, error: error, isFocused: isFocused, isHovered: isHovered),
            borderColor: textFieldBorderColor(enabled: enabled, isFocused: isFocused, error: error),
            enabled: enabled,
            isFocused: isFocused,
            cornerRadius: TextFieldConstants.cornerRadius,
            minHeight: minHeight,
            isHovered: $isHovered
        )
    }
}

// MARK: - Line Limits Sizer

/// The text the box is measured with. `Text` drops trailing whitespace and a trailing newline
/// that the input keeps on screen, so a zero-width space after the input keeps them in the layout.
func textAreaSizingText(input: String) -> String {
    input + "\u{200B}"
}

#if !canImport(UIKit)
/// The macOS `TextEditor` keeps this padding on each side of every line, so its lines wrap
/// narrower than the sizing text.
private let macTextEditorLineFragmentPadding: CGFloat = 5
#endif

/// Invisible text in the input's style that gives the box its height in the same layout pass,
/// so a field opened with text already in it starts at the right height.
private struct TextAreaLineLimitsSizer: View {
    let text: String
    let lineLimits: ClosedRange<Int>

    var body: some View {
        ZStack(alignment: .topLeading) {
            sizingText(Array(repeating: "\u{200B}", count: lineLimits.lowerBound).joined(separator: "\n"), maxLines: nil)
            sizingText(text, maxLines: lineLimits.upperBound)
        }
        #if !canImport(UIKit)
        .padding(.horizontal, macTextEditorLineFragmentPadding)
        #endif
        .hidden()
        .accessibilityHidden(true)
    }

    private func sizingText(_ value: String, maxLines: Int?) -> some View {
        LemonadeUi.Text(
            value,
            textStyle: LemonadeTypography.shared.bodyMediumRegular,
            color: LemonadeTheme.colors.content.contentPrimary,
            maxLines: maxLines
        )
    }
}

// MARK: - Input

#if canImport(UIKit)
private struct LemonadeTextAreaInput: View {
    @Binding var input: String
    @Binding var isFocused: Bool
    let enabled: Bool
    let onInputChanged: ((String) -> Void)?

    var body: some View {
        LemonadeUITextView(
            text: $input,
            isFocused: $isFocused,
            isEnabled: enabled,
            textStyle: LemonadeTypography.shared.bodyMediumRegular,
            textColor: LemonadeTheme.colors.content.contentPrimary,
            onTextChange: onInputChanged
        )
    }
}
#else
private struct LemonadeTextAreaInput: View {
    @Binding var input: String
    @Binding var isFocused: Bool
    let enabled: Bool
    let onInputChanged: ((String) -> Void)?

    @FocusState private var editorFocused: Bool

    var body: some View {
        textEditor
            .font(LemonadeTypography.shared.bodyMediumRegular.font)
            .foregroundStyle(LemonadeTheme.colors.content.contentPrimary)
            .tint(LemonadeTheme.colors.content.contentPrimary)
            .focused($editorFocused)
            .modifier(FieldAccessibilityLabel())
            .disabled(!enabled)
            .onChange(of: input) { newValue in
                onInputChanged?(newValue)
            }
            .onAppear { if editorFocused != isFocused { editorFocused = isFocused } }
            .onChange(of: editorFocused) { isFocused = $0 }
            .onChange(of: isFocused) { newValue in
                if editorFocused != newValue { editorFocused = newValue }
            }
    }

    @ViewBuilder
    private var textEditor: some View {
        if #available(macOS 13.0, *) {
            TextEditor(text: $input)
                .scrollContentBackground(.hidden)
        } else {
            TextEditor(text: $input)
        }
    }
}
#endif

// MARK: - Previews

#if DEBUG
struct LemonadeTextArea_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: LemonadeTheme.spaces.spacing600) {
            LemonadeUi.TextArea(
                input: .constant(""),
                label: "What happened",
                optionalIndicator: "Optional",
                supportText: "Anything you add helps us look into it.",
                placeholderText: "For example: I didn't make this payment",
                maxLength: 1000
            )

            LemonadeUi.TextArea(
                input: .constant("I didn't make this payment."),
                label: "What happened",
                errorMessage: "Tell us a bit more",
                maxLength: 1000,
                error: true
            )

            LemonadeUi.TextArea(
                input: .constant(""),
                lineLimits: 1...5,
                label: "Message",
                placeholderText: "Starts at one line and grows up to five"
            )
        }
        .padding()
    }
}
#endif
