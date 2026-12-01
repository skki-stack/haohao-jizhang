import SwiftUI

// MARK: - 类别方块（3×3）

struct CategoryGrid: View {
    let categories: [RecordCategory]
    let selected: RecordCategory?
    let onSelect: (RecordCategory) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        // 最长的类别名是 4 个字；放不下 3 列就自动变 2 列、1 列
        let minWidth = TextRole.tile.size(for: dynamicType) * 4 + 18
        AdaptiveGrid(minItemWidth: minWidth, maxColumns: 3, spacing: 10) {
            ForEach(categories) { category in
                CategoryTile(category: category, isSelected: category == selected) {
                    onSelect(category)
                }
            }
        }
    }
}

struct CategoryTile: View {
    let category: RecordCategory
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        let iconSize = min(Metrics.scaled(50, dynamicType, curve: .largeTitle), 76)
        Button(action: action) {
            // 一行只放一个时（字很大）改成「图标在左、字在右」，省地方
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    CategoryIcon(category: category, size: iconSize)
                    name
                    Spacer(minLength: 0)
                }
                .padding(12)
                VStack(spacing: 8) {
                    CategoryIcon(category: category, size: iconSize)
                    name
                }
                .padding(.vertical, 10)
                .padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity, minHeight: 96)
        }
        .buttonStyle(TileButtonStyle(isSelected: isSelected))
        .accessibilityLabel(category.name)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("category.\(category.rawValue)")
    }

    private var name: some View {
        Text(category.name)
            .textRole(.tile)
            .foregroundStyle(Theme.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - 金额显示和数字键盘

/// 金额用 58pt 以上的大字显示，右边是「清空」。
/// 「清空」做成图标在上、字在下的窄按钮，给金额留出更多地方；字再大也不会把「清空」两个字挤成竖排。
struct AmountDisplay: View {
    let input: AmountInput
    let onClear: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(input.display)
                    .textRole(.bigAmount)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                Text("元").textRole(.headline)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("金额 \(input.display) 元")
            .accessibilityHint("用下面的数字键输入多少钱")
            .accessibilityIdentifier("amount.display")

            Button(action: onClear) {
                VStack(spacing: 2) {
                    Image(systemName: "xmark.circle")
                        .textRole(.button)
                        .accessibilityHidden(true)
                    Text("清空").textRole(.captionBold)
                }
                .fixedSize()
            }
            .buttonStyle(PillButtonStyle())
            .accessibilityLabel("清空")
            .accessibilityIdentifier("amount.clear")
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 2)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.ink, lineWidth: 2.5))
    }
}

enum KeypadKey: Hashable {
    case digit(Int)
    case dot
    case backspace

    var identifier: String {
        switch self {
        case .digit(let d): return "key.\(d)"
        case .dot: return "key.dot"
        case .backspace: return "key.back"
        }
    }

    var spoken: String {
        switch self {
        case .digit(let d): return "\(d)"
        case .dot: return "小数点"
        case .backspace: return "退格"
        }
    }
}

/// 自己画的大数字键盘（不用系统键盘）。每个键至少 70pt 高。
struct AmountKeypad: View {
    @Binding var input: AmountInput
    var onReject: (String) -> Void = { _ in }
    var onPress: () -> Void = {}

    private let rows: [[KeypadKey]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [.dot, .digit(0), .backspace],
    ]

