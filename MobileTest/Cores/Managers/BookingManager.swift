//
//  BookingManager.swift
//  MobileTest
//
//  Created by stone on 2026/1/23.
//

import Foundation


// MARK: BookingManager

class BookingManager: BookingManagerProtocol {
    fileprivate enum Constants {
        static let expireDuration: TimeInterval = 1 * 3600
    }
    private var bookingCache: BookingCacheProtocol
    private var bookingService: BookingServiceProtocol

    init(bookingCache: BookingCacheProtocol, bookingService: BookingServiceProtocol) {
        self.bookingCache = bookingCache
        self.bookingService = bookingService
    }

    func fetchBooking(fetchPolicy: FetchPolicy) -> AsyncStream<BookingResult> {
        AsyncStream { continuation in
            let task = Task {
                switch fetchPolicy {
                case .cache:
                    let cacheResult = await fetchCacheBooking()
                    continuation.yield(cacheResult)
                    continuation.finish()
                case .refresh:
                    let refreshResult = await fetchBookingsFromRemote()
                    continuation.yield(refreshResult)
                    continuation.finish()
                case .cacheThenRefresh:
                    let cacheResult = await fetchCacheBooking()
                    continuation.yield(cacheResult)
                    let refreshResult = await fetchBookingsFromRemote()
                    continuation.yield(refreshResult)
                    continuation.finish()
                }
            }

            continuation.onTermination = { @Sendable _ in
                task.cancel()
            }
        }
    }
}

// MARK: extension of BookingManager

extension BookingManager {
    private func fetchCacheBooking() async -> BookingResult {

        do {
            guard let cacheInfo = try bookingCache.loadCacheInfo() else {
                return BookingResult(bookings: [], dataResource: .cache, error: BookingCacheError.fileNotFound)
            }

            let isExpired = Date.now > cacheInfo.expiryTime
            let dataResource: BookingResult.DataResource = isExpired ? .staleCache : .cache

            guard !cacheInfo.bookingIDs.isEmpty else {
                return BookingResult(bookings: [], dataResource: dataResource, error: nil)
            }

            let loadResults = bookingCache.loadBookings(by: cacheInfo.bookingIDs)

            let error: Error?
            if loadResults.failures.isEmpty {
                error = nil
            }
            else {
                error = BookingCacheError.partialRead(loadResults.failures)
            }

            let bookings = loadResults.bookings.sorted {
                $0.bookingID < $1.bookingID
            }

            return BookingResult(bookings: bookings,
                                 dataResource: dataResource,
                                 error: error)

        } catch {
            return BookingResult(bookings: [], dataResource: .cache, error: error)
        }

    }

    private func fetchBookingsFromRemote() async -> BookingResult {
        do {
            var bookings = try await bookingService.fetchBooking()
            bookings.sort {
                $0.bookingID < $1.bookingID
            }

            let expiryTime = Date.now + Constants.expireDuration

            do {
                try await bookingCache.saveBookings(with: bookings, expiryTime: expiryTime)

                return BookingResult(bookings: bookings,
                                     dataResource: .refresh,
                                     error: nil)
            } catch {
                return BookingResult(bookings: bookings,
                                     dataResource: .refresh,
                                     error: error)

            }
        } catch {
            return BookingResult(bookings: [],
                                 dataResource: .refresh,
                                 error: error)
        }
    }
}
