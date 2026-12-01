import SwiftUI

// MARK: - 字号和整体外观

struct RoleFont: ViewModifier {
    let role: TextRole
    @Environment(\.dynamicTypeSize) private var dynamicType

    func body(content: Content) -> some View {
        content.font(.system(size: role.size(for: dynamicType), weight: role.weight, design: role.design))
    }
}

extension View {
    /// 按用途设置字号：会跟着 App 里的「字的大小」和手机的动态字体一起变大
    func textRole(_ role: TextRole) -> some View {
        modifier(RoleFont(role: role))
    }
}

/// 全 App 统一外观：字号档位、固定浅色（保证对比度）、主题色
struct AppAppearance: ViewModifier {
    @AppStorage(SettingsKeys.fontLevel) private var fontLevelRaw = 0
    @Environment(\.dynamicTypeSize) private var systemSize

    func body(content: Content) -> some View {
        let level = FontLevel(rawValue: fontLevelRaw) ?? .large
        content
            .environment(\.dynamicTypeSize, max(systemSize, level.minimumSize))
            .preferredColorScheme(.light)
            .tint(Theme.primary)
    }
}

// MARK: - 按钮样式（按下时都有轻微震动）

struct TapHaptic: ViewModifier {
    let isPressed: Bool

    func body(content: Content) -> some View {
        content.onChange(of: isPressed) { _, pressed in
            if pressed { Haptics.tap() }
        }
    }
}

/// 实心大按钮
struct FilledButtonStyle: ButtonStyle {
    var color: Color = Theme.primary
    var textColor: Color = .white
    var minHeight: CGFloat = 68

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(textColor)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).fill(color))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .strokeBorder(Theme.ink.opacity(configuration.isPressed ? 0.5 : 0), lineWidth: 4)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .modifier(TapHaptic(isPressed: configuration.isPressed))
    }
}

/// 白底描边大按钮
struct OutlineButtonStyle: ButtonStyle {
    var color: Color = Theme.ink
    var minHeight: CGFloat = 64
    /// 底色；放在深色提示框里时用深色底
    var fill: Color = .white
    var pressedFill: Color = Theme.primaryTint

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .background(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .fill(configuration.isPressed ? pressedFill : fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .strokeBorder(color, lineWidth: 2.5)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .modifier(TapHaptic(isPressed: configuration.isPressed))
    }
}

/// 小按钮（返回、读给我听、设置…），也至少 60×60
struct PillButtonStyle: ButtonStyle {
    var color: Color = Theme.ink

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minWidth: Theme.minTap, minHeight: Theme.minTap)
            .background(Capsule().fill(configuration.isPressed ? Theme.primaryTint : Color.white))
            .overlay(Capsule().strokeBorder(color, lineWidth: 2))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .modifier(TapHaptic(isPressed: configuration.isPressed))
    }
}

/// 类别方块、选项方块：选中时深蓝粗边框 + 打勾，不只靠颜色
struct TileButtonStyle: ButtonStyle {
    var isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.ink)
            .background(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .fill(isSelected || configuration.isPressed ? Theme.primaryTint : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .strokeBorder(isSelected ? Theme.primary : Theme.border, lineWidth: isSelected ? 4 : 2)
            )
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.primary)
                        .padding(5)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .modifier(TapHaptic(isPressed: configuration.isPressed))
    }
}

/// 日期等小选项：选中时实心深蓝 + 角上打勾
struct ChipButtonStyle: ButtonStyle {
    var isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isSelected ? Color.white : Theme.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(minWidth: 64, minHeight: Theme.minTap)
            .background(
                Capsule().fill(isSelected ? Theme.primary : (configuration.isPressed ? Theme.primaryTint : Color.white))
            )
            .overlay(Capsule().strokeBorder(isSelected ? Theme.primary : Theme.border, lineWidth: 2))
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Color.white, Theme.income)
                        .offset(x: 4, y: -4)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .modifier(TapHaptic(isPressed: configuration.isPressed))
    }
}

/// 数字键：每个键至少 70pt 高
struct KeyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 70)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(configuration.isPressed ? Theme.primaryTint : Color.white)
            )
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.border, lineWidth: 2))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .modifier(TapHaptic(isPressed: configuration.isPressed))
    }
}

/// 整行、卡片式的按钮：只做按下反馈
struct PressFeedbackStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .modifier(TapHaptic(isPressed: configuration.isPressed))
    }
}

// MARK: - 排版：放不下就自动换行 / 改成竖排

private let scrollBottomID = "app.scroll.bottom"

/// 全 App 的滚动页面：一直显示滚动条（提醒还能往下翻）；
/// 自动截图时（启动参数 -scrollToBottom）打开后滚到最下面，方便检查下半部分
struct AppScrollView<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    content()
                    Color.clear
                        .frame(height: 1)
                        .id(scrollBottomID)
                        .accessibilityHidden(true)
                }
            }
            .scrollIndicators(.visible)
            .task {
                guard LaunchOptions.current.scrollToBottom else { return }
                // 等页面排好版再滚；账本是按需加载的长列表，滚两次保证真的到底
                for _ in 0..<2 {
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    proxy.scrollTo(scrollBottomID, anchor: .bottom)
                }
            }
        }
    }
}

