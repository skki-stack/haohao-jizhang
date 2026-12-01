import XCTest

/// 界面测试。都用内存里的临时数据（-uiTesting），不会动到真实的账。
final class MainFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    }

    // MARK: 小工具

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let e = element(id)
        XCTAssertTrue(e.waitForExistence(timeout: 8), "找不到：\(id)", file: file, line: line)
        e.tap()
    }

    private func waitText(_ text: String, timeout: TimeInterval = 8, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts[text].waitForExistence(timeout: timeout), "没看到：\(text)", file: file, line: line)
    }

    private func typeAmount(_ digits: String, file: StaticString = #filePath, line: UInt = #line) {
        for ch in digits {
            tap(ch == "." ? "key.dot" : "key.\(ch)", file: file, line: line)
        }
    }

    // MARK: 需求里要求的完整流程

    func test1_记一笔支出_撤销_再记一笔_账本里修改_删除() throws {
        app.launch()

        // 1. 记一笔支出：买菜 35 元（两步）
        tap("home.addExpense")
        waitText("第 1 步 / 共 2 步")
        tap("category.groceries")
        waitText("第 2 步 / 共 2 步")
        typeAmount("35")
        XCTAssertEqual(element("amount.display").label, "金额 35 元")
        tap("add.save")
        waitText("已记下：买菜 35 元")
        XCTAssertEqual(element("home.today").label, "今天花了 35 元")

        // 2. 10 秒内撤销
        tap("toast.undo")
        waitText("已撤销，这一笔没有记")
        XCTAssertTrue(element("home.empty").waitForExistence(timeout: 5), "撤销后首页应该没有记录")
        XCTAssertEqual(element("home.today").label, "今天花了 0 元")

        // 3. 再记一笔：吃饭 28 元
        tap("home.addExpense")
        tap("category.meals")
        typeAmount("28")
        tap("add.save")
        waitText("已记下：吃饭 28 元")
        tap("toast.ok")
        XCTAssertEqual(element("home.today").label, "今天花了 28 元")

        // 4. 到账本里改成 30 元
        tap("tab.ledger")
        let row = app.buttons.matching(identifier: "record.row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("今天"), row.label)
        XCTAssertTrue(row.label.contains("吃饭"), row.label)
        XCTAssertTrue(row.label.contains("支出 28 元"), row.label)
        row.tap()
        waitText("修改这一笔")
        tap("edit.changeAmount")
        tap("amount.clear")
        typeAmount("30")
        tap("edit.save")
        waitText("已改好：吃饭 30 元")
        tap("toast.ok")
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("支出 30 元"), "账本里应该改成 30 元，实际是：\(row.label)")

        // 5. 删除，要二次确认
        row.tap()
        waitText("修改这一笔")
        tap("edit.delete")
        waitText("确定要删掉这一笔吗？")
        tap("confirm.ok")
        waitText("已删掉：吃饭 30 元")
        XCTAssertTrue(element("ledger.empty").waitForExistence(timeout: 5), "删掉后账本应该是空的")
    }

    // MARK: 其他功能

    func test2_说话记账_确认后记下() throws {
        app.launchArguments += ["-voiceText", "买菜花了三十五块五"]
        app.launch()
        tap("home.voice")
        tap("voice.mic")
        let summary = element("voice.summary")
        XCTAssertTrue(summary.waitForExistence(timeout: 10))
        XCTAssertEqual(summary.label, "今天 买菜 35.5 元")
        tap("voice.confirm")
        waitText("已记下：买菜 35.5 元")
        XCTAssertEqual(element("home.today").label, "今天花了 35.5 元")
    }

    func test3_说话记账_不对可以重新说() throws {
        app.launchArguments += ["-voiceText", "昨天去医院拿药两百八"]
        app.launch()
        tap("home.voice")
        tap("voice.mic")
        XCTAssertTrue(element("voice.summary").waitForExistence(timeout: 10))
        XCTAssertEqual(element("voice.summary").label, "昨天 看病买药 280 元")
        tap("voice.retry")
        XCTAssertTrue(element("voice.summary").waitForExistence(timeout: 10))
        tap("nav.back")
        XCTAssertTrue(element("home.empty").waitForExistence(timeout: 5), "没点「对，记下来」就不应该记")
    }

    func test4_超过一万要再问一次() throws {
        app.launch()
        tap("home.addExpense")
        tap("category.groceries")
        typeAmount("10000")
        tap("add.save")
        waitText("是 10000 元吗？")
        tap("confirm.cancel")
        waitText("第 2 步 / 共 2 步")
        tap("key.back")
        XCTAssertEqual(element("amount.display").label, "金额 1000 元")
        tap("add.save")
        waitText("已记下：买菜 1000 元")
    }

    func test5_记一笔收入() throws {
        app.launch()
        tap("home.addIncome")
        waitText("第 1 步 / 共 2 步")
        XCTAssertTrue(element("category.pension").exists)
        XCTAssertTrue(element("category.fromChildren").exists)
        tap("category.pension")
        typeAmount("4200")
        tap("add.save")
        waitText("已记下：退休金 4200 元")
        tap("toast.ok")
        tap("tab.ledger")
        let row = app.buttons.matching(identifier: "record.row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("收入 4200 元"), row.label)
    }

    func test6_第一次打开的说明可以翻页() throws {
        app.launchArguments += ["-showOnboarding"]
        app.launch()
        waitText("第 1 页，共 3 页")
        tap("onboarding.next")
        waitText("第 2 页，共 3 页")
        tap("onboarding.next")
        waitText("第 3 页，共 3 页")
        tap("onboarding.start")
        XCTAssertTrue(element("home.addExpense").waitForExistence(timeout: 6))
    }

    func test7_说明可以跳过() throws {
        app.launchArguments += ["-showOnboarding"]
        app.launch()
        tap("onboarding.skip")
        XCTAssertTrue(element("home.addExpense").waitForExistence(timeout: 6))
    }

    func test8_设置字号和预算() throws {
        app.launch()
        tap("home.settings")
        tap("font.2")
        XCTAssertTrue(element("font.2").isSelected, "选了「超大」应该显示已选")
        tap("budget.edit")
        typeAmount("3000")
        tap("budget.done")
        XCTAssertEqual(element("budget.value").label, "每月预算：3000 元")
        tap("nav.back")
        XCTAssertTrue(element("home.addExpense").waitForExistence(timeout: 6))
    }

    func test9_统计页和读给我听() throws {
        app.launchArguments += ["-demoData"]
        app.launch()
        tap("tab.stats")
        XCTAssertTrue(element("stats.total").waitForExistence(timeout: 6))
        XCTAssertTrue(element("stats.comparison").label.hasPrefix("比上个月") || element("stats.comparison").label.hasPrefix("和上个月"))
        XCTAssertFalse(element("stats.total").label.contains("-"), "不能显示负数")
        XCTAssertTrue(element("stats.bar.gifts").waitForExistence(timeout: 4), "条形图旁边要写类别名")
        XCTAssertTrue(element("stats.bar.gifts").label.hasPrefix("人情红包，1000 元"), element("stats.bar.gifts").label)
        // 点「读给我听」不能闪退；朗读中按钮会变成「停止朗读」，再点一下停下
        tap("readAloud")
        Thread.sleep(forTimeInterval: 1)
        tap("readAloud")
        XCTAssertTrue(element("readAloud").exists)
    }
}

