import SwiftUI

struct SearchFilterView: View {
    let onApply: (SearchFilters) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: SearchFilters
    @FocusState private var focus: FilterFocusField?

    private enum FilterFocusField { case keyword, exclude, salary, company }

    init(filters: SearchFilters, onApply: @escaping (SearchFilters) -> Void) {
        self.onApply = onApply
        self._draft = State(initialValue: filters)
    }

    var body: some View {
        VStack(spacing: 0) {
            filterHeader
            Rectangle().fill(NeonTheme.border).frame(height: 1)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    keywordSection.padding(.vertical, 20)
                    rowDivider
                    excludeSection.padding(.vertical, 20)
                    rowDivider
                    salarySection.padding(.vertical, 20)
                    rowDivider
                    locationSection.padding(.vertical, 20)
                    rowDivider
                    conditionsSection.padding(.vertical, 20)
                    rowDivider
                    additionalSection.padding(.vertical, 20)
                    rowDivider
                    companySection.padding(.vertical, 20)
                    rowDivider
                    specializationSection.padding(.vertical, 20)
                    rowDivider
                    drivingLicenseSection.padding(.vertical, 20)
                    rowDivider
                    languageSection.padding(.vertical, 20)
                    Color.clear.frame(height: 90)
                }
                .padding(.horizontal, 18)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .background(NeonTheme.bg.ignoresSafeArea())
        .overlay(alignment: .bottom) { applyBar }
    }

    // MARK: - Header

    private var filterHeader: some View {
        HStack {
            Text("Расширенный поиск")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(NeonTheme.text)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(NeonTheme.muted)
                    .frame(width: 32, height: 32)
                    .background(NeonTheme.surface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(NeonTheme.border, lineWidth: 1))
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 14)
    }

    // MARK: - Keyword

