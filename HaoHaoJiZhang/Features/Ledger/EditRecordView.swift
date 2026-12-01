import SwiftData
import SwiftUI

/// 修改或删除一笔。所有选项都摊开在一页上（不再往下一层）。
struct EditRecordView: View {
    let entry: LedgerEntry

    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var speaker: Speaker
    @Environment(\.modelContext) private var context

    @State private var kind: RecordKind
    @State private var category: RecordCategory
    @State private var input: AmountInput
    @State private var day: Date
    @State private var note: String
    @State private var editingAmount: Bool
    @State private var overlay: Overlay?
    @State private var hint: String?

    enum Overlay {
        case delete
        case bigAmount
        case otherDay
        case note
    }

    init(entry: LedgerEntry, preset: EditPreset = EditPreset()) {
        self.entry = entry
        _kind = State(initialValue: entry.kind)
        _category = State(initialValue: entry.category)
        _input = State(initialValue: AmountInput(cents: entry.amountCents))
        _day = State(initialValue: entry.date)
        _note = State(initialValue: entry.note)
        _editingAmount = State(initialValue: preset.editingAmount)
        _overlay = State(initialValue: preset.showDeleteConfirm ? .delete : nil)
    }

    var body: some View {
        ZStack {
            Theme.page.ignoresSafeArea()
            VStack(spacing: 0) {
                SubPageHeader(title: "修改这一笔", onBack: { app.route = nil }, speech: speechText)
                AppScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        summaryCard
                        kindSection
                        categorySection
                        amountSection
                        dateSection
                        noteSection
                        actionButtons
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            if let overlay {
                overlayView(overlay)
            }
        }
    }

    // MARK: 各部分

    private var summaryCard: some View {
        Card(background: Theme.tint(for: kind)) {
            Text("现在是这样：").textRole(.caption).foregroundStyle(Theme.ink)
            AdaptiveStack(spacing: 10) {
                KindBadge(kind: kind)
                Text(category.name).textRole(.headline).foregroundStyle(Theme.ink)
            }
            AmountText(kind: kind, cents: input.cents, role: .amount)
            Text(DayText.full(day, now: AppClock.now(), calendar: .app))
                .textRole(.body)
                .foregroundStyle(Theme.ink)
        }
        .accessibilityElement(children: .combine)
    }

    private var kindSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("是支出还是收入")
            AdaptiveStack(spacing: 10) {
                ForEach(RecordKind.allCases) { k in
                    Button {
                        switchKind(to: k)
                    } label: {
                        Text(k.title)
                            .textRole(.button)
                            .frame(maxWidth: .infinity, minHeight: 64)
                    }
                    .buttonStyle(TileButtonStyle(isSelected: k == kind))
                    .accessibilityAddTraits(k == kind ? [.isSelected] : [])
                    .accessibilityIdentifier("edit.kind.\(k.rawValue)")
                }
            }
        }
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("是什么钱")
            CategoryGrid(categories: RecordCategory.all(for: kind), selected: category) { picked in
                category = picked
            }
        }
    }

    private var amountSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("多少钱")
            AmountDisplay(input: input) {
                input.clear()
                editingAmount = true
                hint = nil
            }
            if let hint {
                HintText(text: hint)
            }
            if editingAmount {
                AmountKeypad(input: $input, onReject: { message in
                    hint = message
                }, onPress: {
                    hint = nil
                })
            } else {
                Button {
                    editingAmount = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "number").accessibilityHidden(true)
                        Text("改金额")
                    }
                    .textRole(.button)
                }
                .buttonStyle(OutlineButtonStyle())
                .accessibilityIdentifier("edit.changeAmount")
            }
        }
    }

    private var dateSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("哪一天")
            DateChoiceRow(day: $day) {
                overlay = .otherDay
            }
        }
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("备注")
            NoteRow(note: note) {
                overlay = .note
            }
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 14) {
            Button(action: trySave) {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").accessibilityHidden(true)
                    Text("保存修改")
                }
                .textRole(.bigButton)
            }
            .buttonStyle(FilledButtonStyle(color: Theme.primary, minHeight: 72))
            .accessibilityLabel("保存修改")
            .accessibilityIdentifier("edit.save")

            Button {
                Haptics.warning()
                overlay = .delete
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "trash").accessibilityHidden(true)
                    Text("删除这一笔")
                }
                .textRole(.button)
            }
            .buttonStyle(OutlineButtonStyle(color: Theme.expense))
            .accessibilityLabel("删除这一笔")
            .accessibilityIdentifier("edit.delete")
        }
        .padding(.top, 6)
    }

    @ViewBuilder
    private func overlayView(_ overlay: Overlay) -> some View {
        switch overlay {
        case .delete:
            ConfirmOverlay(
                title: "确定要删掉这一笔吗？",
                message: "\(DayText.full(entry.date, now: AppClock.now(), calendar: .app))\n\(entry.category.name)  \(Money.withKind(entry.kind, entry.amountCents))",
                confirmTitle: "删掉",
                cancelTitle: "不删了",
                confirmColor: Theme.expense,
                onConfirm: {
                    self.overlay = nil
                    delete()
                },
                onCancel: {
                    self.overlay = nil
                }
            )
        case .bigAmount:
            ConfirmOverlay(
                title: "是 \(Money.plain(input.cents)) 元吗？",
                message: "钱数比较大，请再看一眼：\(SpokenChinese.amount(input.cents))。",
                confirmTitle: "是，保存",
                cancelTitle: "不是，改一下",
                onConfirm: {
                    self.overlay = nil
                    save()
                },
                onCancel: {
                    self.overlay = nil
                    editingAmount = true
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

    private func switchKind(to newKind: RecordKind) {
        guard newKind != kind else { return }
        kind = newKind
        if category.kind != newKind {
            category = RecordCategory.other(for: newKind)
        }
    }

    private func trySave() {
        let cents = input.cents
        guard cents > 0 else {
            hint = "钱数不能是 0，请用数字键输入多少钱。"
            editingAmount = true
            Haptics.warning()
            return
        }
        if cents >= Money.bigAmountThreshold && cents != entry.amountCents {
            Haptics.warning()
            overlay = .bigAmount
            return
        }
        save()
    }

    private func save() {
        let old = EntryValues(entry)
        entry.kind = kind
        entry.category = category.kind == kind ? category : RecordCategory.other(for: kind)
        entry.amountCents = input.cents
        entry.date = DayMath.noon(of: day, calendar: .app)
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        try? context.save()
        Haptics.success()
        speaker.stop()
        let message = "已改好：\(entry.category.name) \(Money.yuan(entry.amountCents))"
        let uid = entry.uid
        app.route = nil
        app.showToast(message, undo: .revertEdit(uid, old))
    }

    private func delete() {
        let backup = EntryValues(entry)
        let message = "已删掉：\(entry.category.name) \(Money.yuan(entry.amountCents))"
        let uid = entry.uid
        speaker.stop()
        app.route = nil
        // 等这一页关上后再删，避免页面还在用这笔数据
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            if let target = EntryStore.find(uid, in: context) {
                context.delete(target)
                try? context.save()
            }
            Haptics.success()
            app.showToast(message, undo: .restoreDeleted(backup))
        }
    }

    private func speechText() -> String {
        let dayText = DayText.full(day, now: AppClock.now(), calendar: .app)
        return "这一笔是：\(dayText)，\(category.name)，\(kind.title)\(SpokenChinese.amount(input.cents))。要改哪里就点哪里，改好了点「保存修改」。不要这一笔了，就点最下面的「删除这一笔」。"
    }
}