/// 自动检查：每个页面、默认字号和最大辅助字号下——
/// 1. 能点的按钮都不小于 60×60，也没有伸到屏幕左右两边外面；
/// 2. 确认框（「是 10000 元吗？」「确定要删掉吗？」）的两个按钮都在屏幕里，不用滑动就能点到；
/// 3. 默认字号下：首页三个大按钮、第 2 步的整个数字键盘不用往下翻就能看到；
/// 4. 「设置」在首页右上角。
final class LayoutAuditUITests: XCTestCase {
    func testAllButtonsAtLeast60pt() throws {
        let screens = [
            "home", "addExpense", "addIncome", "amount", "bigAmount", "otherDay", "saved", "voice", "voiceConfirm",
            "ledger", "edit", "deleteConfirm", "stats", "settings", "onboarding1", "onboarding2", "onboarding3",
        ]
        let defaultSize = "UICTContentSizeCategoryL"
        let sizes = [defaultSize, "UICTContentSizeCategoryAccessibilityXXXL"]
        var problems: [String] = []
        var checked = 0
        for size in sizes {
            for screen in screens {
                let app = XCUIApplication()
                app.launchArguments = [
                    "-uiTesting", "-demoData", "-holdToast", "-screen", screen,
                    "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
                    "-UIPreferredContentSizeCategoryName", size,
                ]
                app.launch()
                _ = app.buttons.firstMatch.waitForExistence(timeout: 5)
                Thread.sleep(forTimeInterval: 1.5)
                let window = app.windows.firstMatch.frame
                let place = "\(size == defaultSize ? "默认字号" : "最大辅助字号") / \(screen)"

                for button in app.buttons.allElementsBoundByIndex where button.exists && button.isHittable {
                    checked += 1
                    let f = button.frame
                    if f.width < 59.5 || f.height < 59.5 {
                        problems.append("\(place)：「\(button.label)」只有 \(Int(f.width))×\(Int(f.height))")
                    }
                    if f.minX < window.minX - 1 || f.maxX > window.maxX + 1 {
                        problems.append("\(place)：「\(button.label)」伸到屏幕外面了（x \(Int(f.minX))…\(Int(f.maxX))）")
                    }
                }

                if screen == "bigAmount" || screen == "deleteConfirm" {
                    for id in ["confirm.ok", "confirm.cancel"] {
                        let b = app.buttons[id]
                        if !b.exists || !b.isHittable || b.frame.maxY > window.maxY + 1 {
                            problems.append("\(place)：确认框的按钮「\(id)」不在屏幕里，点不到")
                        }
                    }
                }
                if screen == "home" {
                    let settings = app.buttons["home.settings"]
                    let read = app.buttons["readAloud"]
                    if !(settings.frame.midX > window.midX && settings.frame.minY <= read.frame.minY + 1) {
                        problems.append("\(place)：「设置」不在右上角")
                    }
                }
                if size == defaultSize && screen == "home" {
                    let voice = app.buttons["home.voice"].frame
                    let tabBarTop = app.buttons["tab.home"].frame.minY
                    if voice.maxY > tabBarTop - 4 {
                        problems.append("\(place)：「说话记账」被底部标签挡住了，要往下翻才能看全")
                    }
                }
                if size == defaultSize && screen == "amount" {
                    let saveTop = app.buttons["add.save"].frame.minY
                    for id in ["key.dot", "key.0", "key.back"] where app.buttons[id].frame.maxY > saveTop + 0.5 {
                        problems.append("\(place)：数字键「\(id)」被「记下来」挡住了，要往下翻才能按")
                    }
                }
                app.terminate()
            }
        }
        print("检查了 \(checked) 个按钮")
        XCTAssertGreaterThan(checked, 100)
        XCTAssertTrue(problems.isEmpty, "发现这些排版问题：\n" + problems.joined(separator: "\n"))
    }
}