    private var keywordSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Что искать?")
            inputField("Менеджер по стратегии", text: $draft.keyword, field: .keyword)
            checkboxRow("Только в названии вакансий", isOn: $draft.onlyInTitle)
        }
    }

    // MARK: - Exclude Words

    private var excludeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Исключить слова")
            inputField("Слова-исключения, через запятую", text: $draft.excludeWords, field: .exclude)
        }
    }

    // MARK: - Salary

    private var salarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Зарплата")
            HStack(spacing: 10) {
                inputField("от", text: $draft.salaryFrom, field: .salary, keyboard: .numberPad)
                Text("₽")
                    .font(.system(size: 15))
                    .foregroundColor(NeonTheme.muted)
                    .frame(width: 20)
            }
            checkboxRow("Скрыть вакансии без зарплаты", isOn: $draft.hideSalaryless)
        }
    }

    // MARK: - Conditions

    private var conditionsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionLabel("Условия работы")
            employmentSubsection
            scheduleSubsection
            workFormatSubsection
            partTimeSubsection
        }
    }

    private var employmentSubsection: some View {
        VStack(alignment: .leading, spacing: 8) {
            subsectionLabel("Тип занятости")
            NeonWrapLayout(spacing: 8) {
                neonChip("Полная занятость",              id: 1, selection: $draft.employmentTypes)
                neonChip("Частичная занятость",           id: 2, selection: $draft.employmentTypes)
                neonChip("Совместительство",              id: 4, selection: $draft.employmentTypes)
                neonChip("Возможно временное оформление", id: 3, selection: $draft.employmentTypes)
            }
        }
    }

    private var scheduleSubsection: some View {
        VStack(alignment: .leading, spacing: 8) {
            subsectionLabel("График работы")
            NeonWrapLayout(spacing: 8) {
                neonChip("Стандартный график", id: 1, selection: $draft.scheduleTypes)
                neonChip("Сменный график",     id: 2, selection: $draft.scheduleTypes)
                neonChip("Гибкий график",      id: 3, selection: $draft.scheduleTypes)
                neonChip("Вахта",              id: 7, selection: $draft.scheduleTypes)
            }
        }
    }

    private var workFormatSubsection: some View {
        VStack(alignment: .leading, spacing: 8) {
            subsectionLabel("Формат работы")
            NeonWrapLayout(spacing: 8) {
                neonChip("В офисе/на объекте", id: 1, selection: $draft.workFormats)
                neonChip("Удалённая работа",   id: 3, selection: $draft.workFormats)
                neonChip("Гибрид",             id: 5, selection: $draft.workFormats)
                neonChip("Разъездная",         id: 2, selection: $draft.workFormats)
            }
        }
    }

    private var partTimeSubsection: some View {
        VStack(alignment: .leading, spacing: 8) {
            subsectionLabel("Подработка")
            NeonWrapLayout(spacing: 8) {
                neonChip("Работа по выходным",         id: 1, selection: $draft.partTimeTypes)
                neonChip("Работа от 4-х часов в день", id: 2, selection: $draft.partTimeTypes)
                neonChip("По вечерам",                 id: 3, selection: $draft.partTimeTypes)
                neonChip("Разовое задание",            id: 4, selection: $draft.partTimeTypes)
                neonChip("Подработка",                 id: 5, selection: $draft.partTimeTypes)
            }
        }
    }

    // MARK: - Location (read-only: city is fixed to Moscow in the app)

    private var locationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Расположение")
            Text("Добавить страну, область, город")
                .font(.system(size: 13))
                .foregroundColor(NeonTheme.accent)
            HStack(spacing: 6) {
                Text("Москва")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(NeonTheme.text)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(NeonTheme.surface)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(NeonTheme.border, lineWidth: 1))
            }
            Text("Добавить округ, метро")
                .font(.system(size: 13))
                .foregroundColor(NeonTheme.accent)
        }
    }

    // MARK: - Additional

    private var additionalSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("Дополнительно")
            NeonWrapLayout(spacing: 8) {
                flagChip("Доступно для соискателей от 14+ лет",  flag: "age14")
                flagChip("Доступно для соискателей от 45+ лет",  flag: "age45")
                flagChip("Доступно для соискателей с ограниченными возможностями", flag: "disability")
                flagChip("Доступно студентам",                    flag: "student")
                flagChip("Волонтерская работа",                   flag: "volunteer")
                flagChip("Старт карьеры",                         flag: "careerStart")
                flagChip("Готов оплатить переезд",                flag: "relocation")
            }
        }
    }

    // MARK: - Company

    private var companySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Компания")
            inputField("Название компании", text: $draft.companyName, field: .company)
        }
    }

    // MARK: - Specialization (navigation placeholder)

    private var specializationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Специализация")
            Text("Добавить специализацию")
                .font(.system(size: 13))
                .foregroundColor(NeonTheme.accent)
        }
    }

    // MARK: - Driving License

    private var drivingLicenseSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("Наличие водительских прав")
            NeonWrapLayout(spacing: 8) {
                driveChip("A — мотоциклы",    code: "A")
                driveChip("B — легковые авто", code: "B")
                driveChip("C — грузовые авто", code: "C")
                driveChip("D — автобусы",      code: "D")
                driveChip("E — авто с прицепом", code: "E")
            }
        }
    }

    // MARK: - Foreign Language

    private var languageSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Владение иностранным языком")
            languagePicker
        }
    }

    private var languagePicker: some View {
        Menu {
            Button("Не указан") { draft.foreignLanguage = "" }
            ForEach(foreignLanguages, id: \.self) { lang in
                Button(lang) { draft.foreignLanguage = lang }
            }
        } label: {
            HStack {
                Text(draft.foreignLanguage.isEmpty ? "Выберите язык" : draft.foreignLanguage)
                    .font(.system(size: 15))
                    .foregroundColor(draft.foreignLanguage.isEmpty ? NeonTheme.muted : NeonTheme.text)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(NeonTheme.muted)
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(NeonTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(NeonTheme.border, lineWidth: 1))
        }
    }

    private let foreignLanguages = [
        "Английский", "Немецкий", "Французский", "Испанский", "Итальянский",
        "Китайский", "Японский", "Португальский", "Арабский", "Корейский",
        "Турецкий", "Польский", "Нидерландский", "Шведский", "Финский"
    ]

    // MARK: - Apply Bar

    private var applyBar: some View {
        VStack(spacing: 0) {
            Rectangle().fill(NeonTheme.border).frame(height: 1)
            HStack(spacing: 16) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { draft.clear() }
                } label: {
                    Text("Очистить")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(NeonTheme.muted)
                        .frame(height: 48)
                }
                Button {
                    onApply(draft)
                    dismiss()
                } label: {
                    Text("Применить")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(NeonTheme.accentText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(NeonTheme.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(NeonTheme.bg)
        }
    }

    // MARK: - Helpers

    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(NeonTheme.text)
    }

    private func subsectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(NeonTheme.muted)
    }

    private var rowDivider: some View {
        Rectangle().fill(NeonTheme.border).frame(height: 1)
    }

    private func inputField(
        _ placeholder: String,
        text: Binding<String>,
        field: FilterFocusField,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        HStack {
            TextField(placeholder, text: text)
                .font(.system(size: 15))
                .foregroundColor(NeonTheme.text)
                .keyboardType(keyboard)
                .focused($focus, equals: field)
                .tint(NeonTheme.accent)
                .submitLabel(.done)
                .onSubmit { focus = nil }
            if !text.wrappedValue.isEmpty {
                Button { text.wrappedValue = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(NeonTheme.muted)
                        .font(.system(size: 14))
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(NeonTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(focus == field ? NeonTheme.accent : NeonTheme.border, lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.15), value: focus == field)
    }

    private func checkboxRow(_ label: String, isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isOn.wrappedValue ? NeonTheme.accent : NeonTheme.surface)
                        .frame(width: 18, height: 18)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(isOn.wrappedValue ? NeonTheme.accent : NeonTheme.border, lineWidth: 1)
                        )
                    if isOn.wrappedValue {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundColor(NeonTheme.accentText)
                    }
                }
                .animation(.easeInOut(duration: 0.12), value: isOn.wrappedValue)
                Text(label)
                    .font(.system(size: 13))
                    .foregroundColor(NeonTheme.muted)
            }
        }
        .buttonStyle(.plain)
    }

    private func neonChip(_ title: String, id: Int, selection: Binding<Set<Int>>) -> some View {
        NeonFilterChip(title: title, isSelected: selection.wrappedValue.contains(id)) {
            if selection.wrappedValue.contains(id) {
                selection.wrappedValue.remove(id)
            } else {
                selection.wrappedValue.insert(id)
            }
        }
    }

    private func flagChip(_ title: String, flag: String) -> some View {
        NeonFilterChip(title: title, isSelected: draft.additionalFlags.contains(flag)) {
            if draft.additionalFlags.contains(flag) {
                draft.additionalFlags.remove(flag)
            } else {
                draft.additionalFlags.insert(flag)
            }
        }
    }

    private func driveChip(_ title: String, code: String) -> some View {
        NeonFilterChip(title: title, isSelected: draft.drivingLicenses.contains(code)) {
            if draft.drivingLicenses.contains(code) {
                draft.drivingLicenses.remove(code)
            } else {
                draft.drivingLicenses.insert(code)
            }
        }
    }
}

