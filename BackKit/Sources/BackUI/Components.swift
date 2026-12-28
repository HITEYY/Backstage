import SwiftUI

public struct BackBadge: View {
    private let text: String
    private let tint: Color

    public init(_ text: String, tint: Color = .secondary) {
        self.text = text
        self.tint = tint
    }

    public var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                tint.opacity(0.14),
                in: RoundedRectangle(cornerRadius: BackStyle.badgeRadius, style: .continuous)
            )
    }
}

public struct BackCountBadge: View {
    private let text: String

    public init(_ count: Int, unit: String = "개") {
        self.text = "\(count)\(unit)"
    }

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Color.primary.opacity(0.06), in: Capsule())
    }
}

public struct BackStatusPill: View {
    private let text: String
    private let active: Bool
    private let tint: Color

    public init(_ text: String, active: Bool = false, tint: Color = .green) {
        self.text = text
        self.active = active
        self.tint = tint
    }

    public var body: some View {
        HStack(spacing: 5) {
            if active {
                Circle().fill(tint).frame(width: 7, height: 7).accessibilityHidden(true)
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(active ? tint : .secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            active ? tint.opacity(0.14) : Color.primary.opacity(0.06),
            in: Capsule()
        )
    }
}

public struct BackSectionHeader: View {
    private let title: String
    private let count: Int?
    private let unit: String

    public init(_ title: String, count: Int? = nil, unit: String = "개") {
        self.title = title
        self.count = count
        self.unit = unit
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(title).font(BackStyle.heading)
            if let count {
                BackCountBadge(count, unit: unit)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

public struct BackSearchHint: View {
    private let shortcut: String

    public init(_ shortcut: String = "⌘F") {
        self.shortcut = shortcut
    }

    public var body: some View {
        Text(shortcut)
            .font(.caption2.monospaced().weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(
                .quaternary.opacity(0.6),
                in: RoundedRectangle(cornerRadius: BackStyle.badgeRadius, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}

public struct BackFooterBar<Leading: View, Trailing: View>: View {
    private let leading: Leading
    private let trailing: Trailing

    public init(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.leading = leading()
        self.trailing = trailing()
    }

    public var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                leading
                Spacer()
                trailing
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }
}
