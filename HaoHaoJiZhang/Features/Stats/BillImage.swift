import SwiftData
import SwiftUI
import UIKit

/// 账单图片里要放的内容
struct BillContent {
    struct Line: Identifiable {
        let id = UUID()
        let day: String
        let text: String
    }

    var summary: MonthSummary
    var isCurrentMonth: Bool
    var biggest: [Line]
    var generatedAt: String

    static func make(entries: [LedgerEntry], month: MonthKey, now: Date) -> BillContent {
        let cal = Calendar.app
        let summary = Stats.summary(entries.map(\.snapshot), month: month, calendar: cal)
        let biggest = entries
            .filter { $0.kind == .expense && month.contains($0.date, calendar: cal) }
            .sorted { $0.amountCents > $1.amountCents }
            .prefix(5)
            .map { Line(day: DayText.monthDay($0.date, now: now, calendar: cal), text: "\($0.category.name)  \(Money.yuan($0.amountCents))") }
        return BillContent(
            summary: summary,
            isCurrentMonth: month == MonthKey(now, calendar: cal),
            biggest: Array(biggest),
            generatedAt: DayText.monthDay(now, now: now, calendar: cal)
        )
    }
}

/// 发给子女的账单图片（固定大字号，在微信里也看得清）
struct BillImageView: View {
    let content: BillContent

    private let width: CGFloat = 600
    private let padding: CGFloat = 32

    var body: some View {
        let s = content.summary
        let maxCents = max(s.expenseBreakdown.first?.cents ?? 1, 1)
        let barWidth = width - padding * 2
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 10) {
                Image(systemName: "book.closed.fill")
                Text("好好记账")
            }
            .font(.system(size: 28, weight: .bold))
            .foregroundStyle(Theme.primary)

            Text("\(s.month.title)账单")
                .font(.system(size: 44, weight: .heavy))

            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: content.isCurrentMonth ? "这个月一共花了" : "\(s.month.monthName)一共花了")
                    .font(.system(size: 28, weight: .semibold))
                Text(Money.yuan(s.expense))
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.expense)
                Text(s.comparison.sentence)
                    .font(.system(size: 28, weight: .semibold))
                if s.income > 0 {
                    Text("收入一共 \(Money.yuan(s.income))")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(Theme.income)
                }
            }

            Rectangle().fill(Theme.border).frame(height: 2)

            Text("钱花在哪儿了")
                .font(.system(size: 32, weight: .bold))
            if s.expenseBreakdown.isEmpty {
                Text("这个月还没有记支出。")
                    .font(.system(size: 28))
            }
            ForEach(s.expenseBreakdown) { item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(item.category.name)
                        Spacer()
                        Text(Money.yuan(item.cents))
                    }
                    .font(.system(size: 28, weight: .semibold))
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Theme.expense)
                        .frame(width: max(10, barWidth * CGFloat(item.cents) / CGFloat(maxCents)), height: 22)
                }
            }

            if !content.biggest.isEmpty {
                Rectangle().fill(Theme.border).frame(height: 2)
                Text("花得最多的几笔")
                    .font(.system(size: 32, weight: .bold))
                ForEach(content.biggest) { line in
                    HStack {
                        Text(line.day)
                        Spacer()
                        Text(line.text)
                    }
                    .font(.system(size: 26))
                }
            }

            Text("由「好好记账」生成 · \(content.generatedAt)")
                .font(.system(size: 22))
                .foregroundStyle(Theme.inkSecondary)
                .padding(.top, 8)
        }
        .foregroundStyle(Theme.ink)
        .padding(padding)
        .frame(width: width, alignment: .leading)
        .background(Color.white)
        .environment(\.dynamicTypeSize, .large)
    }
}

@MainActor
enum BillSharing {
    /// 用 ImageRenderer 把账单画成图片
    static func render(_ content: BillContent) -> UIImage? {
        let renderer = ImageRenderer(content: BillImageView(content: content))
        renderer.scale = 2
        return renderer.uiImage
    }

    /// 打开系统分享（可以选微信）
    static func share(_ image: UIImage) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        guard let window = scene?.windows.first(where: { $0.isKeyWindow }) ?? scene?.windows.first,
              var top = window.rootViewController else { return }
        while let presented = top.presentedViewController {
            top = presented
        }
        let activity = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = top.view
        top.present(activity, animated: true)
    }
}

/// 自动截图时用来看账单图片长什么样
struct BillPreviewView: View {
    @EnvironmentObject private var app: AppModel
    @Query(sort: LedgerEntry.newestFirst) private var entries: [LedgerEntry]
    @State private var image: UIImage?

    var body: some View {
        VStack(spacing: 0) {
            SubPageHeader(title: "要发出去的账单图片", onBack: { app.route = nil }, speech: {
                "这是要发给子女的账单图片。"
            })
            AppScrollView {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .overlay(Rectangle().strokeBorder(Theme.border, lineWidth: 1))
                        .padding(16)
                        .accessibilityLabel("账单图片")
                }
            }
        }
        .background(Theme.page.ignoresSafeArea())
        .onAppear {
            let content = BillContent.make(entries: entries, month: MonthKey(AppClock.now(), calendar: .app), now: AppClock.now())
            image = BillSharing.render(content)
            #if DEBUG
            if let data = image?.pngData(),
               let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                try? data.write(to: dir.appendingPathComponent("bill.png"))
            }
            #endif
        }
    }
}
