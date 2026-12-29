import SwiftUI
import BackMenu

public enum BackStyle {
    public static let panelRadius: CGFloat = 18
    public static let cardRadius: CGFloat = 14
    public static let controlRadius: CGFloat = 8
    public static let badgeRadius: CGFloat = 4
    public static let cardPadding: CGFloat = 16
    public static let gridSpacing: CGFloat = 14
    public static let sectionSpacing: CGFloat = 18
    public static let title = Font.title2.bold()
    public static let heading = Font.headline
    public static let accent = Color.accentColor

    public static func menuIcon(_ svg: String, name: String) -> NSImage? {
        BKMenuTemplate(svg, name)
    }

    @MainActor public static func headingLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .preferredFont(forTextStyle: .headline)
        return label
    }

    public static func permission(_ name: String, granted: Bool, actionable: Bool = false) -> String {
        name + (granted ? " 허용됨" : actionable ? " 허용…" : " 필요")
    }
}

public extension View {
    func backSettingsForm() -> some View {
        formStyle(.grouped).tint(BackStyle.accent)
    }
}

public struct BackIconButton: View {
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false
    private let symbol: String
    private let title: String
    private let action: () -> Void

    public init(_ symbol: String, _ title: String, action: @escaping () -> Void) {
        self.symbol = symbol
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
                .background(hovering && enabled ? Color.primary.opacity(0.12) : .clear,
                            in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(title)
        .accessibilityLabel(Text(title))
    }
}
