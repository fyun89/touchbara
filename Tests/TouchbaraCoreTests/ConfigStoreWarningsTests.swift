import Foundation
import Testing

@testable import TouchbaraCore

/// A file with warnings loads as a usable file, is never rewritten by loading, and keeps its kept
/// keys through a save.
@Suite("Config file store: a file with warnings loads, is left alone and keeps its kept keys")
struct ConfigStoreWarningsTests {
    /// Input: a file with a bad height and a bad classic colour. Expected: it loads with the
    /// defaults for those two values, one warning for each, and its bytes on disk are unchanged.
    /// Why: a bad value is never a reason to overwrite the file.
    @Test("a file with bad values loads with the defaults, one warning each, and is left as it was")
    func badValuesLoadWithWarningsAndNoRewrite() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            let text = #"{"version":2,"bar":{"height":"tall"},"appearance":{"classic":{"color":"1E90FF"}}}"#
            try Data(text.utf8).write(to: file)
            let before = try Data(contentsOf: file)
            let result = ConfigStore(fileURL: file).load()
            guard case .loadedWithWarnings(let parsed) = result else {
                Issue.record("expected a usable file with warnings, got \(result)")
                return
            }
            #expect(parsed.config == ConfigDocument.defaults)
            let fields = WarningFixtures.sortedFields(parsed.warnings)
            #expect(fields == ["appearance.classic.color", "bar.height"])
            #expect(try Data(contentsOf: file) == before)
        }
    }

    /// Input: the same file loaded twice. Expected: each load gives a file with warnings, the same
    /// result both times, and the file is still the same bytes. Why: loading never rewrites a file,
    /// so the warnings come from the file as it is.
    @Test("loading a file with warnings twice gives the same result and never rewrites the file")
    func loadingTwiceChangesNothing() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Data(#"{"version":2,"bar":{"height":"tall"}}"#.utf8).write(to: file)
            let before = try Data(contentsOf: file)
            let store = ConfigStore(fileURL: file)
            let first = store.load()
            guard case .loadedWithWarnings = first else {
                Issue.record("expected a usable file with warnings, got \(first)")
                return
            }
            #expect(store.load() == first)
            #expect(try Data(contentsOf: file) == before)
        }
    }

    /// Input: a file with an unknown top-level key and a bad height, loaded, then saved from what
    /// was loaded. Expected: the saved file has the valid height and the kept key, and no bad
    /// value, and it loads again with the same document, naming only the kept key. Why: a save
    /// writes valid values and keeps the kept keys.
    @Test("a warned file saved after loading writes valid values and keeps the kept keys")
    func savedWarnedFileKeepsKeysAndDropsBadValues() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            try Data(#"{"version":2,"note":"hello","bar":{"height":"tall"}}"#.utf8).write(to: file)
            let store = ConfigStore(fileURL: file)
            guard case .loadedWithWarnings(let parsed) = store.load() else {
                Issue.record("expected a usable file with warnings")
                return
            }
            #expect(parsed.config.kept.topLevel == ["note": .string("hello")])
            try store.save(parsed.config)
            let saved = try String(contentsOf: file, encoding: .utf8)
            #expect(!saved.contains("tall"))
            #expect(saved.contains("\"note\""))
            guard case .loadedWithWarnings(let reloaded) = store.load() else {
                Issue.record("expected the saved file to load, with its kept key named")
                return
            }
            #expect(reloaded.config == parsed.config)
            #expect(WarningFixtures.sortedFields(reloaded.warnings) == ["note"])
        }
    }

    /// Input: a file with an unknown item type, which is a structural error, and also a bad height,
    /// which could only warn. Expected: the load is unusable and the bytes on disk are unchanged.
    /// Why: a file that cannot be used is never overwritten by a load, even when it also holds a
    /// value that would only warn on its own.
    @Test("an unusable file that also has a bad value is left byte for byte when it is loaded")
    func unusableFileIsNotRewritten() throws {
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            let item = #"{"type":"gizmo","id":"x"}"#
            let group = #"{"id":"coding","name":"Coding","items":[\#(item)]}"#
            let text = #"{"version":2,"bar":{"height":"tall"},"groups":[\#(group)]}"#
            try Data(text.utf8).write(to: file)
            let before = try Data(contentsOf: file)
            guard case .invalid = ConfigStore(fileURL: file).load() else {
                Issue.record("expected an unusable file")
                return
            }
            #expect(try Data(contentsOf: file) == before)
        }
    }
}
