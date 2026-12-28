import SwiftUI

public extension View {
    func panel() -> some View {
        background(.background.secondary, in: RoundedRectangle(cornerRadius: BackStyle.panelRadius))
            .overlay(RoundedRectangle(cornerRadius: BackStyle.panelRadius).stroke(.quaternary))
    }
}

