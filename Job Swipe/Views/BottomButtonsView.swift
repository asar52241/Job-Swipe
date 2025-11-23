//
//  BottomButtonsView.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import SwiftUI

// MARK: - Glass Action Button (iOS 26 Liquid Glass ready)
struct GlassActionButton: View {
    let icon: String
    let glowColor: Color
    let iconColor: Color
    let size: CGFloat
    let isPressed: Bool
    let isDisabled: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    init(
        icon: String,
        glowColor: Color,
        iconColor: Color? = nil,
        size: CGFloat = 70,
        isPressed: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.glowColor = glowColor
        self.iconColor = iconColor ?? glowColor
        self.size = size
        self.isPressed = isPressed
        self.isDisabled = isDisabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundColor(isDisabled ? .secondary : iconColor)
                .frame(width: size, height: size)
        }
        .buttonStyle(GlassButtonStyle(
            glowColor: glowColor,
            size: size,
            isPressed: isPressed,
            isDisabled: isDisabled
        ))
        .disabled(isDisabled)
    }
}

// MARK: - Glass Button Style
struct GlassButtonStyle: ButtonStyle {
    let glowColor: Color
    let size: CGFloat
    let isPressed: Bool
    let isDisabled: Bool

    @Environment(\.colorScheme) private var colorScheme

    // Adaptive colors
    private var adaptiveBorderColor: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.18)
            : Color.black.opacity(0.08)
    }

    private var adaptiveHighlightColor: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.15)
            : Color.white.opacity(0.7)
    }

    private var adaptiveShadowColor: Color {
        colorScheme == .dark
            ? glowColor.opacity(0.4)
            : glowColor.opacity(0.3)
    }

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed || isPressed

        ZStack {
            // Soft colored glow (shadow-like)
            if !isDisabled {
                Circle()
                    .fill(glowColor.opacity(pressed ? 0.4 : 0.25))
                    .frame(width: size, height: size)
                    .blur(radius: pressed ? 14 : 10)
            }

            // Main glass body
            Circle()
                .fill(.regularMaterial)
                .frame(width: size, height: size)

            // Colored tint overlay
            if !isDisabled {
                Circle()
                    .fill(glowColor.opacity(colorScheme == .dark ? 0.18 : 0.10))
                    .frame(width: size, height: size)
            }

            // Top highlight arc (glass shine)
            Circle()
                .trim(from: 0.0, to: 0.5)
                .stroke(
                    LinearGradient(
                        colors: [
                            adaptiveHighlightColor,
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.5
                )
                .frame(width: size - 2, height: size - 2)
                .rotationEffect(.degrees(-90))

            // Border
            Circle()
                .stroke(adaptiveBorderColor, lineWidth: 1)
                .frame(width: size, height: size)

            // Content (icon)
            configuration.label
        }
        .clipShape(Circle())
        .shadow(
            color: isDisabled ? .clear : adaptiveShadowColor,
            radius: pressed ? 12 : 8,
            x: 0,
            y: pressed ? 4 : 2
        )
        .scaleEffect(pressed ? 0.94 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: pressed)
    }
}

// MARK: - Small Glass Button (for Back/Undo)
struct SmallGlassButton: View {
    let icon: String
    let glowColor: Color
    let iconColor: Color
    let size: CGFloat
    let isPressed: Bool
    let isDisabled: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    init(
        icon: String,
        glowColor: Color,
        iconColor: Color? = nil,
        size: CGFloat = 58,
        isPressed: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.glowColor = glowColor
        self.iconColor = iconColor ?? glowColor
        self.size = size
        self.isPressed = isPressed
        self.isDisabled = isDisabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundColor(isDisabled ? .secondary : iconColor)
                .frame(width: size, height: size)
        }
        .buttonStyle(SmallGlassButtonStyle(
            glowColor: glowColor,
            size: size,
            isPressed: isPressed,
            isDisabled: isDisabled
        ))
        .disabled(isDisabled)
    }
}

// MARK: - Small Glass Button Style
struct SmallGlassButtonStyle: ButtonStyle {
    let glowColor: Color
    let size: CGFloat
    let isPressed: Bool
    let isDisabled: Bool

    @Environment(\.colorScheme) private var colorScheme

