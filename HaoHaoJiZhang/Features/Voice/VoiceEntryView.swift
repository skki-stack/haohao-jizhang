import SwiftData
import SwiftUI

/// 说话记账：点一下开始说，再点一下或停 2 秒自动结束；识别后弹出确认卡片。
struct VoiceEntryView: View {
    let preset: VoicePreset

    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var speaker: Speaker
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var dynamicType
    @AppStorage(SettingsKeys.budgetCents) private var budgetCents = 0
    @StateObject private var recognizer = SpeechRecognizer()
    @State private var phase: Phase = .ready
    @State private var pulse = false

    enum Phase: Equatable {
        case ready
        case explainPermission
        case denied
        case listening
        case result(VoiceParseResult)
        case failed(String)
    }

    init(preset: VoicePreset = VoicePreset()) {
        self.preset = preset
    }

    var body: some View {
        ZStack {
            Theme.page.ignoresSafeArea()
            VStack(spacing: 0) {
                SubPageHeader(title: "说话记账", onBack: close, speech: speechText)
                AppScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        content
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
        .onAppear(perform: setUp)
        .onDisappear { recognizer.cancel() }
        .onChange(of: recognizer.state) { _, newState in
            handle(newState)
        }
    }

    // MARK: 不同阶段显示的内容

    @ViewBuilder private var content: some View {
        switch phase {
        case .ready:
            instructions
            micButton(listening: false)
            examples
        case .failed(let message):
            NoticeCard(symbol: "ear.trianglebadge.exclamationmark", text: message)
            micButton(listening: false)
            examples
        case .explainPermission:
            permissionCard
        case .denied:
            deniedCard
        case .listening:
            micButton(listening: true)
            listeningCard
        case .result(let result):
            resultCard(result)
        }
    }

    private var instructions: some View {
        Text("点下面的大按钮，然后对着手机说一句话。说完再点一下，或者停 2 秒就自动结束。")
            .textRole(.body)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var examples: some View {
        Card {
            Text("可以这样说：").textRole(.bodyBold).foregroundStyle(Theme.ink)
            ForEach(["买菜花了三十五块五", "昨天去医院拿药两百八", "退休金到了四千二", "给孙子包了个红包一千"], id: \.self) { sample in
                Text("「\(sample)」")
                    .textRole(.body)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func micButton(listening: Bool) -> some View {
        Button {
            if listening {
                recognizer.stopListening()
            } else {
                beginListening()
            }
        } label: {
            VStack(spacing: 10) {
                Image(systemName: listening ? "stop.fill" : "mic.fill")
                    .font(.system(size: min(Metrics.scaled(54, dynamicType, curve: .largeTitle), 90), weight: .bold))
                    .accessibilityHidden(true)
                Text(verbatim: listening ? "说完了，点这里" : "点一下，开始说")
                    .textRole(.bigButton)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Color.white)
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: 190)
            .background(
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(listening ? Theme.expense : Theme.primary)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .strokeBorder(Theme.expense.opacity(listening ? 0.45 : 0), lineWidth: pulse ? 14 : 2)
                    .padding(-6)
            )
            .contentShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        }
        .buttonStyle(PressFeedbackStyle())
        .accessibilityLabel(listening ? "说完了" : "开始说话")
        .accessibilityIdentifier("voice.mic")
        .onAppear {
            guard listening else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    private var listeningCard: some View {
        Card {
            HStack(spacing: 10) {
                Image(systemName: "waveform").accessibilityHidden(true)
                Text("正在听……").textRole(.headline)
            }
            .foregroundStyle(Theme.expense)
            Text(recognizer.transcript.isEmpty ? "请说话" : recognizer.transcript)
                .textRole(.title)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("voice.transcript")
            Text("说完了点上面的按钮，或者停 2 秒就自动结束。")
                .textRole(.caption)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func resultCard(_ result: VoiceParseResult) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Card {
                Text("我听到的是：").textRole(.caption).foregroundStyle(Theme.inkSecondary)
                Text("「\(result.text)」")
                    .textRole(.body)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Rectangle().fill(Theme.border.opacity(0.35)).frame(height: 1.5)
                if let cents = result.amountCents {
                    KindBadge(kind: result.kind)
                    Text(summaryLine(result, cents: cents))
                        .textRole(.title)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("voice.summary")
                    if result.categoryIsFallback {
                        Text("没听出是什么钱，先记在「其他」里。")
                            .textRole(.caption)
                            .foregroundStyle(Theme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if cents >= Money.bigAmountThreshold {
                        NoticeCard(text: "钱数比较大，请看清楚：\(SpokenChinese.amount(cents))。")
                    }
                } else {
                    Text("没听清多少钱")
                        .textRole(.title)
                        .foregroundStyle(Theme.ink)
                    Text("请再说一次，要说出多少钱，比如「买菜花了三十五块」。")
                        .textRole(.body)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if result.amountCents != nil {
                Button {
                    save(result)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill").accessibilityHidden(true)
                        Text("对，记下来")
                    }
                    .textRole(.bigButton)
                }
                .buttonStyle(FilledButtonStyle(color: Theme.primary, minHeight: 76))
                .accessibilityLabel("对，记下来")
                .accessibilityIdentifier("voice.confirm")
            }
            Button {
                retry()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.counterclockwise").accessibilityHidden(true)
                    Text(verbatim: result.amountCents == nil ? "重新说" : "不对，重新说")
                }
                .textRole(.bigButton)
            }
            .buttonStyle(OutlineButtonStyle(minHeight: 76))
            .accessibilityLabel(result.amountCents == nil ? "重新说" : "不对，重新说")
            .accessibilityIdentifier("voice.retry")
            Button {
                openManual(result)
            } label: {
                Text(verbatim: result.amountCents == nil ? "改用按键记账" : "用按键改一改")
                    .textRole(.button)
            }
            .buttonStyle(OutlineButtonStyle(minHeight: 60))
            .accessibilityIdentifier("voice.manual")
        }
    }

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Card {
                Text("第一次用，手机会问您两件事").textRole(.headline).foregroundStyle(Theme.ink)
                Text("①「好好记账」想用麦克风：用来听您说话。\n②「好好记账」想用语音识别：把您说的话变成文字。")
                    .textRole(.body)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("请都点「好」或「允许」。只在您点了大按钮时才听，不会录音保存。")
                    .textRole(.body)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                recognizer.requestPermission { granted in
                    if granted {
                        startRecognizer()
                    } else {
                        phase = .denied
                    }
                }
            } label: {
                Text("知道了，开始说").textRole(.bigButton)
            }
            .buttonStyle(FilledButtonStyle(minHeight: 76))
            .accessibilityIdentifier("voice.permissionOK")
        }
    }

    private var deniedCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            NoticeCard(
                symbol: "mic.slash.fill",
                text: "手机没有允许「好好记账」听您说话，所以现在用不了说话记账。\n想打开的话：打开手机的「设置」，往下找到「好好记账」，把「麦克风」和「语音识别」都打开。"
            )
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("去手机设置里打开").textRole(.bigButton)
            }
            .buttonStyle(FilledButtonStyle(minHeight: 72))
            Button {
                app.route = .add(.expense, AddPreset())
            } label: {
                Text("改用按键记账").textRole(.button)
            }
            .buttonStyle(OutlineButtonStyle())
        }
    }

    // MARK: 动作

    private func setUp() {
        recognizer.simulatedText = LaunchOptions.current.voiceText
        if let partial = preset.listeningPartial {
            recognizer.showListeningPreview(partial)
            phase = .listening
        } else if let text = preset.confirmText {
            phase = .result(VoiceParser.parse(text, now: AppClock.now()))
        }
    }

    private func beginListening() {
        if recognizer.simulatedText != nil || LaunchOptions.current.disableSystemPrompts {
            startRecognizer()
            return
        }
        switch SpeechRecognizer.permission() {
        case .granted: startRecognizer()
        case .notDetermined: phase = .explainPermission
        case .denied: phase = .denied
        }
    }

    private func startRecognizer() {
        speaker.stop()
        pulse = false
        recognizer.start()
    }

    private func handle(_ state: SpeechRecognizer.State) {
        switch state {
        case .listening, .processing:
            phase = .listening
        case .finished(let text):
            phase = .result(VoiceParser.parse(text, now: AppClock.now()))
        case .failed(let message):
            phase = .failed(message)
        case .idle:
            break
        }
    }

    private func retry() {
        recognizer.reset()
        phase = .ready
        beginListening()
    }

    private func save(_ result: VoiceParseResult) {
        guard let cents = result.amountCents else { return }
        let entry = EntryStore.add(context, kind: result.kind, category: result.category, amountCents: cents, date: result.date, note: "")
        Haptics.success()
        let detail = result.kind == .expense ? EntryStore.budgetNote(in: context, budgetCents: budgetCents) : nil
        app.route = nil
        app.showToast("已记下：\(result.category.name) \(Money.yuan(cents))", detail: detail, undo: .removeInserted(entry.uid))
    }

    private func openManual(_ result: VoiceParseResult) {
        recognizer.cancel()
        let offset = DayMath.days(from: result.date, to: AppClock.now(), calendar: .app)
        app.route = .add(result.kind, AddPreset(
            step: result.amountCents == nil ? 1 : 2,
            category: result.amountCents == nil ? nil : result.category,
            amountCents: result.amountCents ?? 0,
            dayOffset: max(0, offset)
        ))
    }

    private func close() {
        recognizer.cancel()
        app.route = nil
    }

    private func summaryLine(_ result: VoiceParseResult, cents: Int) -> String {
        let day = DayText.choice(result.date, now: AppClock.now(), calendar: .app)
        return "\(day) \(result.category.name) \(Money.yuan(cents))"
    }

    private func speechText() -> String {
        switch phase {
        case .ready, .failed:
            return "点中间的大按钮，然后说话，比如说：买菜花了三十五块五。说完再点一下，或者停两秒钟就自动结束。"
        case .explainPermission:
            return "第一次用说话记账，手机会问您能不能用麦克风、能不能把说的话变成文字，请都点允许。"
        case .denied:
            return "手机没有允许好好记账听您说话。请打开手机的设置，找到好好记账，把麦克风和语音识别都打开。"
        case .listening:
            return "正在听您说话。说完了点一下大按钮。"
        case .result(let result):
            return ReadAloud.voiceConfirm(result, now: AppClock.now(), calendar: .app)
        }
    }
}
