//
//  BookingServiceProtocol.swift
//  MobileTest
//
//  Created by stone on 2026/1/21.
//

import Foundation


// MARK: BookingServiceError

enum BookingServiceError: Error {
    case fileNotFound
    case invalidData
}

// MARK: extension of BookingServiceError

extension BookingServiceError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .fileNotFound:
            return "Mock JSON file not found."
        case .invalidData:
            return "Invalid JSON data."
        }
    }
}

// MARK: BookingServiceProtocol

protocol BookingServiceProtocol {
    func fetchBooking() async throws -> [Booking]
}
