//
//  BookingCacheTests.swift
//  MobileTest
//
//  Created by stone on 2026/1/24.
//

import XCTest
@testable import MobileTest

// MARK: BookingCacheTests

@MainActor
final class BookingCacheTests: XCTestCase {

    var sut: BookingCacheImpl!
    var testCacheFolderURL: URL!

    override func setUp() {
        super.setUp()

        let fileManager = FileManager.default
        let tempDirectory = fileManager.temporaryDirectory
        testCacheFolderURL = tempDirectory.appendingPathComponent("TestBookingCache_\(UUID().uuidString)")

        try? fileManager.createDirectory(at: testCacheFolderURL, withIntermediateDirectories: true)

        sut = try? BookingCacheImpl()
    }

    override func tearDown() {
        Task {
            try? await sut.clearAllCacheBookings()
        }

        try? FileManager.default.removeItem(at: testCacheFolderURL)

        sut = nil
        testCacheFolderURL = nil
        super.tearDown()
    }

    func createMockBooking(id: String = "test123", reference: String = "REF001", token: String = "TOKEN001") -> Booking {
        return Booking(
            shipReference: reference,
            shipToken: token,
            canIssueTicketChecking: false,
            expiryTime: "1722409261",
            duration: 2430,
            segments: []
        )
    }

    func testLoadCacheInfo_WhenNoCache_ReturnsNil() throws {
        let cacheInfo = try sut.loadCacheInfo()

        XCTAssertNil(cacheInfo)
    }

    func testLoadBooking_WhenNoCache_ReturnsNil() throws {
        let booking = try sut.loadBooking(by: "nonexistent")

        XCTAssertNil(booking)
    }

    func testSaveAndLoadSingleBooking_Success() async throws {
        let booking = createMockBooking()
        let expiryTime = Date.now.addingTimeInterval(3600)

        try await sut.saveBookings(with: [booking], expiryTime: expiryTime)

        let loadedBooking = try sut.loadBooking(by: booking.bookingID)
        XCTAssertNotNil(loadedBooking)
        XCTAssertEqual(loadedBooking?.shipReference, booking.shipReference)
        XCTAssertEqual(loadedBooking?.shipToken, booking.shipToken)
    }

    func testSaveAndLoadMultipleBookings_Success() async throws {
        let booking1 = createMockBooking(reference: "REF001", token: "TOKEN001")
        let booking2 = createMockBooking(reference: "REF002", token: "TOKEN002")
        let booking3 = createMockBooking(reference: "REF003", token: "TOKEN003")
        let bookings = [booking1, booking2, booking3]
        let expiryTime = Date.now.addingTimeInterval(3600)

        try await sut.saveBookings(with: bookings, expiryTime: expiryTime)

        let bookingIDs = bookings.map { $0.bookingID }
        let result = sut.loadBookings(by: bookingIDs)

        XCTAssertEqual(result.bookings.count, 3)
        XCTAssertTrue(result.failures.isEmpty)
    }

    func testSaveBookings_UpdatesCacheInfo() async throws {
        let booking = createMockBooking()
        let expiryTime = Date.now.addingTimeInterval(3600)

        try await sut.saveBookings(with: [booking], expiryTime: expiryTime)

        let cacheInfo = try sut.loadCacheInfo()
        XCTAssertNotNil(cacheInfo)
        XCTAssertEqual(cacheInfo?.bookingIDs.count, 1)
        XCTAssertTrue(cacheInfo?.bookingIDs.contains(booking.bookingID) ?? false)
        XCTAssertEqual(cacheInfo?.expiryTime.timeIntervalSince1970 ?? 0.0, expiryTime.timeIntervalSince1970, accuracy: 1.0)
    }

    func testCacheInfo_NotExpired_WhenWithinTTL() async throws {
        let booking = createMockBooking()
        let expiryTime = Date.now.addingTimeInterval(3600)
        try await sut.saveBookings(with: [booking], expiryTime: expiryTime)

        let cacheInfo = try sut.loadCacheInfo()

        XCTAssertNotNil(cacheInfo)
        let isExpired = Date.now > cacheInfo!.expiryTime
        XCTAssertFalse(isExpired)
    }

    func testCacheInfo_Expired_WhenBeyondTTL() async throws {
        let booking = createMockBooking()
        let expiryTime = Date.now.addingTimeInterval(-3600)
        try await sut.saveBookings(with: [booking], expiryTime: expiryTime)

        let cacheInfo = try sut.loadCacheInfo()

        XCTAssertNotNil(cacheInfo)
        let isExpired = Date.now > cacheInfo!.expiryTime
        XCTAssertTrue(isExpired)
    }

    func testCacheInfo_SavedAtTimestamp_IsRecorded() async throws {
        let beforeSave = Date.now
        let booking = createMockBooking()
        let expiryTime = Date.now.addingTimeInterval(3600)

        try await sut.saveBookings(with: [booking], expiryTime: expiryTime)
        let afterSave = Date.now

        let cacheInfo = try sut.loadCacheInfo()
        XCTAssertNotNil(cacheInfo)
        XCTAssertGreaterThanOrEqual(cacheInfo!.savedAt, beforeSave)
        XCTAssertLessThanOrEqual(cacheInfo!.savedAt, afterSave)
    }

