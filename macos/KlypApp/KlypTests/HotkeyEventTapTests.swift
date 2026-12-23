import Carbon.HIToolbox
import os
import XCTest
@testable import Klyp

final class HotkeyEventTapTests: XCTestCase {
    private func key(_ code: CGKeyCode, _ flags: CGEventFlags = []) throws -> CGEvent {
        let event = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true))
        event.flags = flags
        return event
    }

    private func makeTap() -> (HotkeyEventTap, OSAllocatedUnfairLock<[UInt32]>) {
        let matches = OSAllocatedUnfairLock<[UInt32]>(initialState: [])
        let tap = HotkeyEventTap { id in matches.withLock { $0.append(id) } }
        tap.setBindings([DefaultHotkey.toggle, DefaultHotkey.pasteUnstyled])
        return (tap, matches)
    }

    /// macOS withholds every keystroke until the callback returns, so it has to
    /// answer while Klyp's main thread is stuck, as it can be just after wake.
    /// Goes through the same callback that macOS calls.
    @MainActor
    func testAnswersWhileMainThreadIsBlocked() throws {
        let (tap, matches) = makeTap()
        nonisolated(unsafe) let letter = try key(CGKeyCode(kVK_ANSI_A))
        nonisolated(unsafe) let shortcut = try key(CGKeyCode(kVK_Space), .maskControl)
        let consumed = OSAllocatedUnfairLock<[Bool]>(initialState: [])
        let answered = DispatchSemaphore(value: 0)

        let thread = Thread {
            let proxy = CGEventTapProxy(bitPattern: 1)!
            let owner = Unmanaged.passUnretained(tap).toOpaque()
            let results = [
                HotkeyEventTap.callback(proxy, .keyDown, letter, owner) == nil,
                HotkeyEventTap.callback(proxy, .keyDown, shortcut, owner) == nil,
            ]
            consumed.withLock { $0 = results }
            answered.signal()
        }
        thread.qualityOfService = .userInteractive
        thread.start()

        // Blocks the main thread until the tap thread has answered.
        XCTAssertEqual(answered.wait(timeout: .now() + 2), .success)
        XCTAssertEqual(consumed.withLock { $0 }, [false, true])
        XCTAssertEqual(matches.withLock { $0 }, [DefaultHotkey.toggle.id])
    }

    func testMatchesOnlyTheExactShortcut() throws {
        let (tap, matches) = makeTap()

        XCTAssertFalse(tap.consumes(type: .keyDown, event: try key(CGKeyCode(kVK_Space))))
        XCTAssertFalse(tap.consumes(type: .keyDown, event: try key(CGKeyCode(kVK_Space), [.maskControl, .maskShift])))
        XCTAssertFalse(tap.consumes(type: .keyDown, event: try key(CGKeyCode(kVK_ANSI_V), .maskCommand)))
        XCTAssertTrue(tap.consumes(
            type: .keyDown, event: try key(CGKeyCode(kVK_ANSI_V), [.maskControl, .maskShift, .maskAlphaShift])
        ))

        let repeated = try key(CGKeyCode(kVK_Space), .maskControl)
        repeated.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
        XCTAssertFalse(tap.consumes(type: .keyDown, event: repeated))

        XCTAssertEqual(matches.withLock { $0 }, [DefaultHotkey.pasteUnstyled.id])
    }

    func testPassesEverythingThroughWithoutBindings() throws {
        let (tap, matches) = makeTap()
        tap.setBindings([])

        XCTAssertFalse(tap.consumes(type: .keyDown, event: try key(CGKeyCode(kVK_Space), .maskControl)))
        XCTAssertTrue(matches.withLock { $0 }.isEmpty)
    }
}
