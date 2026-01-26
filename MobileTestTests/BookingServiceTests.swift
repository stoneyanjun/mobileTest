//
//  BookingServiceTests.swift
//  MobileTest
//
//  Created by stone on 2026/1/24.
//


import XCTest
@testable import MobileTest

// MARK: BookingServiceTests

@MainActor
final class BookingServiceTests: XCTestCase {

    var sut: BookingServiceImpl!

    override func setUp() {
        super.setUp()
        sut = BookingServiceImpl()
    }

    override func tearDown() {
        sut = nil
        super.tearDown()
    }

    func testFetchBooking_WithValidJSON_ReturnsBookings() async throws {
        let bookings = try await sut.fetchBooking()

        XCTAssertFalse(bookings.isEmpty)
        XCTAssertEqual(bookings.count, 1)

        let booking = bookings.first
        XCTAssertNotNil(booking)
        XCTAssertEqual(booking?.shipReference, "ABCDEF")
        XCTAssertEqual(booking?.shipToken, "AAAABBBCCCCDDD")
        XCTAssertEqual(booking?.canIssueTicketChecking, false)
        XCTAssertEqual(booking?.expiryTime, "1722409261")
        XCTAssertEqual(booking?.duration, 2430)
    }

    func testFetchBooking_ValidJSON_ContainsSegments() async throws {
        let bookings = try await sut.fetchBooking()

        let booking = bookings.first
        XCTAssertNotNil(booking)
        XCTAssertEqual(booking?.segments.count, 2)

        let firstSegment = booking?.segments.first
        XCTAssertEqual(firstSegment?.id, 1)
        XCTAssertEqual(firstSegment?.originAndDestinationPair.originCity, "AAA City")
        XCTAssertEqual(firstSegment?.originAndDestinationPair.destinationCity, "BBB City")
    }

    func testFetchBooking_ValidJSON_ContainsLocations() async throws {
        let bookings = try await sut.fetchBooking()

        let booking = bookings.first
        let firstSegment = booking?.segments.first
        let origin = firstSegment?.originAndDestinationPair.origin
        let destination = firstSegment?.originAndDestinationPair.destination

        XCTAssertEqual(origin?.code, "AAA")
        XCTAssertEqual(origin?.displayName, "AAA DisplayName")
        XCTAssertEqual(origin?.url, "www.ship.com")

        XCTAssertEqual(destination?.code, "BBB")
        XCTAssertEqual(destination?.displayName, "BBB DisplayName")
        XCTAssertEqual(destination?.url, "www.ship.com")
    }

    func testFetchBooking_MultipleSegments_AreOrdered() async throws {
        let bookings = try await sut.fetchBooking()

        let booking = bookings.first
        XCTAssertEqual(booking?.segments.count, 2)

        let firstSegment = booking?.segments[0]
        let secondSegment = booking?.segments[1]

        XCTAssertEqual(firstSegment?.id, 1)
        XCTAssertEqual(secondSegment?.id, 2)

        XCTAssertEqual(firstSegment?.originAndDestinationPair.origin.code, "AAA")
        XCTAssertEqual(firstSegment?.originAndDestinationPair.destination.code, "BBB")

        XCTAssertEqual(secondSegment?.originAndDestinationPair.origin.code, "BBB")
        XCTAssertEqual(secondSegment?.originAndDestinationPair.destination.code, "CCC")
    }

    func testFetchBooking_WithMissingFile_ThrowsFileNotFoundError() async {
        let mockService = MockBookingServiceWithMissingFile()

        do {
            _ = try await mockService.fetchBooking()
            XCTFail("Should throw fileNotFound error")
        } catch let error as BookingServiceError {
            XCTAssertEqual(error, BookingServiceError.fileNotFound)
            XCTAssertEqual(error.localizedDescription, "Mock JSON file not found.")
        } catch {
            XCTFail("Should throw BookingServiceError, got \(error)")
        }
    }

    func testFetchBooking_WithInvalidJSON_ThrowsInvalidDataError() async {
        let mockService = MockBookingServiceWithInvalidJSON()

        do {
            _ = try await mockService.fetchBooking()
            XCTFail("Should throw invalidData error")
        } catch let error as BookingServiceError {
            XCTAssertEqual(error, BookingServiceError.invalidData)
            XCTAssertEqual(error.localizedDescription, "Invalid JSON data.")
        } catch {
            XCTFail("Should throw BookingServiceError, got \(error)")
        }
    }

