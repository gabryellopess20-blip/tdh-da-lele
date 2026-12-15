import SwiftUI

enum AppTheme {
    // Fundo escuro suave com nuance ameixa (idêntico à versão Android)
    static let darkBackground = Color(hex: 0x120E14)
    static let darkSurface = Color(hex: 0x1C1620)
    static let darkSurfaceElevated = Color(hex: 0x261E2C)
    static let darkSurfaceSelected = Color(hex: 0x3C1C31)
    static let darkBorder = Color(hex: 0x362A3D)

    // Paleta predominante rosa
    static let pinkPrimary = Color(hex: 0xF472B6)
    static let pinkVivid = Color(hex: 0xEC4899)
    static let pinkSoft = Color(hex: 0xFBCFE8)
    static let pinkGlow = Color(hex: 0xF9A8D4)
    static let pinkContainer = Color(hex: 0x4C1736)
    static let pinkOnPrimary = Color(hex: 0x2B071C)
    static let pinkMuted = Color(hex: 0x8C466D)
    static let pinkTrack = Color(hex: 0x331D2B)

    // Tipografia e feedback gentil
    static let textPrimary = Color(hex: 0xFDF2F8)
    static let textSecondary = Color(hex: 0xCBB6C4)
    static let textMuted = Color(hex: 0x8D7887)
    static let roseDanger = Color(hex: 0xFB7185)
    static let roseDangerContainer = Color(hex: 0x3D1723)

    static let pinkBarGradient = LinearGradient(
        colors: [pinkVivid, pinkPrimary, pinkGlow],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let pinkRingGradient = AngularGradient(
        colors: [pinkVivid, pinkPrimary, pinkGlow, pinkVivid],
        center: .center
    )
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
