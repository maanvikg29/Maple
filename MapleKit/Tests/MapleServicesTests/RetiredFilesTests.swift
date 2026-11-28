import Foundation
import Testing
@testable import MapleServices

@Suite("Files Apple Health and wind-down left behind")
struct RetiredFilesTests {
    @Test("Launch deletes health.json, bedside.json, their damaged copies and LocalHealth, and nothing else")
    func removes() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("LocalHealth"), withIntermediateDirectories: true)
        for name in [
            "health.json", "bedside.json", "health.damaged-1.json", "bedside.damaged-2.json",
            "LocalHealth/sleep-import.json", "collection.json", "schedule.json",
        ] {
            try Data("{}".utf8).write(to: dir.appendingPathComponent(name))
        }
        RetiredFiles.remove(in: dir)
        let left = try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
        #expect(left == ["collection.json", "schedule.json"])
    }

    @Test("With nothing to delete it does nothing and creates nothing")
    func nothing() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        RetiredFiles.remove(in: dir)
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).isEmpty)
    }
}
