//
//  MockBookingService.swift
//  MobileTest
//
//  Created by stone on 2026/1/24.
//


import Foundation
@testable import MobileTest

// MARK: - MockBookingService

final class MockBookingService: BookingServiceProtocol {

    var bookingsToReturn: [Booking] = []

    var shouldThrowError: Error?

    var fetchDelay: TimeInterval = 0

    var shouldThrowOnSpecificCall = false
    var throwOnCallNumber = 1

    private(set) var fetchCallCount = 0
    private(set) var fetchCallTimestamps: [Date] = []

    func setupSuccess(with bookings: [Booking]) {
        bookingsToReturn = bookings
        shouldThrowError = nil
    }

    func setupFailure(with error: BookingServiceError) {
        shouldThrowError = error
        bookingsToReturn = []
    }

    func setupFileNotFound() {
        setupFailure(with: .fileNotFound)
    }

    func setupInvalidData() {
        setupFailure(with: .invalidData)
    }

    func reset() {
        bookingsToReturn = []
        shouldThrowError = nil
        fetchDelay = 0
        shouldThrowOnSpecificCall = false
        throwOnCallNumber = 1
        fetchCallCount = 0
        fetchCallTimestamps = []
    }

    func fetchBooking() async throws -> [Booking] {
        fetchCallCount += 1
        fetchCallTimestamps.append(Date())

        if fetchDelay > 0 {
            try await Task.sleep(nanoseconds: UInt64(fetchDelay * 1_000_000_000))
        }

        if shouldThrowOnSpecificCall && fetchCallCount == throwOnCallNumber {
            throw shouldThrowError ?? BookingServiceError.invalidData
        }

        if let error = shouldThrowError {
            throw error
        }

        return bookingsToReturn
    }
}


extension MockBookingService {

    static func withSingleBooking(_ booking: Booking) -> MockBookingService {
        let mock = MockBookingService()
        mock.bookingsToReturn = [booking]
        return mock
    }

    static func alwaysFailing(with error: BookingServiceError = .fileNotFound) -> MockBookingService {
        let mock = MockBookingService()
        mock.shouldThrowError = error
        return mock
    }

    static func withDelay(_ seconds: TimeInterval, returning bookings: [Booking] = []) -> MockBookingService {
        let mock = MockBookingService()
        mock.fetchDelay = seconds
        mock.bookingsToReturn = bookings
        return mock
    }
}
