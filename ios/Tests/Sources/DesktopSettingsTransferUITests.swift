import XCTest

@MainActor
final class DesktopSettingsTransferUITests: XCTestCase {
    func testTapsSettingsFromPairedPS5Library() throws {
        guard ProcessInfo.processInfo.environment["CHIAKI_PAIRED_PS5"] == "1" else {
            throw XCTSkip("Set TEST_RUNNER_CHIAKI_PAIRED_PS5=1 on a simulator with a paired PS5.")
        }
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "io.github.chiaki-ng.chiaki-ng")
        app.launch()

        let ps5 = app.descendants(matching: .any).matching(NSPredicate(
            format: "label CONTAINS[c] %@ OR label CONTAINS[c] %@", "PlayStation 5", "PS5"
        )).firstMatch
        let play = app.descendants(matching: .any).matching(NSPredicate(
            format: "label IN %@", ["Play", "Wake", "Connect", "游玩", "唤醒", "连接"]
        )).firstMatch
        try require(ps5, "The paired PS5 is missing from the library.")
        try require(play, "The PS5 library card is missing its action.")

        let transfer = try require(app.buttons["desktop-settings-transfer"],
                                   "The library has no settings transfer button.")
        let window = app.windows.firstMatch
        let frame = window.frame
        let importRow = app.buttons["desktop-settings-import"]
        let exportRow = app.buttons["desktop-settings-export"]
        for yOffset: CGFloat in [0, 12] {
            let buttonFrame = transfer.frame
            let point = CGPoint(x: buttonFrame.midX, y: buttonFrame.midY + yOffset)
            XCTAssertTrue(frame.contains(point), "The settings touch target is outside the app window.")
            let offset = CGVector(dx: point.x - frame.minX, dy: point.y - frame.minY)
            let tap = "Tap settings at (\(Int(offset.dx)), \(Int(offset.dy)))"
            let windowSize = "\(Int(frame.width)) × \(Int(frame.height))"
            let buttonSize = "\(Int(buttonFrame.width)) × \(Int(buttonFrame.height))"
            XCTContext.runActivity(named: "\(tap) in \(windowSize) window (\(buttonSize) button, offset \(Int(yOffset)))") { _ in
                window.coordinate(withNormalizedOffset: .zero).withOffset(offset).tap()
            }
            let missingImport = "The settings sheet has no import row after a tap at offset \(yOffset)."
            XCTAssertTrue(try require(importRow, missingImport).isHittable)
            XCTAssertTrue(try require(exportRow, "The settings sheet has no export row.").isHittable)
            try require(button(in: app, named: ["Done", "完成"]), "The transfer sheet has no Done button.").tap()
            XCTAssertTrue(importRow.waitForNonExistence(timeout: 5))
            try require(ps5, "Dismissing settings did not return to the paired PS5.")
            XCTAssertTrue(try require(play, "The library is missing its action after dismissal.").isHittable)
        }
        XCTAssertGreaterThanOrEqual(transfer.frame.height, 44, "The settings touch target is shorter than 44 pt.")
    }

    func testOpensLocalFilesPicker() throws {
        let app = try openImportPicker()
        try openLocalFiles(in: app)
        XCTAssertTrue(localFiles(in: app).exists)
    }

    func testImportsOneConsoleFromLocalFiles() throws {
        guard let basename = ProcessInfo.processInfo.environment["CHIAKI_INI_BASENAME"], !basename.isEmpty else {
            throw XCTSkip("Set TEST_RUNNER_CHIAKI_INI_BASENAME to run the import test.")
        }
        let app = try openImportPicker()
        try openLocalFiles(in: app)

        let file = app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@ OR label == %@",
                                                  basename + ".ini,", basename + ".ini")).firstMatch
        if !file.exists {
            let search = app.searchFields.firstMatch
            try require(search, "The local Files search field is missing.").tap()
            search.typeText(basename)
            try require(file, "The INI did not appear in the local Files search.")
            let submit = app.keyboards.descendants(matching: .any)
                .matching(NSPredicate(format: "label IN %@", ["Search", "搜索", "Return", "换行"])).firstMatch
            if submit.exists && submit.isHittable {
                submit.tap()
            } else if !file.isHittable {
                let window = app.windows.firstMatch
                // The landscape iPhone Duo's remote Files keyboard can be absent from the app's AX tree.
                if window.frame.width > window.frame.height {
                    window.coordinate(withNormalizedOffset: CGVector(dx: 0.81, dy: 0.90)).tap()
                } else {
                    search.typeKey(XCUIKeyboardKey.return.rawValue, modifierFlags: [])
                }
            }
        }

        XCTAssertTrue(file.wait(for: \.isHittable, toEqual: true, timeout: 5),
                      "The INI appeared in Files but could not be selected.")
        file.tap()
        let open = button(in: app, named: ["Open", "打开"])
        if open.exists && open.isHittable { open.tap() }

        let result = try require(app.staticTexts["desktop-settings-result"], "The import result did not appear.")
        XCTAssertTrue([
            "Paired consoles imported: 1. Tap Done to view them.",
            "已导入 1 台已配对主机。点「完成」查看主机列表。"
        ].contains(result.label), "Import feedback: \(result.label)")
        try require(button(in: app, named: ["Done", "完成"]), "The transfer sheet cannot be dismissed.").tap()
        let play = app.descendants(matching: .any).matching(NSPredicate(
            format: "label IN %@", ["Play", "Wake", "Connect", "游玩", "唤醒", "连接"]
        )).firstMatch
        try require(play, "The console library did not show the imported console’s action.")
    }

    func testExportsConsoleToLocalDocuments() throws {
        guard let documentsPath = ProcessInfo.processInfo.environment["CHIAKI_EXPORT_DOCUMENTS"],
              !documentsPath.isEmpty else {
            throw XCTSkip("Set TEST_RUNNER_CHIAKI_EXPORT_DOCUMENTS to run the export test.")
        }
        let documents = URL(fileURLWithPath: documentsPath, isDirectory: true)
        let filename = "chiaki-ng-iPad.ini"
        let files = FileManager.default
        let names = try files.contentsOfDirectory(atPath: documents.path)
        if names.contains(where: ["chiaki-ng-iPad", filename, filename + ".ini"].contains) {
            throw XCTSkip("A previous export already exists in local Documents.")
        }

        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "io.github.chiaki-ng.chiaki-ng")
        app.launch()
        try require(app.buttons["desktop-settings-transfer"], "The transfer button is missing.").tap()
        try require(app.buttons["desktop-settings-export"], "The export button is missing.").tap()
        let destination = localFiles(in: app).navigationBars.staticTexts["chiaki-ng"].firstMatch
        try require(destination, "The export picker did not open the local chiaki-ng folder.")
        let save = app.buttons["DOCPicker.actionButton"]
        try require(save, "The local export picker has no Save button.")
        XCTAssertTrue(["Save", "存储", "保存"].contains(save.label))
        save.tap()
        let result = try require(app.staticTexts["desktop-settings-result"], "The export did not complete.")
        XCTAssertTrue(["Saved the desktop-compatible INI.", "已保存桌面端可导入的 INI 文件。"].contains(result.label))
        XCTAssertTrue(files.fileExists(atPath: documents.appendingPathComponent(filename).path))
    }

    private func openImportPicker() throws -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "io.github.chiaki-ng.chiaki-ng")
        app.launch()
        try require(app.buttons["desktop-settings-transfer"], "The transfer button is missing.").tap()
        try require(app.buttons["desktop-settings-import"], "The import button is missing.").tap()
        return app
    }

    private func openLocalFiles(in app: XCUIApplication) throws {
        let root = localFiles(in: app)
        if root.exists { return }
        let tabs = app.tabBars["DOC.browsingModeTabBar"]
        let browse = tabs.buttons.matching(NSPredicate(format: "label IN %@", ["Browse", "浏览"])).firstMatch
        try require(browse, "The system Files Browse tab is missing.").tap()
        let location = app.cells.matching(NSPredicate(format: "label IN %@", [
            "On My iPhone", "On My iPad", "我的 iPhone", "我的 iPad", "我的iPhone", "我的iPad"
        ])).firstMatch
        if !location.waitForExistence(timeout: 3), !root.exists {
            browse.tap()
        }
        if !root.exists {
            try require(location, "No On My iPhone or On My iPad location is available.").tap()
            try require(root, "The picker did not open the local Files provider.")
        }
    }

    private func localFiles(in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH %@", "DOC.browsingRoot Source: com.apple.FileProvider.LocalStorage"
        )).firstMatch
    }

    private func button(in app: XCUIApplication, named labels: [String]) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label IN %@", labels)).firstMatch
    }

    @discardableResult
    private func require(_ element: XCUIElement, _ message: String) throws -> XCUIElement {
        try XCTUnwrap(element.waitForExistence(timeout: 8) ? element : nil, message)
    }
}