    private var adaptiveBorderColor: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.15)
            : Color.black.opacity(0.06)
    }

    private var adaptiveHighlightColor: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.12)
            : Color.white.opacity(0.6)
    }

    private var adaptiveShadowColor: Color {
        colorScheme == .dark
            ? glowColor.opacity(0.35)
            : glowColor.opacity(0.25)
    }

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed || isPressed

        ZStack {
            // Soft glow
            if !isDisabled {
                Circle()
                    .fill(glowColor.opacity(pressed ? 0.35 : 0.2))
                    .frame(width: size, height: size)
                    .blur(radius: pressed ? 12 : 8)
            }

            // Glass body
            Circle()
                .fill(.regularMaterial)
                .frame(width: size, height: size)

            // Colored tint
            if !isDisabled {
                Circle()
                    .fill(glowColor.opacity(colorScheme == .dark ? 0.15 : 0.08))
                    .frame(width: size, height: size)
            }

            // Top highlight
            Circle()
                .trim(from: 0.0, to: 0.5)
                .stroke(
                    LinearGradient(
                        colors: [
                            adaptiveHighlightColor,
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
                .frame(width: size - 2, height: size - 2)
                .rotationEffect(.degrees(-90))

            // Border
            Circle()
                .stroke(adaptiveBorderColor, lineWidth: 0.8)
                .frame(width: size, height: size)

            // Content
            configuration.label
        }
        .clipShape(Circle())
        .shadow(
            color: isDisabled ? .clear : adaptiveShadowColor,
            radius: pressed ? 10 : 6,
            x: 0,
            y: pressed ? 3 : 2
        )
        .scaleEffect(pressed ? 0.94 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: pressed)
    }
}

// MARK: - Bottom Buttons View
struct BottomButtonsView: View {
    let onLike: () -> Void
    let onPass: () -> Void
    let onFavorite: () -> Void
    let onUndo: (() -> Void)?
    let onBack: (() -> Void)?
    let isFavorited: Bool

    @State private var likePressed = false
    @State private var passPressed = false
    @State private var favoritePressed = false
    @State private var undoPressed = false
    @State private var backPressed = false

    // Button sizes
    private let mainButtonSize: CGFloat = 70
    private let smallButtonSize: CGFloat = 58

    // Glow colors (semantic)
    private let passColor = Color(red: 1.0, green: 0.3, blue: 0.3)       // Red - negative
    private let favoriteColor = Color(red: 1.0, green: 0.75, blue: 0.2)  // Gold - special
    private let likeColor = Color(red: 0.2, green: 0.8, blue: 0.4)       // Green - positive
    private let backColor = Color.orange                                  // Orange - navigation

    init(
        onLike: @escaping () -> Void,
        onPass: @escaping () -> Void,
        onFavorite: @escaping () -> Void,
        isFavorited: Bool = false,
        onUndo: (() -> Void)? = nil,
        onBack: (() -> Void)? = nil
    ) {
        self.onLike = onLike
        self.onPass = onPass
        self.onFavorite = onFavorite
        self.isFavorited = isFavorited
        self.onUndo = onUndo
        self.onBack = onBack
    }

    var body: some View {
        HStack {
            Spacer()

            HStack(spacing: 20) {
                // Back Button (optional)
                if let backAction = onBack {
                    SmallGlassButton(
                        icon: "chevron.left",
                        glowColor: backColor,
                        iconColor: backColor,
                        size: smallButtonSize,
                        isPressed: backPressed
                    ) {
                        triggerPress($backPressed, action: backAction)
                    }
                }

                // Undo Button (optional)
                if let undoAction = onUndo {
                    SmallGlassButton(
                        icon: "arrow.uturn.backward",
                        glowColor: backColor,
                        size: smallButtonSize,
                        isPressed: undoPressed
                    ) {
                        triggerPress($undoPressed, action: undoAction)
                    }
                }

                // Pass Button (Dislike)
                GlassActionButton(
                    icon: "xmark",
                    glowColor: passColor,
                    size: mainButtonSize,
                    isPressed: passPressed
                ) {
                    triggerPress($passPressed, action: onPass)
                }

                // Favorite Button
                GlassActionButton(
                    icon: isFavorited ? "star.fill" : "star",
                    glowColor: favoriteColor,
                    size: mainButtonSize,
                    isPressed: favoritePressed
                ) {
                    triggerPress($favoritePressed, action: onFavorite)
                }

                // Like Button
                GlassActionButton(
                    icon: "heart.fill",
                    glowColor: likeColor,
                    size: mainButtonSize,
                    isPressed: likePressed
                ) {
                    triggerPress($likePressed, action: onLike)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private func triggerPress(_ pressed: Binding<Bool>, action: @escaping () -> Void) {
        withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
            pressed.wrappedValue = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            pressed.wrappedValue = false
            action()
        }
    }
}

// MARK: - Previews
#Preview("Light Mode") {
    ZStack {
        LinearGradient(
            colors: [Color.blue.opacity(0.1), Color.purple.opacity(0.1)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        VStack(spacing: 40) {
            Text("Glass Buttons")
                .font(.title2)
                .fontWeight(.semibold)

            BottomButtonsView(
                onLike: {},
                onPass: {},
                onFavorite: {},
                isFavorited: false,
                onUndo: {},
                onBack: {}
            )

            BottomButtonsView(
                onLike: {},
                onPass: {},
                onFavorite: {},
                isFavorited: true
            )

            HStack(spacing: 20) {
                GlassActionButton(icon: "xmark", glowColor: .red, size: 70) {}
                GlassActionButton(icon: "star.fill", glowColor: .yellow, size: 70) {}
                GlassActionButton(icon: "heart.fill", glowColor: .green, size: 70) {}
            }
        }
    }
    .preferredColorScheme(.light)
}

#Preview("Dark Mode") {
    ZStack {
        Color(red: 0.08, green: 0.08, blue: 0.1)
            .ignoresSafeArea()

        VStack(spacing: 40) {
            Text("Glass Buttons")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.white)

            BottomButtonsView(
                onLike: {},
                onPass: {},
                onFavorite: {},
                isFavorited: false,
                onUndo: {},
                onBack: {}
            )

            HStack(spacing: 20) {
                GlassActionButton(icon: "xmark", glowColor: .red, size: 70) {}
                GlassActionButton(icon: "star.fill", glowColor: .yellow, size: 70) {}
                GlassActionButton(icon: "heart.fill", glowColor: .green, size: 70) {}
            }
        }
    }
    .preferredColorScheme(.dark)
}
