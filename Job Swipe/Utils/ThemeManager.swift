//
//  ThemeManager.swift
//  Job Swipe
//

import SwiftUI

enum AppTheme: String, CaseIterable {
    case system, light, dark

    var label: String {
        switch self {
        case .system: return "Системная"
        case .light:  return "Светлая"
        case .dark:   return "Тёмная"
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light:  return "sun.max.fill"
        case .dark:   return "moon.fill"
        }
    }

    /// nil = follow the device setting.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}

final class ThemeManager: ObservableObject {
    @AppStorage("appTheme") private var stored: String = AppTheme.dark.rawValue {
        didSet { objectWillChange.send() }
    }

    var theme: AppTheme {
        get { AppTheme(rawValue: stored) ?? .dark }
        set { stored = newValue.rawValue }
    }

    var colorScheme: ColorScheme? { theme.colorScheme }
}