    var body: some View {
        VStack(spacing: 6) {
            ForEach(0..<rows.count, id: \.self) { r in
                HStack(spacing: 8) {
                    ForEach(rows[r], id: \.self) { key in
                        Button {
                            press(key)
                        } label: {
                            label(for: key)
                        }
                        .buttonStyle(KeyButtonStyle())
                        .accessibilityLabel(key.spoken)
                        .accessibilityIdentifier(key.identifier)
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    @ViewBuilder private func label(for key: KeypadKey) -> some View {
        switch key {
        case .digit(let d):
            Text("\(d)").textRole(.key)
        case .dot:
            VStack(spacing: -6) {
                Text(".").textRole(.key)
                Text("点").textRole(.caption)
            }
        case .backspace:
            VStack(spacing: 0) {
                Image(systemName: "delete.left").textRole(.button)
                Text("退格").textRole(.button)
            }
        }
    }

    private func press(_ key: KeypadKey) {
        let accepted: Bool
        switch key {
        case .digit(let d):
            accepted = input.press(d)
            if !accepted {
                onReject(input.text.contains(".") ? "小数点后面最多两位" : "钱数太大了，最多 7 位数")
            }
        case .dot:
            accepted = input.pressDot()
            if !accepted { onReject("已经有小数点了") }
        case .backspace:
            accepted = input.backspace()
        }
        if accepted {
            onPress()
        } else {
            Haptics.warning()
        }
    }
}

// MARK: - 日期：今天 / 昨天 / 前天 / 选其他日子

struct DateChoiceRow: View {
    @Binding var day: Date
    let onOther: () -> Void

    var body: some View {
        let now = AppClock.now()
        let cal = Calendar.app
        let offset = DayMath.days(from: day, to: now, calendar: cal)
        FlowLayout(spacing: 8, lineSpacing: 8) {
            chip("今天", selected: offset == 0, id: "date.today") {
                day = DayMath.day(offset: 0, from: now, calendar: cal)
            }
            chip("昨天", selected: offset == 1, id: "date.yesterday") {
                day = DayMath.day(offset: -1, from: now, calendar: cal)
            }
            chip("前天", selected: offset == 2, id: "date.dayBefore") {
                day = DayMath.day(offset: -2, from: now, calendar: cal)
            }
            chip(offset > 2 || offset < 0 ? DayText.monthDay(day, now: now, calendar: cal) : "选其他日子",
                 selected: offset > 2 || offset < 0, id: "date.other", action: onOther)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("日期")
    }

    private func chip(_ title: String, selected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).textRole(.captionBold)
        }
        .buttonStyle(ChipButtonStyle(isSelected: selected))
        .accessibilityLabel(selected ? "\(title)，已选" : title)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .accessibilityIdentifier(id)
    }
}

/// 选其他日子：一行一个日子，大字，点一下就选好（不用小小的日历格子）
struct OtherDayPicker: View {
    let selected: Date
    let onPick: (Date) -> Void
    let onCancel: () -> Void
    @State private var daysShown = 30

    var body: some View {
        let now = AppClock.now()
        let cal = Calendar.app
        VStack(spacing: 0) {
            SubPageHeader(title: "选哪一天？", onBack: onCancel, speech: {
                "请在下面点您要记的那一天。往下翻能看到更早的日子。"
            })
            AppScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(0..<daysShown, id: \.self) { back in
                        let date = DayMath.day(offset: -back, from: now, calendar: cal)
                        let isSelected = cal.isDate(date, inSameDayAs: selected)
                        Button {
                            onPick(date)
                        } label: {
                            AdaptiveStack(spacing: 8) {
                                Text(DayText.full(date, now: now, calendar: cal))
                                    .textRole(.bodyBold)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(distanceText(back))
                                    .textRole(.caption)
                                    .foregroundStyle(Theme.inkSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .frame(minHeight: 64)
                        }
                        .buttonStyle(TileButtonStyle(isSelected: isSelected))
                        .accessibilityIdentifier("otherDay.\(back)")
                    }
                    Button {
                        daysShown += 30
                    } label: {
                        Text("再往前看 30 天").textRole(.button)
                    }
                    .buttonStyle(OutlineButtonStyle())
                }
                .padding(16)
            }
        }
        .background(Theme.page.ignoresSafeArea())
    }

    private func distanceText(_ back: Int) -> String {
        switch back {
        case 0: return "今天"
        case 1: return "昨天"
        case 2: return "前天"
        default: return "\(back) 天前"
        }
    }
}

// MARK: - 备注

struct NoteRow: View {
    let note: String
    let onEdit: () -> Void

    private var text: String {
        note.isEmpty ? "加一句备注（可以不写）" : "备注：\(note)"
    }

    var body: some View {
        Button(action: onEdit) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "square.and.pencil").accessibilityHidden(true)
                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .textRole(.bodyBold)
        }
        .buttonStyle(OutlineButtonStyle(minHeight: 60))
        .accessibilityIdentifier("note.edit")
    }
}

struct NoteEditor: View {
    @Binding var note: String
    let onDone: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            SubPageHeader(title: "加一句备注", onBack: onDone, speech: {
                "在白框里写一句备注，比如：给老伴买的药。写好了点「写好了」。不想写可以直接点「返回」。"
            })
            AppScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("比如：给老伴买的药、早市买的菜")
                        .textRole(.caption)
                        .foregroundStyle(Theme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    TextField("在这里写", text: $note, axis: .vertical)
                        .textRole(.body)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1...5)
                        .focused($focused)
                        .padding(14)
                        .frame(minHeight: 64)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.ink, lineWidth: 2))
                        .accessibilityIdentifier("note.field")
                    Button {
                        focused = false
                        onDone()
                    } label: {
                        Text("写好了").textRole(.bigButton)
                    }
                    .buttonStyle(FilledButtonStyle())
                    .accessibilityIdentifier("note.done")
                    if !note.isEmpty {
                        Button {
                            note = ""
                        } label: {
                            Text("不写了，清掉").textRole(.button)
                        }
                        .buttonStyle(OutlineButtonStyle())
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Theme.page.ignoresSafeArea())
        .onAppear { focused = true }
    }
}

/// 「第 1 步 / 共 2 步」（第 2 步不写大标题，给数字键盘留地方）
struct StepTitle: View {
    let step: Int
    let kind: RecordKind
    let title: String?
    var category: RecordCategory? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AdaptiveStack(spacing: 10) {
                Text(stepText)
                    .textRole(.headline)
                    .foregroundStyle(Theme.primary)
                    .accessibilityIdentifier("step.indicator")
                HStack(spacing: 8) {
                    KindBadge(kind: kind)
                    if let category {
                        Text(category.name)
                            .textRole(.headline)
                            .foregroundStyle(Theme.ink)
                    }
                }
            }
            if let title {
                Text(title)
                    .textRole(.title)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private var stepText: String { "第 \(step) 步 / 共 2 步" }
}
