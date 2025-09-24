import SwiftUI

struct LiquidGlassBackground: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    
    var cornerRadius: CGFloat
    var tint: Color
    var shadowOpacity: Double
    
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(Color.white.opacity(colorScheme == .dark ? 0.2 : 0.35), lineWidth: 0.8)
                            .blendMode(.overlay)
                    )
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(colorScheme == .dark ? tint.opacity(0.55) : tint)
                            .blur(radius: 28)
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(color: Color.black.opacity(shadowOpacity), radius: 20, x: 0, y: 12)
    }
}

extension View {
    func liquidGlass(cornerRadius: CGFloat = 24, tint: Color = Color.white.opacity(0.22), shadowOpacity: Double = 0.18) -> some View {
        modifier(LiquidGlassBackground(cornerRadius: cornerRadius, tint: tint, shadowOpacity: shadowOpacity))
    }
}
