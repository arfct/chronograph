import SwiftUI

/// The settings every widget type shares. This is the only place they appear
/// in the app: the Settings sheet on iOS and macOS, the Settings page on watchOS.
struct AppearanceSettings: View {
  @AppStorage(Keys.defaultFontStyle, store: AppSettings.suite)
  private var fontStyle: FontStyle = .normal
  @AppStorage(Keys.defaultFontSize, store: AppSettings.suite)
  private var fontSize: FontSize = .medium
  @AppStorage(Keys.defaultBackgroundColor, store: AppSettings.suite)
  private var backgroundColor = ""
  @AppStorage(Keys.defaultAccentColor, store: AppSettings.suite)
  private var accentColor = ""
  @AppStorage(Keys.compactTime, store: AppSettings.suite)
  private var compactTime = true
  @AppStorage(Keys.tokenizeParens, store: AppSettings.suite)
  private var wrapParentheses = false
  @AppStorage(Keys.brailleMode, store: AppSettings.suite)
  private var legacyBrailleMode = false
  @AppStorage(Keys.obfuscation, store: AppSettings.suite)
  private var obfuscationRaw = ""

  private var obfuscation: Binding<ObfuscationStyle> {
    Binding(
      get: { ObfuscationStyle.resolve(rawValue: obfuscationRaw, legacyBrailleMode: legacyBrailleMode) },
      set: { obfuscationRaw = $0.rawValue }
    )
  }

  var body: some View {
    Section {
      Picker("Font Style", selection: $fontStyle) {
        ForEach(FontStyle.styles, id: \.self) { style in
          Text(FontStyle.caseDisplayRepresentations[style]?.title ?? "\(style.rawValue)").tag(style)
        }
      }
      .navigationLinkPickerOnWatch()

      Picker("Font Size", selection: $fontSize) {
        ForEach(FontSize.sizes, id: \.self) { size in
          Text(FontSize.caseDisplayRepresentations[size]?.title ?? "\(size.rawValue)").tag(size)
        }
      }
      .navigationLinkPickerOnWatch()

      colorRow("Background", selection: $backgroundColor, presets: WidgetColorPreset.backgrounds)
      colorRow("Accent", selection: $accentColor, presets: WidgetColorPreset.accents)
    } header: {
      Text("Appearance")
    } footer: {
#if os(watchOS)
      Text("Used by every widget on this watch.")
#else
      Text("Used by every widget. To change one widget, edit it and replace App Default with its own value.")
#endif
    }

    Section {
      Toggle("Compact Time", isOn: $compactTime)
      Toggle("Wrap Parentheses", isOn: $wrapParentheses)
      Picker("Obfuscation", selection: obfuscation) {
        ForEach(ObfuscationStyle.allCases) { style in
          Text(style.displayName).tag(style)
        }
      }
      .navigationLinkPickerOnWatch()
    } header: {
      Text("Text")
    } footer: {
#if !os(watchOS)
      Text("Used by every widget. These can't be changed for one widget.")
#endif
    }
  }

  /// Presets everywhere, and any color where the system has a color picker.
  @ViewBuilder
  private func colorRow(_ title: String, selection: Binding<String>,
                        presets: [WidgetColorPreset]) -> some View {
#if os(watchOS)
    presetPicker(title, selection: selection, presets: presets)
#else
    HStack {
      presetPicker(title, selection: selection, presets: presets)
      ColorPicker("Custom \(title)", selection: Binding(
        get: { Color.withHex(selection.wrappedValue) ?? .clear },
        set: { color in
          if let hex = color.toHex() { selection.wrappedValue = "#\(hex)" }
        }))
        .labelsHidden()
    }
#endif
  }

  private func presetPicker(_ title: String, selection: Binding<String>,
                            presets: [WidgetColorPreset]) -> some View {
    Picker(title, selection: selection) {
      ForEach(WidgetColorPreset.options(presets, including: selection.wrappedValue)) { preset in
#if os(watchOS)
        HStack {
          Circle()
            .fill(Color.withHex(preset.hex) ?? .clear)
            .overlay(Circle().strokeBorder(.secondary, lineWidth: 1))
            .frame(width: 14, height: 14)
          Text(preset.name)
        }
        .tag(preset.hex)
#else
        Text(preset.name).tag(preset.hex)
#endif
      }
    }
    .navigationLinkPickerOnWatch()
  }
}

extension View {
  /// A wheel picker has no height inside a watch form; a row that pushes its
  /// options sizes itself. Other platforms keep their default style.
  @ViewBuilder func navigationLinkPickerOnWatch() -> some View {
#if os(watchOS)
    pickerStyle(.navigationLink)
#else
    self
#endif
  }
}