// MARK: - NeonFilterChip

struct NeonFilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                // Fixed font weight — avoids layout-size change on selection,
                // which prevents NeonWrapLayout row reflow and the SwiftUI bug
                // where a11y element type degrades from Button to StaticText
                // during re-layout (observed on iOS 26 beta with .buttonStyle(.plain)).
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(isSelected ? NeonTheme.accentText : NeonTheme.text)
                .animation(.easeInOut(duration: 0.15), value: isSelected)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(isSelected ? NeonTheme.accent : NeonTheme.surface)
                        .animation(.easeInOut(duration: 0.15), value: isSelected)
                )
                .overlay(
                    Capsule()
                        .stroke(isSelected ? Color.clear : NeonTheme.border, lineWidth: 1)
                        .animation(.easeInOut(duration: 0.15), value: isSelected)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - NeonWrapLayout (flow layout for chips)

struct NeonWrapLayout: Layout {
    var spacing: CGFloat = 8

    // Cache stores rows + per-subview sizes so sizeThatFits and placeSubviews
    // see identical values within a single layout pass — prevents the chip from
    // being placed below the reported bounds when a font change causes a row to wrap.
    struct Cache {
        var rows: [[(subview: LayoutSubview, size: CGSize)]] = []
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        cache.rows = computeRows(proposal: proposal, subviews: subviews)
        var height: CGFloat = 0
        for (i, row) in cache.rows.enumerated() {
            height += row.map(\.size.height).max() ?? 0
            if i < cache.rows.count - 1 { height += spacing }
        }
        return CGSize(width: proposal.width ?? 0, height: max(0, height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let rows = cache.rows.isEmpty ? computeRows(proposal: proposal, subviews: subviews) : cache.rows
        var y = bounds.minY
        for row in rows {
            let rowHeight = row.map(\.size.height).max() ?? 0
            var x = bounds.minX
            for (subview, size) in row {
                subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += rowHeight + spacing
        }
    }

    private func computeRows(proposal: ProposedViewSize, subviews: Subviews) -> [[(subview: LayoutSubview, size: CGSize)]] {
        let maxWidth = proposal.width ?? 320
        var rows: [[(subview: LayoutSubview, size: CGSize)]] = [[]]
        var rowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let needed = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
            if needed > maxWidth, !rows[rows.count - 1].isEmpty {
                rows.append([])
                rowWidth = 0
            }
            rows[rows.count - 1].append((subview, size))
            rowWidth = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
        }
        return rows.filter { !$0.isEmpty }
    }
}

#Preview {
    SearchFilterView(filters: SearchFilters()) { _ in }
}