/// 横着放得下就横排，放不下就改成竖排
struct AdaptiveStack<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: spacing) { content() }
            VStack(alignment: .leading, spacing: spacing) { content() }
        }
    }
}

/// 自适应网格：默认 3 列；字大了、屏幕窄了就变成 2 列、1 列
struct AdaptiveGrid: Layout {
    var minItemWidth: CGFloat
    var maxColumns: Int = 3
    var spacing: CGFloat = 10

    private func columns(for width: CGFloat) -> Int {
        guard width.isFinite, width > 0 else { return maxColumns }
        let n = Int((width + spacing) / (minItemWidth + spacing))
        return max(1, min(maxColumns, n))
    }

    private func rowHeights(_ subviews: Subviews, columns: Int, itemWidth: CGFloat) -> [CGFloat] {
        var heights: [CGFloat] = []
        var index = 0
        while index < subviews.count {
            var h: CGFloat = 0
            for i in index..<min(index + columns, subviews.count) {
                h = max(h, subviews[i].sizeThatFits(ProposedViewSize(width: itemWidth, height: nil)).height)
            }
            heights.append(h)
            index += columns
        }
        return heights
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? (minItemWidth * CGFloat(maxColumns) + spacing * CGFloat(maxColumns - 1))
        let cols = columns(for: width)
        let itemWidth = (width - CGFloat(cols - 1) * spacing) / CGFloat(cols)
        let heights = rowHeights(subviews, columns: cols, itemWidth: itemWidth)
        let total = heights.reduce(0, +) + CGFloat(max(0, heights.count - 1)) * spacing
        return CGSize(width: width, height: total)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cols = columns(for: bounds.width)
        let itemWidth = (bounds.width - CGFloat(cols - 1) * spacing) / CGFloat(cols)
        let heights = rowHeights(subviews, columns: cols, itemWidth: itemWidth)
        var y = bounds.minY
        for (row, rowHeight) in heights.enumerated() {
            for col in 0..<cols {
                let index = row * cols + col
                guard index < subviews.count else { break }
                let x = bounds.minX + CGFloat(col) * (itemWidth + spacing)
                subviews[index].place(
                    at: CGPoint(x: x, y: y),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: itemWidth, height: rowHeight)
                )
            }
            y += rowHeight + spacing
        }
    }
}

/// 一个挨一个排，放不下就换到下一行
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    private func sizes(_ subviews: Subviews, maxWidth: CGFloat) -> [CGSize] {
        subviews.map { sub in
            let ideal = sub.sizeThatFits(.unspecified)
            if ideal.width > maxWidth {
                return sub.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            }
            return ideal
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var widest: CGFloat = 0
        for size in sizes(subviews, maxWidth: maxWidth) {
            if x > 0 && x + size.width > maxWidth {
                y += lineHeight + lineSpacing
                x = 0
                lineHeight = 0
            }
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let all = sizes(subviews, maxWidth: bounds.width)
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0
        for (index, size) in all.enumerated() {
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += lineHeight + lineSpacing
                x = bounds.minX
                lineHeight = 0
            }
            subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

// MARK: - 常用小部件

struct SectionTitle: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .textRole(.headline)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

struct Card<Content: View>: View {
    var background: Color = Theme.card
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content() }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(background))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Theme.border.opacity(0.55), lineWidth: 1.5)
            )
    }
}

/// 提示框（温和的淡黄色，不吓人）
struct NoticeCard: View {
    var symbol: String = "lightbulb.fill"
    let text: String
    var background: Color = Theme.gentle

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .textRole(.headline)
                .foregroundStyle(Theme.ink)
                .accessibilityHidden(true)
            Text(text)
                .textRole(.body)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(background))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.border.opacity(0.5), lineWidth: 1.5)
        )
        .accessibilityElement(children: .combine)
    }
}

struct EmptyCard: View {
    let text: String
    var identifier: String = "empty"

    var body: some View {
        Text(text)
            .textRole(.body)
            .foregroundStyle(Theme.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Theme.border.opacity(0.55), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
            )
            .accessibilityIdentifier(identifier)
    }
}

/// 「支出」「收入」字样（文字说明，不只靠颜色）
struct KindBadge: View {
    let kind: RecordKind

    var body: some View {
        Text(kind.title)
            .textRole(.bodyBold)
            .foregroundStyle(Theme.color(for: kind))
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Capsule().fill(Theme.tint(for: kind)))
            .overlay(Capsule().strokeBorder(Theme.color(for: kind), lineWidth: 2))
    }
}

struct CategoryIcon: View {
    let category: RecordCategory
    var size: CGFloat = 48

    var body: some View {
        Image(systemName: category.symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(Theme.color(for: category.kind))
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.tint(for: category.kind)))
            .accessibilityHidden(true)
    }
}

