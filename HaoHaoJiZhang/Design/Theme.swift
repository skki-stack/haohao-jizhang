import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

/// 颜色：白底深色字。所有文字和背景的对比度都在 7:1 以上（见 README 里的计算）。
enum Theme {
    static let page = Color(hex: 0xF5F3EE)          // 页面底色（米白）
    static let card = Color.white
    static let ink = Color(hex: 0x1A1A1A)           // 主要文字，对白色 17:1
    static let inkSecondary = Color(hex: 0x3D3D3D)  // 次要文字，对白色 10.9:1
    static let border = Color(hex: 0x5A5A5A)
    static let expense = Color(hex: 0x9A0007)       // 支出深红，对白色 8.8:1
    static let expenseTint = Color(hex: 0xFBE9E9)
    static let income = Color(hex: 0x145218)        // 收入深绿，对白色 9.3:1
    static let incomeTint = Color(hex: 0xE6F2E7)
    static let primary = Color(hex: 0x0B3D91)       // 操作深蓝，对白色 10:1
    static let primaryTint = Color(hex: 0xE5ECF8)
    static let gentle = Color(hex: 0xFFF3D1)        // 温和提醒的淡黄底
    static let toast = Color(hex: 0x1A1A1A)

    static let corner: CGFloat = 18
    static let minTap: CGFloat = 60

    static func color(for kind: RecordKind) -> Color { kind == .expense ? expense : income }
    static func tint(for kind: RecordKind) -> Color { kind == .expense ? expenseTint : incomeTint }
}

/// 字的用途。默认档（「大」）下正文 22pt、说明 20pt、关键金额 34pt 以上。
enum TextRole {
    case caption, captionBold, body, bodyBold, tile, tab, button, headline, bigButton, title, rowAmount, amount, bigAmount, key

    var base: CGFloat {
        switch self {
        case .caption, .captionBold: return 20
        case .body, .bodyBold, .tile, .tab: return 22
        case .button: return 24
        case .headline: return 26
        case .bigButton: return 28
        case .title: return 30
        case .rowAmount: return 34
        case .key: return 36
        case .amount: return 44
        case .bigAmount: return 58
        }
    }

    var weight: Font.Weight {
        switch self {
        case .caption, .body: return .regular
        case .captionBold, .bodyBold, .tile, .key: return .semibold
        case .tab, .button, .headline, .bigButton, .title, .rowAmount: return .bold
        case .amount, .bigAmount: return .heavy
        }
    }

    var design: Font.Design {
        switch self {
        case .rowAmount, .amount, .bigAmount, .key: return .rounded
        default: return .default
        }
    }

    /// 跟着哪条系统字号曲线放大：越大的字放大得越慢，和苹果自己的规律一致
    var curve: UIFont.TextStyle {
        switch self {
        case .caption, .captionBold: return .title3
        case .body, .bodyBold, .tile, .tab, .button: return .title2
        case .headline, .bigButton: return .title1
        case .title, .rowAmount, .key, .amount, .bigAmount: return .largeTitle
        }
    }

    @MainActor
    func size(for dynamicType: DynamicTypeSize) -> CGFloat {
        Metrics.scaled(base, dynamicType, curve: curve)
    }
}

enum Metrics {
    /// 按动态字体放大一个尺寸（图标、间距等）
    @MainActor
    static func scaled(_ value: CGFloat, _ dynamicType: DynamicTypeSize, curve: UIFont.TextStyle = .title2) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: dynamicType.contentSizeCategory)
        return UIFontMetrics(forTextStyle: curve).scaledValue(for: value, compatibleWith: traits)
    }
}

extension DynamicTypeSize {
    var contentSizeCategory: UIContentSizeCategory {
        switch self {
        case .xSmall: return .extraSmall
        case .small: return .small
        case .medium: return .medium
        case .large: return .large
        case .xLarge: return .extraLarge
        case .xxLarge: return .extraExtraLarge
        case .xxxLarge: return .extraExtraExtraLarge
        case .accessibility1: return .accessibilityMedium
        case .accessibility2: return .accessibilityLarge
        case .accessibility3: return .accessibilityExtraLarge
        case .accessibility4: return .accessibilityExtraExtraLarge
        case .accessibility5: return .accessibilityExtraExtraExtraLarge
        @unknown default: return .large
        }
    }
}

/// App 里「字的大小」三档。档位只会把字调得更大，不会比手机系统设置的更小。
enum FontLevel: Int, CaseIterable, Identifiable {
    case large = 0
    case extraLarge = 1
    case huge = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .large: return "大"
        case .extraLarge: return "特大"
        case .huge: return "超大"
        }
    }

    var minimumSize: DynamicTypeSize {
        switch self {
        case .large: return .large
        case .extraLarge: return .xxLarge
        case .huge: return .accessibility1
        }
    }
}

@MainActor
enum Haptics {
    /// 点按时轻轻震一下
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