    func testRemoveCacheBookings_Success() async throws {
        let booking1 = createMockBooking(reference: "REF001", token: "TOKEN001")
        let booking2 = createMockBooking(reference: "REF002", token: "TOKEN002")
        let expiryTime = Date.now.addingTimeInterval(3600)
        try await sut.saveBookings(with: [booking1, booking2], expiryTime: expiryTime)

        try sut.removeCacheBookings(by: [booking1.bookingID])

        let cacheInfo = try sut.loadCacheInfo()
        XCTAssertEqual(cacheInfo?.bookingIDs.count, 1)
        XCTAssertFalse(cacheInfo?.bookingIDs.contains(booking1.bookingID) ?? true)
        XCTAssertTrue(cacheInfo?.bookingIDs.contains(booking2.bookingID) ?? false)

        let deletedBooking = try sut.loadBooking(by: booking1.bookingID)
        XCTAssertNil(deletedBooking)

        let remainingBooking = try sut.loadBooking(by: booking2.bookingID)
        XCTAssertNotNil(remainingBooking)
    }

    func testClearAllCacheBookings_Success() async throws {
        let booking1 = createMockBooking(reference: "REF001", token: "TOKEN001")
        let booking2 = createMockBooking(reference: "REF002", token: "TOKEN002")
        let expiryTime = Date.now.addingTimeInterval(3600)
        try await sut.saveBookings(with: [booking1, booking2], expiryTime: expiryTime)

        try await sut.clearAllCacheBookings()

        let cacheInfo = try sut.loadCacheInfo()
        XCTAssertNotNil(cacheInfo)
        XCTAssertTrue(cacheInfo?.bookingIDs.isEmpty ?? false)
    }

    func testLoadBookings_WithInvalidIDs_ReturnsPartialResults() async throws {
        let validBooking = createMockBooking(reference: "VALID", token: "TOKEN")
        let expiryTime = Date.now.addingTimeInterval(3600)
        try await sut.saveBookings(with: [validBooking], expiryTime: expiryTime)

        let idsToLoad = [validBooking.bookingID, "invalid_id_1", "invalid_id_2"]
        let result = sut.loadBookings(by: idsToLoad)

        XCTAssertEqual(result.bookings.count, 1)
        XCTAssertEqual(result.failures.count, 2)
        XCTAssertEqual(result.bookings.first?.bookingID, validBooking.bookingID)
    }

    func testSaveBookings_WithEmptyArray_DoesNothing() async throws {
        let emptyBookings: [Booking] = []
        let expiryTime = Date.now.addingTimeInterval(3600)

        try await sut.saveBookings(with: emptyBookings, expiryTime: expiryTime)

        let cacheInfo = try sut.loadCacheInfo()
        XCTAssertNil(cacheInfo)
    }

    func testRemoveCacheBookings_WithEmptyArray_DoesNothing() throws {
        let emptyIDs: [String] = []

        XCTAssertNoThrow(try sut.removeCacheBookings(by: emptyIDs))
    }

    func testConcurrentSaveAndLoad_Success() async throws {
        let bookings = (0..<10).map { index in
            createMockBooking(reference: "REF\(index)", token: "TOKEN\(index)")
        }
        let expiryTime = Date.now.addingTimeInterval(3600)

        try await sut.saveBookings(with: bookings, expiryTime: expiryTime)

        await withTaskGroup(of: Booking?.self) { group in
            for booking in bookings {
                group.addTask {
                    try? await self.sut.loadBooking(by: booking.bookingID)
                }
            }

            var loadedCount = 0
            for await result in group {
                if result != nil {
                    loadedCount += 1
                }
            }

            XCTAssertEqual(loadedCount, 10)
        }
    }

    func testSaveBookings_OverwritesExistingCache() async throws {
        let booking1 = createMockBooking(reference: "REF001", token: "TOKEN001")
        let expiryTime1 = Date.now.addingTimeInterval(3600)
        try await sut.saveBookings(with: [booking1], expiryTime: expiryTime1)

        let booking2 = createMockBooking(reference: "REF002", token: "TOKEN002")
        let expiryTime2 = Date.now.addingTimeInterval(7200)
        try await sut.saveBookings(with: [booking2], expiryTime: expiryTime2)

        let cacheInfo = try sut.loadCacheInfo()
        XCTAssertNotNil(cacheInfo)
        XCTAssertEqual(cacheInfo?.bookingIDs.count, 2)
        XCTAssertEqual(cacheInfo?.expiryTime.timeIntervalSince1970 ?? 0.0, expiryTime2.timeIntervalSince1970, accuracy: 1.0)
    }

    func testLoadBookings_WithEmptyArray_ReturnsEmptyResult() {
        let result = sut.loadBookings(by: [])

        XCTAssertTrue(result.bookings.isEmpty)
        XCTAssertTrue(result.failures.isEmpty)
    }

    func testCacheInfo_PreservesExpiryTime_AcrossMultipleSaves() async throws {
        let booking1 = createMockBooking(reference: "REF001", token: "TOKEN001")
        let originalExpiryTime = Date.now.addingTimeInterval(3600)
        try await sut.saveBookings(with: [booking1], expiryTime: originalExpiryTime)

        let booking2 = createMockBooking(reference: "REF002", token: "TOKEN002")
        let newExpiryTime = Date.now.addingTimeInterval(7200)
        try await sut.saveBookings(with: [booking2], expiryTime: newExpiryTime)

        let cacheInfo = try sut.loadCacheInfo()
        XCTAssertNotNil(cacheInfo)
        XCTAssertEqual(cacheInfo?.expiryTime.timeIntervalSince1970 ?? 0.0, newExpiryTime.timeIntervalSince1970, accuracy: 1.0)
    }
}
