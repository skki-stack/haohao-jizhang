import SwiftData
import SwiftUI

/// 记一笔：两步完成。第 1 步选类别，第 2 步输金额。
struct AddRecordView: View {
    let kind: RecordKind

    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var speaker: Speaker
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKeys.budgetCents) private var budgetCents = 0

    @State private var step: Int
    @State private var category: RecordCategory?
    @State private var input: AmountInput
    @State private var day: Date
    @State private var note = ""
    @State private var overlay: Overlay?
    @State private var hint: String?

    enum Overlay {
        case bigAmount
        case otherDay
        case note
    }

    init(kind: RecordKind, preset: AddPreset = AddPreset()) {
        self.kind = kind
        _step = State(initialValue: preset.category == nil ? 1 : preset.step)
        _category = State(initialValue: preset.category)
        _input = State(initialValue: AmountInput(cents: preset.amountCents))
        _day = State(initialValue: DayMath.day(offset: -preset.dayOffset, from: AppClock.now(), calendar: .app))
        _overlay = State(initialValue: preset.showBigConfirm ? .bigAmount : (preset.showOtherDays ? .otherDay : nil))
    }

    var body: some View {
        ZStack {
            Theme.page.ignoresSafeArea()
            VStack(spacing: 0) {
                SubPageHeader(onBack: goBack, speech: speechText)
                if step == 1 {
                    stepOne
                } else {
                    stepTwo
                }
            }
            if let overlay {
                overlayView(overlay)
            }
        }
        .onChange(of: step) { _, _ in
            speaker.stop()
        }
    }

    // MARK: 第 1 步

    private var stepOne: some View {
        AppScrollView {
            VStack(alignment: .leading, spacing: 16) {
                StepTitle(step: 1, kind: kind, title: kind == .expense ? "这笔钱花在哪儿了？" : "这笔钱是哪儿来的？")
                CategoryGrid(categories: RecordCategory.all(for: kind), selected: category) { picked in
                    category = picked
                    hint = nil
                    withAnimation(.easeInOut(duration: 0.2)) {
                        step = 2
                    }
                }
                Text("点一下类别，就到第 2 步。")
                    .textRole(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    // MARK: 第 2 步

    private var stepTwo: some View {
        VStack(spacing: 0) {
            AppScrollView {
                // 顺序：金额 → 数字键盘 → 哪一天 → 备注。小屏手机（iPhone SE）不用往下翻就能按到所有数字键。
                VStack(alignment: .leading, spacing: 10) {
                    StepTitle(step: 2, kind: kind, title: nil, category: category)
                    AmountDisplay(input: input) {
                        input.clear()
                        hint = nil
                    }
                    if let hint {
                        HintText(text: hint)
                    }
                    AmountKeypad(input: $input, onReject: { message in
                        hint = message
                    }, onPress: {
                        hint = nil
                    })
                    DateChoiceRow(day: $day) {
                        overlay = .otherDay
                    }
                    .padding(.top, 2)
                    NoteRow(note: note) {
                        overlay = .note
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            saveBar
        }
    }

    private var saveBar: some View {
        Button(action: trySave) {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill").accessibilityHidden(true)
                Text("记下来")
            }
            .textRole(.bigButton)
        }
        .buttonStyle(FilledButtonStyle(color: Theme.primary, minHeight: 64))
        .accessibilityLabel("记下来")
        .accessibilityIdentifier("add.save")
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Theme.page)
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.border.opacity(0.4)).frame(height: 1)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    // MARK: 弹出的大框

    @ViewBuilder
    private func overlayView(_ overlay: Overlay) -> some View {
        switch overlay {
        case .bigAmount:
            ConfirmOverlay(
                title: "是 \(Money.plain(input.cents)) 元吗？",
                message: "钱数比较大，请再看一眼：\(SpokenChinese.amount(input.cents))。",
                confirmTitle: "是，记下来",
                cancelTitle: "不是，改一下",
                onConfirm: {
                    self.overlay = nil
                    save()
                },
                onCancel: {
                    self.overlay = nil
                }
            )
        case .otherDay:
            OtherDayPicker(selected: day, onPick: { picked in
                day = picked
                self.overlay = nil
            }, onCancel: {
                self.overlay = nil
            })
        case .note:
            NoteEditor(note: $note) {
                self.overlay = nil
            }
        }
    }

    // MARK: 动作

    private func goBack() {
        if step == 2 {
            withAnimation(.easeInOut(duration: 0.2)) {
                step = 1
            }
        } else {
            app.route = nil
        }
    }

    private func trySave() {
        guard category != nil else {
            step = 1
            return
        }
        let cents = input.cents
        guard cents > 0 else {
            hint = "还没输入钱数，请先按下面的数字键。"
            Haptics.warning()
            return
        }
        if cents >= Money.bigAmountThreshold {
            Haptics.warning()
            overlay = .bigAmount
            return
        }
        save()
    }

    private func save() {
        guard let category else { return }
        let cents = input.cents
        let entry = EntryStore.add(context, kind: kind, category: category, amountCents: cents, date: day, note: note)
        Haptics.success()
        speaker.stop()
        let detail = kind == .expense ? EntryStore.budgetNote(in: context, budgetCents: budgetCents) : nil
        app.route = nil
        app.showToast("已记下：\(category.name) \(Money.yuan(cents))", detail: detail, undo: .removeInserted(entry.uid))
    }

    private func speechText() -> String {
        if step == 1 {
            let names = RecordCategory.all(for: kind).map(\.name).joined(separator: "、")
            return "第一步，一共两步。请选这笔钱是什么：\(names)。点一下就到第二步。"
        }
        let name = category?.name ?? ""
        let dayText = DayText.choice(day, now: AppClock.now(), calendar: .app)
        return "第二步，一共两步。现在记的是：\(dayText)，\(name)，\(kind.title)\(SpokenChinese.amount(input.cents))。用下面的数字键输入多少钱，输好了点「记下来」。"
    }
}
