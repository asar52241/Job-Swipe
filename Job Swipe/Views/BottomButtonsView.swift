//
//  BottomButtonsView.swift
//  Job Swipe
//

import SwiftUI

// MARK: - Neon Round Button
private struct NeonRoundButton: View {
    let icon: String
    let iconSize: CGFloat
    let size: CGFloat
    let bgColor: Color
    let iconColor: Color
    let glowColor: Color?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundColor(iconColor)
                .frame(width: size, height: size)
                .background(bgColor)
                .clipShape(Circle())
                .overlay(Circle().stroke(NeonTheme.border, lineWidth: 1))
                .shadow(
                    color: glowColor?.opacity(0.28) ?? .clear,
                    radius: 18, x: 0, y: 6
                )
        }
        .buttonStyle(NeonScaleStyle())
    }
}

private struct NeonScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.65), value: configuration.isPressed)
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
        HStack(alignment: .center) {
            // Back or Undo
            NeonRoundButton(
                icon: "arrow.left",
                iconSize: 19,
                size: 52,
                bgColor: NeonTheme.surface,
                iconColor: NeonTheme.muted,
                glowColor: nil
            ) {
                (onBack ?? onUndo)?()
            }

            Spacer()

            // Pass / Dislike
            NeonRoundButton(
                icon: "xmark",
                iconSize: 25,
                size: 64,
                bgColor: NeonTheme.surface,
                iconColor: NeonTheme.passRed,
                glowColor: nil
            ) {
                onPass()
            }

            Spacer()

            // Favorite
            NeonRoundButton(
                icon: isFavorited ? "star.fill" : "star",
                iconSize: 24,
                size: 64,
                bgColor: NeonTheme.surface,
                iconColor: NeonTheme.favGold,
                glowColor: nil
            ) {
                onFavorite()
            }

            Spacer()

            // Like
            NeonRoundButton(
                icon: "heart.fill",
                iconSize: 26,
                size: 64,
                bgColor: NeonTheme.accent,
                iconColor: NeonTheme.accentText,
                glowColor: NeonTheme.accent
            ) {
                onLike()
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 20)
        .padding(.bottom, 24)
    }
}


#Preview {
    VStack(spacing: 40) {
        BottomButtonsView(
            onLike: {},
            onPass: {},
            onFavorite: {},
            isFavorited: false,
            onUndo: {}
        )
        BottomButtonsView(
            onLike: {},
            onPass: {},
            onFavorite: {},
            isFavorited: true
        )
    }
    .background(NeonTheme.bg)
    .preferredColorScheme(.dark)
}
