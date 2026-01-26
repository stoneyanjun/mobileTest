//
//  BookingServiceImpl.swift
//  MobileTest
//
//  Created by stone on 2026/1/21.
//


import Foundation


// MARK: BookingServiceImpl

class BookingServiceImpl: BookingServiceProtocol {
    func fetchBooking() async throws -> [Booking] {
        guard let url = Bundle.main.url(forResource: "booking", withExtension: "json") else {
            throw BookingServiceError.fileNotFound
        }

        do {
            let data = try Data(contentsOf: url)
            let booking = try JSONDecoder().decode(Booking.self, from: data)
            return [booking]
        } catch {
            throw BookingServiceError.invalidData
        }
    }
}
