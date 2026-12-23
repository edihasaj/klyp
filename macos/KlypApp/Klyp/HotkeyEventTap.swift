import Carbon.HIToolbox
@preconcurrency import CoreGraphics
import Foundation
import os

/// The keyboard event tap behind Klyp's shortcut fallback.
///
/// macOS holds every keystroke in the login session until an active tap
/// answers. The callback therefore runs on its own thread and never touches the
/// main thread: a busy or just-woken Klyp must not stall typing in other apps.
/// Matches are reported through `onMatch`, which must return immediately.
///
/// Lives as long as the process. The tap callback holds an unretained pointer.
final class HotkeyEventTap: @unchecked Sendable {
    private struct State {
        var bindings: [HotkeyBinding] = []
        var tap: CFMachPort?
        var source: CFRunLoopSource?
    }

    /// Must stay outside `install()`: a closure written there inherits the main
    /// actor, and Swift would trap when macOS calls it on the tap thread.
    nonisolated static let callback: CGEventTapCallBack = { _, type, event, userData in
        guard let userData else { return Unmanaged.passUnretained(event) }
        let owner = Unmanaged<HotkeyEventTap>.fromOpaque(userData).takeUnretainedValue()
        return owner.consumes(type: type, event: event) ? nil : Unmanaged.passUnretained(event)
    }

    private let state = OSAllocatedUnfairLock(uncheckedState: State())
    private let onMatch: @Sendable (UInt32) -> Void
    /// Only used from the main actor, by `install` and `retire`.
    private var runLoop: CFRunLoop?

    init(onMatch: @escaping @Sendable (UInt32) -> Void) {
        self.onMatch = onMatch
    }

    func setBindings(_ bindings: [HotkeyBinding]) {
        state.withLockUnchecked { $0.bindings = bindings }
    }

    /// Reuse a working tap; otherwise replace it. Explicitly invalidating the
    /// old port keeps disabled taps from piling up in the login session.
    @MainActor
    func install() {
        let (current, currentSource) = state.withLockUnchecked { ($0.tap, $0.source) }
        if let current, CFMachPortIsValid(current),
           let currentSource, CFRunLoopSourceIsValid(currentSource) {
            CGEvent.tapEnable(tap: current, enable: true)
            if CGEvent.tapIsEnabled(tap: current) { return }
        }
        retire()

        // A new tap is live at once, so its thread has to be running first.
        let loop = tapRunLoop()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(1 << CGEventType.keyDown.rawValue),
            callback: Self.callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            NSLog("[Klyp] Hotkey event-tap fallback unavailable")
            return
        }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            NSLog("[Klyp] Hotkey event-tap run-loop source unavailable")
            return
        }
        state.withLockUnchecked {
            $0.tap = tap
            $0.source = source
        }
        CFRunLoopAddSource(loop, source, .commonModes)
        CFRunLoopWakeUp(loop)
        CGEvent.tapEnable(tap: tap, enable: true)
        NSLog("[Klyp] Hotkey event-tap fallback installed")
    }

    /// Safe to call when no tap is installed.
    @MainActor
    func retire() {
        let (tap, source) = state.withLockUnchecked { state in
            defer { state.tap = nil; state.source = nil }
            return (state.tap, state.source)
        }
        // Port first: a live tap without its source would leave keys unanswered.
        if let tap { CFMachPortInvalidate(tap) }
        if let source, let runLoop {
            CFRunLoopRemoveSource(runLoop, source, .commonModes)
        }
    }

    /// Runs on the tap thread. Returns true when the event is a Klyp shortcut
    /// and must not reach other apps.
    func consumes(type: CGEventType, event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = state.withLockUnchecked({ $0.tap }) {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return false
        }
        guard type == .keyDown,
              event.getIntegerValueField(.keyboardEventAutorepeat) == 0 else { return false }
        let keyCode = UInt32(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags.intersection([.maskControl, .maskShift, .maskAlternate, .maskCommand])
        let match = state.withLockUnchecked { state in
            state.bindings.first { $0.keyCode == keyCode && $0.eventFlags == flags }
        }
        guard let match else { return false }
        onMatch(match.id)
        return true
    }

    @MainActor
    private func tapRunLoop() -> CFRunLoop {
        if let runLoop { return runLoop }
        nonisolated(unsafe) var started: CFRunLoop?
        let ready = DispatchSemaphore(value: 0)
        let thread = Thread {
            // A port keeps the run loop alive while no tap is installed.
            RunLoop.current.add(NSMachPort(), forMode: .common)
            started = CFRunLoopGetCurrent()
            ready.signal()
            while true { CFRunLoopRun() }
        }
        thread.name = "com.edihasaj.klyp.hotkey-tap"
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
        runLoop = started
        return started!
    }
}

private extension HotkeyBinding {
    var eventFlags: CGEventFlags {
        var flags: CGEventFlags = []
        if modifiers & UInt32(controlKey) != 0 { flags.insert(.maskControl) }
        if modifiers & UInt32(shiftKey) != 0 { flags.insert(.maskShift) }
        if modifiers & UInt32(optionKey) != 0 { flags.insert(.maskAlternate) }
        if modifiers & UInt32(cmdKey) != 0 { flags.insert(.maskCommand) }
        return flags
    }
}