/// 金额：「支出 35.5 元」。数字放不下时自动缩小，不会被截断。
struct AmountText: View {
    let kind: RecordKind?
    let cents: Int
    var role: TextRole = .rowAmount
    var color: Color? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if let kind {
                Text(kind.title).textRole(.bodyBold)
            }
            Text(Money.plain(cents))
                .textRole(role)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            Text("元").textRole(.bodyBold)
        }
        .foregroundStyle(color ?? kind.map { Theme.color(for: $0) } ?? Theme.ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((kind.map { "\($0.title) " } ?? "") + Money.yuan(cents))
    }
}

struct HintText: View {
    let text: String

    var body: some View {
        NoticeCard(symbol: "hand.point.up.left.fill", text: text)
            .accessibilityIdentifier("hint")
    }
}

// MARK: - 页面顶部

/// 「读给我听」：再点一下就停
struct ReadAloudButton: View {
    let speech: () -> String
    @EnvironmentObject private var speaker: Speaker

    var body: some View {
        Button {
            if speaker.isSpeaking {
                speaker.stop()
            } else {
                speaker.speak(speech())
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: speaker.isSpeaking ? "stop.circle.fill" : "speaker.wave.2.fill")
                    .accessibilityHidden(true)
                Text(verbatim: speaker.isSpeaking ? "停止朗读" : "读给我听")
            }
            .textRole(.button)
        }
        .buttonStyle(PillButtonStyle(color: Theme.primary))
        .accessibilityLabel(speaker.isSpeaking ? "停止朗读" : "读给我听")
        .accessibilityIdentifier("readAloud")
        .accessibilityShowsLargeContentViewer()
    }
}

/// 第一层页面的顶部：大标题 + 读给我听（+ 右上角其他按钮）
struct PageHeader<Trailing: View>: View {
    let title: String
    let speech: () -> String
    let trailing: () -> Trailing

    init(title: String, speech: @escaping () -> String, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.speech = speech
        self.trailing = trailing
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                titleText
                Spacer(minLength: 8)
                buttons
            }
            VStack(alignment: .leading, spacing: 10) {
                titleText
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { buttons }
                    VStack(alignment: .leading, spacing: 10) { buttons }
                }
            }
        }
        .padding(.top, 8)
    }

    private var titleText: some View {
        Text(title)
            .textRole(.title)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var buttons: some View {
        ReadAloudButton(speech: speech)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        trailing()
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String, speech: @escaping () -> String) {
        self.init(title: title, speech: speech) { EmptyView() }
    }
}

/// 第二层页面的顶部：左上角带文字的「返回」+ 读给我听 + 标题
struct SubPageHeader: View {
    var title: String?
    var backTitle: String = "返回"
    let onBack: () -> Void
    let speech: () -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    backButton
                    Spacer(minLength: 8)
                    ReadAloudButton(speech: speech)
                }
                VStack(alignment: .leading, spacing: 8) {
                    backButton
                    ReadAloudButton(speech: speech)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            if let title {
                Text(title)
                    .textRole(.title)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.page)
    }

    private var backButton: some View {
        Button(action: onBack) {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").accessibilityHidden(true)
                Text(backTitle)
            }
            .textRole(.button)
        }
        .buttonStyle(PillButtonStyle())
        .accessibilityLabel(backTitle)
        .accessibilityIdentifier("nav.back")
        .accessibilityShowsLargeContentViewer()
    }
}

// MARK: - 大的确认框（不用系统小弹窗）

struct ConfirmOverlay: View {
    let title: String
    var message: String? = nil
    let confirmTitle: String
    let cancelTitle: String
    var confirmColor: Color = Theme.primary
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.6)
                .ignoresSafeArea()
                .accessibilityHidden(true)
            // 字号最大到「辅助 3 档」：最大辅助字号下整个框也能放进 iPhone SE 的屏幕，两个按钮都看得见；
            // 万一还放不下，就可以上下滑动（一直显示滚动条）
            ViewThatFits(in: .vertical) {
                card.padding(20)
                ScrollView { card.padding(20) }
                    .scrollIndicators(.visible)
                    .scrollBounceBehavior(.basedOnSize)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        }
        .accessibilityAddTraits(.isModal)
    }

    private var card: some View {
        VStack(spacing: 16) {
            Text(title)
                .textRole(.title)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("confirm.title")
            if let message {
                Text(message)
                    .textRole(.body)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Group {
                Button(action: onConfirm) {
                    Text(confirmTitle).textRole(.bigButton)
                }
                .buttonStyle(FilledButtonStyle(color: confirmColor))
                .accessibilityIdentifier("confirm.ok")
                Button(action: onCancel) {
                    Text(cancelTitle).textRole(.bigButton)
                }
                .buttonStyle(OutlineButtonStyle())
                .accessibilityIdentifier("confirm.cancel")
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .padding(20)
        .frame(maxWidth: 560)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color.white))
    }
}
