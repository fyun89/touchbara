import Foundation

/// Where Touchbara keeps its files: `~/Library/Application Support/Touchbara`.
public enum AppSupportPaths {
    /// The folder that holds every file below. Created on first write.
    public static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Touchbara", isDirectory: true)
    }

    /// The readable config file (bar height and the item lists).
    public static var configFile: URL {
        folder.appendingPathComponent("config.json")
    }

    /// The reservation record: the Dock rect before and after Touchbara's change.
    public static var reservationFile: URL {
        folder.appendingPathComponent("reservation.json")
    }

    /// The Touch Bar status saved before the mirror started.
    public static var touchBarStatusFile: URL {
        folder.appendingPathComponent("touchbar-status.json")
    }

    /// The file that carries the single-instance lock.
    public static var lockFile: URL {
        folder.appendingPathComponent("touchbara.lock")
    }
}
