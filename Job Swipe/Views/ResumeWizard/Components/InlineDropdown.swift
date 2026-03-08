//
//  InlineDropdown.swift
//  Job Swipe
//
//  Created by Claude Code on 28.11.2025.
//

import SwiftUI

/// Inline dropdown component that expands below the field (no modal)
struct InlineDropdown<T: Identifiable & Equatable>: View {
    let title: String
    let items: [T]
    let selectedItem: T?
    let isRequired: Bool
    let itemLabel: (T) -> String
    let onSelect: (T) -> Void

    @State private var isExpanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Field button
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack {
                    Text(title + (isRequired ? " *" : ""))
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Spacer()

                    if let selected = selectedItem {
                        Text(itemLabel(selected))
                            .font(.body)
                            .foregroundColor(.primary)
                    } else {
                        Text("Выберите")
                            .font(.body)
                            .foregroundColor(isRequired ? .red : .gray)
                    }

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(8)
            }

            // Expanded list
            if isExpanded {
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        Button {
                            onSelect(item)
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isExpanded = false
                            }
                        } label: {
                            HStack {
                                Text(itemLabel(item))
                                    .font(.body)
                                    .foregroundColor(.primary)

                                Spacer()

                                if let selected = selectedItem, selected.id == item.id {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                            .padding()
                            .background(Color(.systemBackground))
                        }

                        if item.id != items.last?.id {
                            Divider()
                        }
                    }
                }
                .background(Color(.systemBackground))
                .cornerRadius(8)
                .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
                .padding(.top, 4)
            }
        }
    }
}

#Preview {
    InlineDropdown(
        title: "Уровень образования",
        items: [
            EducationLevelItem(id: "higher", name: "Высшее"),
            EducationLevelItem(id: "bachelor", name: "Бакалавр"),
            EducationLevelItem(id: "master", name: "Магистр")
        ],
        selectedItem: nil,
        isRequired: true,
        itemLabel: { $0.name },
        onSelect: { _ in }
    )
    .padding()
}
