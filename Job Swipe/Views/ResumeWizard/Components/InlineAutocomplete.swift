//
//  InlineAutocomplete.swift
//  Job Swipe
//
//  Created by Claude Code on 28.11.2025.
//

import SwiftUI

/// Inline autocomplete text field with suggestions appearing below (no modal)
struct InlineAutocomplete<T: Identifiable>: View {
    let title: String
    let placeholder: String
    let isRequired: Bool
    @Binding var text: String
    let suggestions: [T]
    let suggestionLabel: (T) -> String
    let suggestionSubtitle: ((T) -> String)?
    let onTextChange: (String) -> Void
    let onSelect: (T) -> Void

    @FocusState private var isFocused: Bool

    init(
        title: String,
        placeholder: String,
        isRequired: Bool = false,
        text: Binding<String>,
        suggestions: [T],
        suggestionLabel: @escaping (T) -> String,
        suggestionSubtitle: ((T) -> String)? = nil,
        onTextChange: @escaping (String) -> Void,
        onSelect: @escaping (T) -> Void
    ) {
        self.title = title
        self.placeholder = placeholder
        self.isRequired = isRequired
        self._text = text
        self.suggestions = suggestions
        self.suggestionLabel = suggestionLabel
        self.suggestionSubtitle = suggestionSubtitle
        self.onTextChange = onTextChange
        self.onSelect = onSelect
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Title
            Text(title + (isRequired ? " *" : ""))
                .font(.subheadline)
                .foregroundColor(.secondary)

            // Text field
            HStack {
                TextField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .onChange(of: text) {
                        onTextChange(text)
                    }

                if !text.isEmpty {
                    Button {
                        text = ""
                        onTextChange("")
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(8)

            // Suggestions list (shown when focused and has suggestions)
            if isFocused && !suggestions.isEmpty {
                VStack(spacing: 0) {
                    ForEach(suggestions) { suggestion in
                        Button {
                            let label = suggestionLabel(suggestion)
                            text = label
                            onSelect(suggestion)
                            isFocused = false
                        } label: {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(suggestionLabel(suggestion))
                                        .font(.body)
                                        .foregroundColor(.primary)

                                    if let subtitle = suggestionSubtitle?(suggestion) {
                                        Text(subtitle)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                Spacer()
                            }
                            .padding()
                            .background(Color(.systemBackground))
                        }

                        if suggestion.id != suggestions.last?.id {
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
    InlineAutocomplete(
        title: "Учебное заведение",
        placeholder: "Начните вводить название...",
        isRequired: true,
        text: .constant(""),
        suggestions: [EducationalInstitutionSuggestion(id: "1", text: "МГУ, Москва", acronym: "МГУ")],
        suggestionLabel: { $0.text },
        suggestionSubtitle: { suggestion in suggestion.acronym ?? "" },
        onTextChange: { _ in },
        onSelect: { _ in }
    )
    .padding()
}
