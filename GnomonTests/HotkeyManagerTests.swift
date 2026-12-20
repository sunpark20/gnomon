//
//  HotkeyManagerTests.swift
//  GnomonTests
//

import AppKit
import Carbon.HIToolbox
import XCTest
@testable import Gnomon

@MainActor
final class HotkeyManagerTests: XCTestCase {
    private func makeEvent(keyCode: Int, modifiers: NSEvent.ModifierFlags) -> NSEvent? {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: UInt16(keyCode)
        )
    }

    private let required: NSEvent.ModifierFlags = [.control, .option, .command]

    override func setUp() {
        super.setUp()
        HotkeyBindingStore.reset()
    }

    func testDefaultBrightnessMapping() throws {
        let manager = HotkeyManager()
        let up = try XCTUnwrap(makeEvent(keyCode: kVK_ANSI_0, modifiers: required))
        XCTAssertEqual(manager.mapAction(from: up), .brightnessUp)
        let down = try XCTUnwrap(makeEvent(keyCode: kVK_ANSI_Minus, modifiers: required))
        XCTAssertEqual(manager.mapAction(from: down), .brightnessDown)
    }

    func testDefaultContrastMapping() throws {
        let manager = HotkeyManager()
        let up = try XCTUnwrap(makeEvent(keyCode: kVK_ANSI_RightBracket, modifiers: required))
        XCTAssertEqual(manager.mapAction(from: up), .contrastUp)
        let down = try XCTUnwrap(makeEvent(keyCode: kVK_ANSI_LeftBracket, modifiers: required))
        XCTAssertEqual(manager.mapAction(from: down), .contrastDown)
    }

    func testDefaultTogglesMapping() throws {
        let manager = HotkeyManager()
        let auto = try XCTUnwrap(makeEvent(keyCode: kVK_ANSI_A, modifiers: required))
        XCTAssertEqual(manager.mapAction(from: auto), .toggleAuto)
        let window = try XCTUnwrap(makeEvent(keyCode: kVK_ANSI_P, modifiers: required))
        XCTAssertEqual(manager.mapAction(from: window), .toggleWindow)
    }

    func testSavedBindingsSurviveUntilReset() {
        let custom = KeyBinding(modifiers: required, keyCode: UInt16(kVK_ANSI_Equal))
        HotkeyBindingStore.save([.brightnessUp: custom, .toggleWindow: .disabled])
        let saved = HotkeyBindingStore.load()
        XCTAssertEqual(saved[.brightnessUp], custom)
        XCTAssertEqual(saved[.toggleWindow], .disabled)

        HotkeyBindingStore.reset()
        let defaults = HotkeyBindingStore.load()
        XCTAssertEqual(defaults[.brightnessUp]?.humanReadable, "⌃ ⌥ ⌘ 0")
        XCTAssertEqual(defaults[.toggleWindow]?.humanReadable, "⌃ ⌥ ⌘ P")
    }

    func testMissingModifiersAreIgnored() throws {
        let manager = HotkeyManager()
        let event = try XCTUnwrap(makeEvent(keyCode: kVK_ANSI_0, modifiers: [.control, .command]))
        XCTAssertNil(manager.mapAction(from: event))
    }

    func testUnmappedKeyReturnsNil() throws {
        let manager = HotkeyManager()
        let event = try XCTUnwrap(makeEvent(keyCode: kVK_ANSI_X, modifiers: required))
        XCTAssertNil(manager.mapAction(from: event))
    }

    func testCustomBindingOverridesDefault() throws {
        let manager = HotkeyManager()
        let newBinding = KeyBinding(modifiers: required, keyCode: UInt16(kVK_ANSI_X))
        manager.setBinding(newBinding, for: .brightnessUp)

        let event = try XCTUnwrap(makeEvent(keyCode: kVK_ANSI_X, modifiers: required))
        XCTAssertEqual(manager.mapAction(from: event), .brightnessUp)

        // Old default for brightnessUp (=) should no longer trigger it.
        let oldDefault = try XCTUnwrap(makeEvent(keyCode: kVK_ANSI_0, modifiers: required))
        XCTAssertNotEqual(manager.mapAction(from: oldDefault), .brightnessUp)
    }

    func testBindingChangesObservedOnlyWhileStarted() {
        let manager = HotkeyManager()
        defer {
            manager.stop()
            HotkeyBindingStore.reset()
        }
        let binding = KeyBinding(modifiers: required, keyCode: UInt16(kVK_ANSI_X))
        manager.start()
        manager.start()
        HotkeyBindingStore.save([.brightnessUp: binding])
        NotificationCenter.default.post(name: .gnomonHotkeysChanged, object: nil)
        XCTAssertEqual(manager.bindings[.brightnessUp], binding)

        manager.stop()
        HotkeyBindingStore.reset()
        NotificationCenter.default.post(name: .gnomonHotkeysChanged, object: nil)
        XCTAssertEqual(manager.bindings[.brightnessUp], binding)

        manager.start()
        XCTAssertEqual(manager.bindings[.brightnessUp], KeyBinding.defaults[.brightnessUp])
    }

    func testHumanReadableFormat() {
        let binding = KeyBinding(modifiers: [.control, .option, .command], keyCode: UInt16(kVK_ANSI_Equal))
        XCTAssertEqual(binding.humanReadable, "⌃ ⌥ ⌘ =")
    }
}
