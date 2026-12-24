import XCTest
import SQLite
@testable import Wallpaper

final class WallpaperTests: XCTestCase {

    private var tempDBURL: URL!

    override func setUp() {
        super.setUp()
        tempDBURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("wallpaper_test_desktoppicture.db")
        try? FileManager.default.removeItem(at: tempDBURL)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDBURL)
        tempDBURL = nil
        super.tearDown()
    }

    /// Creates a `desktoppicture.db` with one row per screen, keyed by display ID.
    private func makeDatabase(rows: [(image: String, display: Int64)]) throws {
        let db = try Connection(tempDBURL.path)
        let table = Table("data")
        let value = Expression<String>("value")
        let display = Expression<Int64>("display")
        try db.run(table.create { t in
            t.column(value)
            t.column(display)
        })
        for row in rows {
            try db.run(table.insert(value <- row.image, display <- row.display))
        }
    }

    func testGetFromDirectoryReturnsPerScreenWallpaper() throws {
        // Screen A (display 100) -> screen1.jpg, Screen B (display 200) -> screen2.jpg.
        try makeDatabase(rows: [
            (image: "screen1.jpg", display: 100),
            (image: "screen2.jpg", display: 200),
        ])

        let directory = URL(fileURLWithPath: "/Pictures/Wallpapers", isDirectory: true)

        let screenA = try Wallpaper.getFromDirectory(directory, for: 100, databaseURL: tempDBURL)
        XCTAssertEqual(screenA.path, "/Pictures/Wallpapers/screen1.jpg")

        let screenB = try Wallpaper.getFromDirectory(directory, for: 200, databaseURL: tempDBURL)
        XCTAssertEqual(screenB.path, "/Pictures/Wallpapers/screen2.jpg")

        // Without the per-screen fix, both screens would resolve to the same (latest) row.
        XCTAssertNotEqual(screenA.path, screenB.path)
    }

    func testGetFromDirectoryFallsBackToDirectoryWhenNoRowMatches() throws {
        try makeDatabase(rows: [(image: "screen1.jpg", display: 100)])

        let directory = URL(fileURLWithPath: "/Pictures/Wallpapers", isDirectory: true)

        // display 999 has no row, so the directory itself is returned.
        let result = try Wallpaper.getFromDirectory(directory, for: 999, databaseURL: tempDBURL)
        XCTAssertEqual(result.path, "/Pictures/Wallpapers")
    }

    func testGetFromDirectoryPicksLatestRowWhenMultipleRowsShareDisplay() throws {
        try makeDatabase(rows: [
            (image: "screen1_old.jpg", display: 100),
            (image: "screen1_new.jpg", display: 100),
        ])

        let directory = URL(fileURLWithPath: "/Pictures/Wallpapers", isDirectory: true)

        let result = try Wallpaper.getFromDirectory(directory, for: 100, databaseURL: tempDBURL)
        XCTAssertEqual(result.path, "/Pictures/Wallpapers/screen1_new.jpg")
    }

    func testGetFromDirectoryFallsBackToDirectoryOnMissingDatabase() throws {
        // No database file at all -> should fall back to the directory, not crash.
        try? FileManager.default.removeItem(at: tempDBURL)

        let directory = URL(fileURLWithPath: "/Pictures/Wallpapers", isDirectory: true)
        let result = try Wallpaper.getFromDirectory(directory, for: 100, databaseURL: tempDBURL)
        XCTAssertEqual(result.path, "/Pictures/Wallpapers")
    }

    func testGetFromDirectoryFallsBackToDirectoryOnEmptyDatabase() throws {
        try makeDatabase(rows: [])

        let directory = URL(fileURLWithPath: "/Pictures/Wallpapers", isDirectory: true)
        let result = try Wallpaper.getFromDirectory(directory, for: 100, databaseURL: tempDBURL)
        XCTAssertEqual(result.path, "/Pictures/Wallpapers")
    }
}
