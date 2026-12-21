import XCTest
@testable import BetterShortcuts

/// A chord stays registered exactly while a closure or stream uses it.
final class HandlerlessRegistrationTests: XCTestCase {

	@MainActor
	func testSharedChordSurvivesHandlerAndBindingRemoval() {
		let other = BetterShortcuts.Name(UUID().uuidString)
		let chord = BetterShortcuts.Shortcut(.k, modifiers: [.control, .option, .command, .shift])
		defer {
			BetterShortcuts.removeHandler(for: other)
			BetterShortcuts.reset(other)
			BetterShortcuts.removeHandler(for: shortcutName)
		}
		other.shortcut = chord
		shortcutName.shortcut = chord
		BetterShortcuts.onKeyDown(for: other) {}
		BetterShortcuts.onKeyUp(for: shortcutName) {}
		BetterShortcuts.removeHandler(for: shortcutName)
		XCTAssertTrue(BetterShortcuts.isEnabled(for: other))
		shortcutName.shortcut = nil
		XCTAssertTrue(BetterShortcuts.isEnabled(for: other))
	}

	@MainActor
	func testCancellingLastStreamReleasesChord() async {
		shortcutName.shortcut = .init(.j, modifiers: [.control, .option, .command, .shift])
		let stream = BetterShortcuts.events(for: shortcutName)
		await withCheckedContinuation { c in DispatchQueue.main.async { c.resume() } }
		XCTAssertTrue(BetterShortcuts.isEnabled(for: shortcutName))
		let listener = Task { for await _ in stream {} }
		listener.cancel()
		await listener.value
		await withCheckedContinuation { c in DispatchQueue.main.async { c.resume() } }
		XCTAssertFalse(BetterShortcuts.isEnabled(for: shortcutName))
	}

	private var rawName = ""
	private var shortcutName = BetterShortcuts.Name("placeholder")

	override func setUp() {
		super.setUp()
		rawName = "test_\(UUID().uuidString)"
		shortcutName = BetterShortcuts.Name(rawName)
	}

	override func tearDown() {
		// Clears the stored value and unregisters (a no-op here since nothing was
		// registered), leaving no global state behind for the next test.
		BetterShortcuts.reset(shortcutName)
		super.tearDown()
	}

	func testSetShortcutForHandlerlessNamePersistsButDoesNotRegister() {
		let shortcut = BetterShortcuts.Shortcut(.w, modifiers: [.command])
		BetterShortcuts.setShortcut(shortcut, for: shortcutName)

		// The value is persisted and resolves back...
		XCTAssertEqual(BetterShortcuts.getShortcut(for: shortcutName), shortcut)
		// ...but with no handler the chord is NOT registered globally.
		XCTAssertFalse(BetterShortcuts.isEnabled(for: shortcutName))
	}

	func testRebindingHandlerlessNameNeverRegisters() {
		// Mirrors the reported repro: ⌘W → ⌘S → ⌘W. No step may register.
		let w = BetterShortcuts.Shortcut(.w, modifiers: [.command])
		let s = BetterShortcuts.Shortcut(.s, modifiers: [.command])

		BetterShortcuts.setShortcut(w, for: shortcutName)
		XCTAssertFalse(BetterShortcuts.isEnabled(for: shortcutName))

		BetterShortcuts.setShortcut(s, for: shortcutName)
		XCTAssertFalse(BetterShortcuts.isEnabled(for: shortcutName))

		BetterShortcuts.setShortcut(w, for: shortcutName)
		XCTAssertEqual(BetterShortcuts.getShortcut(for: shortcutName), w)
		XCTAssertFalse(BetterShortcuts.isEnabled(for: shortcutName))
	}
}
