//
//  Booking+Extension.swift
//  MobileTest
//
//  Created by stone on 2026/1/23.
//

import CryptoKit
import Foundation


// MARK: Booking extension

extension Booking: Equatable {
    static func == (lhs: Booking, rhs: Booking) -> Bool {
        lhs.bookingID == rhs.bookingID
    }
}

extension Booking: Hashable {
    func hash(into hasher: inout Hasher) {
            hasher.combine(bookingID)
        }
}

extension Booking {
    func isExpired() -> Bool {
        guard let timeIntervel = TimeInterval(expiryTime) else {
            return true
        }

        return Date.now.timeIntervalSince1970 > timeIntervel
    }

    nonisolated var bookingID: String {
        let input = shipReference + shipToken
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    nonisolated var fingerPrint: String {
        "\(shipReference)|\(shipToken)|\(expiryTime)|\(duration)"
    }
}
