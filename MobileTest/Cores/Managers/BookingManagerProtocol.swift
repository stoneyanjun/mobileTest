//
//  BookingManagerProtocol.swift
//  MobileTest
//
//  Created by stone on 2026/1/23.
//

import Foundation

// MARK: BookingResult

struct BookingResult {
    let bookings: [Booking]
    let dataResource: DataResource
    let error: Error?

    enum DataResource {
        case cache
        case staleCache
        case refresh
    }
}

// MARK: FetchPolicy

enum FetchPolicy {
    case refresh
    case cache
    case cacheThenRefresh
}

// MARK: BookingManagerProtocol

protocol BookingManagerProtocol {
    func fetchBooking(fetchPolicy: FetchPolicy) -> AsyncStream<BookingResult>
}
