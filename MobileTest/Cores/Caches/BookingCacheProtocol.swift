//
//  BookingCacheProtocol.swift
//  MobileTest
//
//  Created by stone on 2026/1/21.
//

import Foundation


// MARK: CacheInfo

struct CacheInfo: Codable {
    var bookingIDs: [String]
    let savedAt: Date
    let expiryTime: Date
}


// MARK: LoadBookingsResult

struct LoadBookingsResult {
    let bookings: [Booking]
    let failures: [(String, Error?)]
}


// MARK: BookingCacheError

enum BookingCacheError: Error {
    case fileNotFound
    case readFailed
    case writeFailed
    case deleteFailed
    case encodeFailed
    case decodeFailed
    case invalidBookingID
    case partialRead([(String, Error?)])
    case partialWrite([(String, Error?)])
}


// MARK: extension of BookingCacheError

extension BookingCacheError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .fileNotFound:
            return "Cache file not found."
        case .readFailed:
            return "Failed to read cache data."
        case .writeFailed:
            return "Failed to write cache data."
        case .deleteFailed:
            return "Failed to delete cache data."
        case .encodeFailed:
            return "Failed to encode cache data."
        case .decodeFailed:
            return "Failed to decode cache data."
        case .invalidBookingID:
            return "Invalid booking identifier."
        case .partialRead(let failures):
            return "Partially read cache data. Failed items: \(failures.count)."
        case .partialWrite(let failures):
            return "Partially wrote cache data. Failed items: \(failures.count)."
        }
    }
}

// MARK: BookingCacheProtocol

protocol BookingCacheProtocol {
    func loadCacheInfo() throws -> CacheInfo?
    func loadBooking(by bookingID: String) throws -> Booking?
    func loadBookings(by bookingIDs: [String]) -> LoadBookingsResult
    func saveBookings(with bookings: [Booking], expiryTime: Date) async throws
    func removeCacheBookings(by bookingIDs: [String]) throws
    func clearAllCacheBookings() async throws
}
