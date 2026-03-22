import Cocoa
import CoreGraphics

class HotkeyManager {
    fileprivate var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    fileprivate let handler: () -> Void

    init(handler: @escaping () -> Void) {
        self.handler = handler
    }

    /// Attempts to start the event tap. Returns true if successful, false if permission denied.
    @discardableResult
    func start() -> Bool {
        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue)

        // We need to pass `self` through the void pointer
        let selfPtr = Unmanaged.passRetained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: hotkeyCallback,
            userInfo: selfPtr
        ) else {
            return false
        }

        eventTap = tap

        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    deinit {
        stop()
    }
}

private func hotkeyCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    // Re-enable tap if it was disabled by timeout
    if type == .tapDisabledByTimeout {
        if let userInfo = userInfo {
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userInfo).takeUnretainedValue()
            if let tap = manager.eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
        }
        return Unmanaged.passUnretained(event)
    }

    guard type == .keyDown, let userInfo = userInfo else {
        return Unmanaged.passUnretained(event)
    }

    let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
    let flags = event.flags

    // Key code 21 = "4" key
    // Check for Cmd+Shift+4 (and not Ctrl or Option also held)
    let isCmd = flags.contains(.maskCommand)
    let isShift = flags.contains(.maskShift)
    let isCtrl = flags.contains(.maskControl)
    let isOpt = flags.contains(.maskAlternate)

    if keyCode == 21 && isCmd && isShift && !isCtrl && !isOpt {
        let manager = Unmanaged<HotkeyManager>.fromOpaque(userInfo).takeUnretainedValue()

        // Run on main thread asynchronously to avoid blocking the event tap
        DispatchQueue.main.async {
            manager.handler()
        }

        // Return nil to suppress the system screenshot
        return nil
    }

    return Unmanaged.passUnretained(event)
}
