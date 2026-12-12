import XCTest
@testable import ScreenshotSweeper

/// 滑动方向映射的测试。默认值必须符合约定：向下 = 保留，向右 = 删除。
@MainActor
final class SwipeConfigTests: XCTestCase {

    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "swipe.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeConfig() -> SwipeConfig {
        SwipeConfig(defaults: defaults)
    }

    func testDefaultsMatchConvention() {
        let config = makeConfig()
        XCTAssertEqual(config.action(for: .down), .keep, "默认向下滑动 = 保留")
        XCTAssertEqual(config.action(for: .right), .delete, "默认向右滑动 = 删除")
        XCTAssertEqual(config.action(for: .up), .skip)
        XCTAssertNil(config.action(for: .left), "默认向左不绑定")
    }

    func testRebindingActionDisplacesOldDirection() {
        let config = makeConfig()
        // 把"保留"改绑到向左，向下的旧绑定应被顶掉
        let displaced = config.set(.keep, for: .left)
        XCTAssertEqual(displaced, .down)
        XCTAssertEqual(config.action(for: .left), .keep)
        XCTAssertNil(config.action(for: .down))
    }

    func testUnbind() {
        let config = makeConfig()
        config.set(nil, for: .right)
        XCTAssertNil(config.action(for: .right))
        XCTAssertEqual(config.direction(for: .delete), nil)
    }

    func testAllDirectionsCanBeUnbound() {
        let config = makeConfig()
        for dir in SwipeDirection.allCases {
            config.set(nil, for: dir)
        }
        XCTAssertTrue(config.mapping.isEmpty, "全部解绑后应保持为空，不能偷偷回落到默认值")
    }

    func testPersistence() {
        let config = makeConfig()
        config.set(.delete, for: .left)

        let reloaded = makeConfig()
        XCTAssertEqual(reloaded.action(for: .left), .delete)
        XCTAssertNil(reloaded.action(for: .right), "原向右的删除绑定已被顶掉")
        XCTAssertEqual(reloaded.action(for: .down), .keep, "其他方向不受影响")
    }

    func testResetRestoresDefaults() {
        let config = makeConfig()
        config.set(nil, for: .down)
        config.reset()
        XCTAssertEqual(config.action(for: .down), .keep)
        XCTAssertEqual(config.action(for: .right), .delete)
    }

    func testDirectionLookup() {
        let config = makeConfig()
        XCTAssertEqual(config.direction(for: .keep), .down)
        XCTAssertEqual(config.direction(for: .delete), .right)
        XCTAssertEqual(config.direction(for: .skip), .up)
    }

    /// v2 存储键：老版本（v1，左删除）的遗留数据在旧键名下，不应污染新默认
    func testOldV1StorageIsIgnored() {
        defaults.set(["left": "delete", "down": "keep"], forKey: "swipe.mapping")
        let config = makeConfig()
        XCTAssertEqual(config.action(for: .right), .delete, "v1 数据被忽略，向右 = 删除")
        XCTAssertNil(config.action(for: .left), "v1 的左删除不生效")
    }
}
