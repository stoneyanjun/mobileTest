//
//  MockBookingCache.swift
//  MobileTest
//
//  Created by stone on 2026/1/24.
//


import Foundation
@testable import MobileTest

// MARK: - MockBookingCache

final class MockBookingCache: BookingCacheProtocol {

    private var bookings: [String: Booking] = [:]
    private var cacheInfo: CacheInfo?

    var shouldThrowOnLoadCacheInfo: Error?
    var shouldThrowOnLoadBooking: Error?
    var shouldThrowOnSave: Error?
    var shouldThrowOnRemove: Error?
    var shouldThrowOnClear: Error?

    private(set) var loadCacheInfoCallCount = 0
    private(set) var loadBookingCallCount = 0
    private(set) var loadBookingsCallCount = 0
    private(set) var saveBookingsCallCount = 0
    private(set) var removeBookingsCallCount = 0
    private(set) var clearAllCallCount = 0

    private(set) var lastSavedBookings: [Booking]?
    private(set) var lastSavedExpiryTime: Date?
    private(set) var lastRemovedBookingIDs: [String]?

    func setupCache(with bookings: [Booking], savedAt: Date = Date(), expiryTime: Date) {
        for booking in bookings {
            self.bookings[booking.bookingID] = booking
        }
        self.cacheInfo = CacheInfo(
            bookingIDs: bookings.map { $0.bookingID },
            savedAt: savedAt,
            expiryTime: expiryTime
        )
    }

    func setupExpiredCache(with bookings: [Booking]) {
        let expiredTime = Date.now.addingTimeInterval(-3600) // 1 hour ago
        setupCache(with: bookings, savedAt: expiredTime.addingTimeInterval(-7200), expiryTime: expiredTime)
    }

    func setupValidCache(with bookings: [Booking]) {
        let futureTime = Date.now.addingTimeInterval(3600) // 1 hour from now
        setupCache(with: bookings, savedAt: Date.now, expiryTime: futureTime)
    }

    func reset() {
        bookings.removeAll()
        cacheInfo = nil

        shouldThrowOnLoadCacheInfo = nil
        shouldThrowOnLoadBooking = nil
        shouldThrowOnSave = nil
        shouldThrowOnRemove = nil
        shouldThrowOnClear = nil

        loadCacheInfoCallCount = 0
        loadBookingCallCount = 0
        loadBookingsCallCount = 0
        saveBookingsCallCount = 0
        removeBookingsCallCount = 0
        clearAllCallCount = 0

        lastSavedBookings = nil
        lastSavedExpiryTime = nil
        lastRemovedBookingIDs = nil
    }

    func loadCacheInfo() throws -> CacheInfo? {
        loadCacheInfoCallCount += 1

        if let error = shouldThrowOnLoadCacheInfo {
            throw error
        }

        return cacheInfo
    }

    func loadBooking(by bookingID: String) throws -> Booking? {
        loadBookingCallCount += 1

        if let error = shouldThrowOnLoadBooking {
            throw error
        }

        return bookings[bookingID]
    }

    func loadBookings(by bookingIDs: [String]) -> LoadBookingsResult {
        loadBookingsCallCount += 1

        var loadedBookings: [Booking] = []
        var failures: [(String, Error?)] = []

        for id in bookingIDs {
            if let booking = bookings[id] {
                loadedBookings.append(booking)
            } else {
                failures.append((id, BookingCacheError.fileNotFound))
            }
        }

        return LoadBookingsResult(bookings: loadedBookings, failures: failures)
    }

    func saveBookings(with bookings: [Booking], expiryTime: Date) async throws {
        saveBookingsCallCount += 1
        lastSavedBookings = bookings
        lastSavedExpiryTime = expiryTime

        if let error = shouldThrowOnSave {
            throw error
        }

        for booking in bookings {
            self.bookings[booking.bookingID] = booking
        }

        let allIDs = Array(self.bookings.keys)
        cacheInfo = CacheInfo(
            bookingIDs: allIDs,
            savedAt: Date.now,
            expiryTime: expiryTime
        )
    }

    func removeCacheBookings(by bookingIDs: [String]) throws {
        removeBookingsCallCount += 1
        lastRemovedBookingIDs = bookingIDs

        if let error = shouldThrowOnRemove {
            throw error
        }

        for id in bookingIDs {
            bookings.removeValue(forKey: id)
        }

        if var info = cacheInfo {
            info.bookingIDs.removeAll { bookingIDs.contains($0) }
            cacheInfo = info
        }
    }

    func clearAllCacheBookings() async throws {
        clearAllCallCount += 1

        if let error = shouldThrowOnClear {
            throw error
        }

        bookings.removeAll()
        cacheInfo = CacheInfo(bookingIDs: [], savedAt: Date.now, expiryTime: Date.now)
    }
}
