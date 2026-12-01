import AVFoundation
import Foundation
import Speech

/// 说话记账：点一下开始听，再点一下或停顿 2 秒自动结束。不需要长按。
final class SpeechRecognizer: ObservableObject {
    enum State: Equatable {
        case idle
        case listening
        case processing
        case finished(String)
        case failed(String)
    }

    enum Permission {
        case granted
        case notDetermined
        case denied
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var transcript = ""

    /// UI 测试和截图时用：不开麦克风，当作听到了这句话
    var simulatedText: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var timer: Timer?

    static func permission() -> Permission {
        let speech = SFSpeechRecognizer.authorizationStatus()
        let mic = AVAudioApplication.shared.recordPermission
        if speech == .denied || speech == .restricted || mic == .denied {
            return .denied
        }
        if speech == .authorized && mic == .granted {
            return .granted
        }
        return .notDetermined
    }

    /// 先问「语音识别」，再问「麦克风」
    func requestPermission(_ completion: @escaping (Bool) -> Void) {
        SFSpeechRecognizer.requestAuthorization { status in
            guard status == .authorized else {
                DispatchQueue.main.async { completion(false) }
                return
            }
            AVAudioApplication.requestRecordPermission { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        }
    }

    func start() {
        if let text = simulatedText {
            simulate(text)
            return
        }
        cleanUp()
        transcript = ""
        guard let recognizer, recognizer.isAvailable else {
            state = .failed("现在用不了说话记账。可以过一会儿再试，或者先用按键记账。")
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.taskHint = .dictation
            request.contextualStrings = ["买菜", "退休金", "养老金", "红包", "看病", "拿药", "水电燃气", "话费", "子女给的", "块", "毛"]
            if recognizer.supportsOnDeviceRecognition {
                // 手机自己能识别普通话时，就不把声音传到网上
                request.requiresOnDeviceRecognition = true
            }

            let engine = AVAudioEngine()
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                state = .failed("没有找到麦克风。")
                return
            }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            engine.prepare()
            try engine.start()

            self.engine = engine
            self.request = request
            self.task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let isFinal = result?.isFinal ?? false
                let failed = error != nil
                DispatchQueue.main.async {
                    self?.receive(text: text, isFinal: isFinal, failed: failed)
                }
            }
            state = .listening
            restartTimer(after: 8)       // 8 秒都没听到声音就停
        } catch {
            cleanUp()
            state = .failed("麦克风没有打开成功，请再点一次试试。")
        }
    }

    /// 用户点「说完了」，或停顿 2 秒
    func stopListening() {
        guard state == .listening else { return }
        if simulatedText != nil {
            finalize()
            return
        }
        state = .processing
        stopAudio()
        request?.endAudio()
        restartTimer(after: 1.5)         // 最多再等 1.5 秒拿最终结果
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
        cleanUp()
        if state == .listening || state == .processing {
            state = .idle
        }
    }

    func reset() {
        cancel()
        transcript = ""
        state = .idle
    }

    /// 截图用：直接显示「正在听」和听到的一半
    func showListeningPreview(_ partial: String) {
        transcript = partial
        state = .listening
    }

    private func receive(text: String?, isFinal: Bool, failed: Bool) {
        guard state == .listening || state == .processing else { return }
        if let text, !text.isEmpty {
            transcript = text
            if state == .listening {
                restartTimer(after: 2)   // 停顿 2 秒自动结束
            }
        }
        if isFinal || failed {
            finalize()
        }
    }

    private func restartTimer(after seconds: TimeInterval) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            guard let self else { return }
            if self.state == .listening {
                self.stopListening()
            } else {
                self.finalize()
            }
        }
    }

    private func finalize() {
        guard state == .listening || state == .processing else { return }
        timer?.invalidate()
        timer = nil
        cleanUp()
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        state = text.isEmpty
            ? .failed("没有听到声音。请靠近手机，点大按钮再说一次。")
            : .finished(text)
    }

    private func stopAudio() {
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        engine = nil
    }

    private func cleanUp() {
        stopAudio()
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func simulate(_ text: String) {
        transcript = ""
        state = .listening
        let half = String(text.prefix(max(1, text.count / 2)))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, self.state == .listening else { return }
            self.transcript = half
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self, self.state == .listening else { return }
            self.transcript = text
            self.restartTimer(after: 0.8)
        }
    }
}