    func testFetchBooking_BookingID_IsGenerated() async throws {
        let bookings = try await sut.fetchBooking()

        let booking = bookings.first
        XCTAssertNotNil(booking)
        XCTAssertFalse(booking!.bookingID.isEmpty)

        XCTAssertTrue(booking!.bookingID.count > 0)
    }

    func testFetchBooking_BookingExpiry_CanBeChecked() async throws {
        let bookings = try await sut.fetchBooking()

        let booking = bookings.first
        XCTAssertNotNil(booking)

        let isExpired = booking!.isExpired()
        XCTAssertTrue(isExpired)
    }

    func testFetchBooking_BookingFingerprint_IsGenerated() async throws {
        let bookings = try await sut.fetchBooking()

        let booking = bookings.first
        XCTAssertNotNil(booking)

        let fingerprint = booking!.fingerPrint
        XCTAssertFalse(fingerprint.isEmpty)
        XCTAssertTrue(fingerprint.contains("ABCDEF"))
        XCTAssertTrue(fingerprint.contains("AAAABBBCCCCDDD"))
        XCTAssertTrue(fingerprint.contains("1722409261"))
        XCTAssertTrue(fingerprint.contains("2430"))
    }

    func testFetchBooking_ConcurrentCalls_AllSucceed() async throws {
        await withTaskGroup(of: Result<[Booking], Error>.self) { group in
            for _ in 0..<5 {
                group.addTask {
                    do {
                        let bookings = try await self.sut.fetchBooking()
                        return .success(bookings)
                    } catch {
                        return .failure(error)
                    }
                }
            }

            var successCount = 0
            for await result in group {
                switch result {
                case .success(let bookings):
                    XCTAssertEqual(bookings.count, 1)
                    successCount += 1
                case .failure:
                    XCTFail("Concurrent fetch should not fail")
                }
            }

            XCTAssertEqual(successCount, 5)
        }
    }

    func testFetchBooking_Performance() {
        measure {
            let expectation = self.expectation(description: "Fetch booking")

            Task {
                do {
                    _ = try await sut.fetchBooking()
                    expectation.fulfill()
                } catch {
                    XCTFail("Should not fail: \(error)")
                }
            }

            wait(for: [expectation], timeout: 1.0)
        }
    }

    func testBooking_IsEncodable() async throws {
        let bookings = try await sut.fetchBooking()
        let booking = bookings.first!

        let encoder = JSONEncoder()
        let data = try encoder.encode(booking)

        XCTAssertFalse(data.isEmpty)
    }

    func testBooking_IsDecodable() async throws {
        let bookings = try await sut.fetchBooking()
        let originalBooking = bookings.first!

        let encoder = JSONEncoder()
        let data = try encoder.encode(originalBooking)

        let decoder = JSONDecoder()
        let decodedBooking = try decoder.decode(Booking.self, from: data)

        XCTAssertEqual(decodedBooking.shipReference, originalBooking.shipReference)
        XCTAssertEqual(decodedBooking.shipToken, originalBooking.shipToken)
        XCTAssertEqual(decodedBooking.expiryTime, originalBooking.expiryTime)
        XCTAssertEqual(decodedBooking.duration, originalBooking.duration)
        XCTAssertEqual(decodedBooking.segments.count, originalBooking.segments.count)
    }
}

class MockBookingServiceWithMissingFile: BookingServiceProtocol {
    func fetchBooking() async throws -> [Booking] {
        throw BookingServiceError.fileNotFound
    }
}

class MockBookingServiceWithInvalidJSON: BookingServiceProtocol {
    func fetchBooking() async throws -> [Booking] {
        throw BookingServiceError.invalidData
    }
}

class MockBookingServiceWithEmptyData: BookingServiceProtocol {
    func fetchBooking() async throws -> [Booking] {
        return []
    }
}

class MockBookingServiceWithCustomBooking: BookingServiceProtocol {
    let customBooking: Booking

    init(booking: Booking) {
        self.customBooking = booking
    }

    func fetchBooking() async throws -> [Booking] {
        return [customBooking]
    }
}
