import SwiftUI

public extension View {
    func panel() -> some View {
        background(.background.secondary, in: RoundedRectangle(cornerRadius: BackStyle.panelRadius))
            .overlay(RoundedRectangle(cornerRadius: BackStyle.panelRadius).stroke(.quaternary))
    }

    func backCard(subtle: Bool = false) -> some View {
        background(
            subtle ? AnyShapeStyle(Color.primary.opacity(0.025)) : AnyShapeStyle(.background.secondary),
            in: RoundedRectangle(cornerRadius: BackStyle.cardRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: BackStyle.cardRadius, style: .continuous)
                .stroke(.quaternary)
        )
    }
}

