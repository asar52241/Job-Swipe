//
//  ThemeManager.swift
//  Job Swipe
//

import SwiftUI

final class ThemeManager: ObservableObject {
    @AppStorage("isDarkMode") var isDark: Bool = true {
        didSet { objectWillChange.send() }
    }

    var colorScheme: ColorScheme { isDark ? .dark : .light }
}
