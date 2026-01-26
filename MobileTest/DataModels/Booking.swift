//
//  Booking.swift
//  MobileTest
//
//  Created by stone on 2026/1/21.
//
import Foundation


// MARK: Booking

struct Booking {
    let shipReference: String
    let shipToken: String
    let canIssueTicketChecking: Bool
    let expiryTime: String
    let duration: Int
    let segments: [Segment]
}

nonisolated extension Booking: Codable {}

// MARK: Segment

struct Segment: Codable {
    let id: Int
    let originAndDestinationPair: OriginAndDestinationPair

}


// MARK: OriginAndDestinationPair

struct OriginAndDestinationPair: Codable {
    let destination: Location
    let destinationCity: String
    let origin: Location
    let originCity: String

}


// MARK: Location

struct Location: Codable {
    let code: String
    let displayName: String
    let url: String
}
