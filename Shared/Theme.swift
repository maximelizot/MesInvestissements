import SwiftUI

extension Color {
    private static func duo(_ clair: UInt32, _ sombre: UInt32) -> Color {
        func ui(_ h: UInt32) -> UIColor { UIColor(red: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
        return Color(UIColor { ui($0.userInterfaceStyle == .dark ? sombre : clair) })
    }
    static let accentVert = duo(0x00713F, 0x4CD693)
    /// Fond des boutons : reste assez foncé pour un texte blanc.
    static let bouton = duo(0x00713F, 0x0A7F4A)
    static let hausse = duo(0x00713F, 0x4CD693), baisse = duo(0xB8262B, 0xFF8F8F)
    static let courbeVerte = duo(0x00A862, 0x1FB574), courbeRouge = duo(0xD9484C, 0xE06466)
    static let palette: [Color] = [duo(0x257DE0, 0x338CED), duo(0xF47230, 0xE76624), duo(0x00B894, 0x00A888), duo(0xF2A600, 0xD28E05), duo(0xEE7FAC, 0xE24D8B),
                                   duo(0x008A17, 0x0AAC23), duo(0x6A4CE2, 0x9887EF), duo(0xEC4647, 0xEB6263), duo(0x7D8681, 0x8B9A91)]
    static func serie(_ i: Int) -> Color { palette[palette.indices.contains(i) ? i : 8] }
    static func signe(_ x: Double) -> Color { x > 0.5 ? .hausse : x < -0.5 ? .baisse : .primary }
}
