import AppKit
import TouchbaraSystem

// A second copy exits before it touches the Dock or the Touch Bar. The lock is a global, so it lives as long as the
// process does.
let instanceLock: SingleInstanceLock?
do {
    instanceLock = try SingleInstanceLock.acquire()
} catch {
    fputs("Touchbara could not check for another copy: \(error.touchbaraMessage)\n", stderr)
    exit(1)
}
guard instanceLock != nil else {
    fputs("Touchbara is already running.\n", stderr)
    exit(0)
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
