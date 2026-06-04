//
//  NeonTheme.swift
//  Job Swipe
//

import SwiftUI

struct NeonTheme {
    // Adaptive bg/surface/text — automatically switch with preferredColorScheme
    static let bg      = Color(adaptiveDark: "0C100E", light: "F6F7F4")
    static let surface = Color(adaptiveDark: "161B17", light: "FFFFFF")
    static let surface2 = Color(adaptiveDark: "1F2520", light: "F1F2EE")
    static let border  = Color(UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.06)
            : UIColor.black.withAlphaComponent(0.06)
    })
    static let text    = Color(adaptiveDark: "F4F6F2", light: "0C100E")
    static let muted   = Color(adaptiveDark: "7B827D", light: "6B7269")

    // Static accent colors — same in both modes
    static let accent     = Color(hex: "A3FF12")
    static let accentDark = Color(hex: "6FE800")
    static let accentText = Color(hex: "0C100E")
    static let passRed    = Color(hex: "FF6B6B")
    static let favGold    = Color(hex: "FBBF24")
    /// Humane rejection accent (per v-neon-conversation design).
    static let coral      = Color(hex: "FF7A6B")
    /// Dimmer than `muted` — for tertiary labels and subtle captions.
    static let mutedDim   = Color(adaptiveDark: "5A615B", light: "9AA097")

    static let cardRadius: CGFloat = 24
}

// MARK: - Color helpers

extension Color {
    /// Adaptive dark/light Color using UIColor trait-based initializer.
    init(adaptiveDark darkHex: String, light lightHex: String) {
        self.init(UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: darkHex)
                : UIColor(hex: lightHex)
        })
    }

    /// Hex-based Color (always the specified color, not adaptive).
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB,
                  red: Double(r) / 255,
                  green: Double(g) / 255,
                  blue: Double(b) / 255,
                  opacity: Double(a) / 255)
    }
}

extension UIColor {
    convenience init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, alpha: Double(a) / 255)
    }
}
