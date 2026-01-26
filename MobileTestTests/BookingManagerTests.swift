//
//  BookingManagerTests.swift
//  MobileTest
//
//  Created by stone on 2026/1/24.
//


import XCTest
@testable import MobileTest

// MARK: - BookingManagerTests

@MainActor
final class BookingManagerTests: XCTestCase {

    private var mockCache: MockBookingCache!
    private var mockService: MockBookingService!
    private var sut: BookingManager!

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockCache = MockBookingCache()
        mockService = MockBookingService()
        sut = BookingManager(bookingCache: mockCache, bookingService: mockService)
    }

    override func tearDownWithError() throws {
        mockCache = nil
        mockService = nil
        sut = nil
        try super.tearDownWithError()
    }

    private func makeBooking(shipReference: String = "TEST_REF",
                             shipToken: String = "TEST_TOKEN") -> Booking {
        let origin = Location(code: "AAA", displayName: "Origin", url: "www.test.com")
        let destination = Location(code: "BBB", displayName: "Destination", url: "www.test.com")
        let pair = OriginAndDestinationPair(destination: destination,
                                            destinationCity: "City B",
                                            origin: origin,
                                            originCity: "City A")
        let segment = Segment(id: 1, originAndDestinationPair: pair)

        return Booking(shipReference: shipReference,
                       shipToken: shipToken,
                       canIssueTicketChecking: false,
                       expiryTime: "1900000000",
                       duration: 120,
                       segments: [segment])
    }

    private func collectResults(from stream: AsyncStream<BookingResult>) async -> [BookingResult] {
        var results: [BookingResult] = []
        for await result in stream {
            results.append(result)
        }
        return results
    }

    func testFetchBooking_cachePolicy_withValidCache_shouldReturnCacheData() async {
        let cachedBooking = makeBooking(shipReference: "CACHED_BOOKING")
        mockCache.setupValidCache(with: [cachedBooking])

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cache))

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.dataResource, .cache)
        XCTAssertEqual(results.first?.bookings.count, 1)
        XCTAssertEqual(results.first?.bookings.first?.shipReference, "CACHED_BOOKING")
        XCTAssertNil(results.first?.error)
    }

    func testFetchBooking_cachePolicy_withExpiredCache_shouldReturnStaleCache() async {
        let expiredBooking = makeBooking(shipReference: "EXPIRED_DATA")
        mockCache.setupExpiredCache(with: [expiredBooking])

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cache))

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.dataResource, .staleCache)
        XCTAssertEqual(results.first?.bookings.first?.shipReference, "EXPIRED_DATA")
    }

    func testFetchBooking_cachePolicy_withNoCache_shouldReturnEmptyWithError() async {

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cache))

        XCTAssertEqual(results.count, 1)
        XCTAssertTrue(results.first?.bookings.isEmpty ?? false)
        XCTAssertNotNil(results.first?.error)
    }

    func testFetchBooking_cachePolicy_shouldNotCallService() async {
        mockCache.setupValidCache(with: [makeBooking()])

        _ = await collectResults(from: sut.fetchBooking(fetchPolicy: .cache))

        XCTAssertEqual(mockService.fetchCallCount, 0)
    }

    func testFetchBooking_refreshPolicy_shouldFetchFromService() async {
        let freshBooking = makeBooking(shipReference: "FRESH_DATA")
        mockService.bookingsToReturn = [freshBooking]

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .refresh))

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.dataResource, .refresh)
        XCTAssertEqual(results.first?.bookings.first?.shipReference, "FRESH_DATA")
        XCTAssertEqual(mockService.fetchCallCount, 1)
    }

    func testFetchBooking_refreshPolicy_shouldSaveToCache() async {
        let freshBooking = makeBooking(shipReference: "TO_BE_CACHED")
        mockService.bookingsToReturn = [freshBooking]

        _ = await collectResults(from: sut.fetchBooking(fetchPolicy: .refresh))

        XCTAssertEqual(mockCache.saveBookingsCallCount, 1)
        XCTAssertEqual(mockCache.lastSavedBookings?.first?.shipReference, "TO_BE_CACHED")
        XCTAssertNotNil(mockCache.lastSavedExpiryTime)
    }

    func testFetchBooking_refreshPolicy_whenServiceFails_shouldReturnError() async {
        mockService.shouldThrowError = BookingServiceError.fileNotFound

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .refresh))

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.dataResource, .refresh)
        XCTAssertTrue(results.first?.bookings.isEmpty ?? false)
        XCTAssertNotNil(results.first?.error)
    }

    func testFetchBooking_refreshPolicy_whenCacheSaveFails_shouldStillReturnData() async {
        let freshBooking = makeBooking(shipReference: "DATA_OK")
        mockService.bookingsToReturn = [freshBooking]
        mockCache.shouldThrowOnSave = BookingCacheError.writeFailed

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .refresh))

        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.bookings.first?.shipReference, "DATA_OK")
        XCTAssertNotNil(results.first?.error) // Should have cache write error
    }

    func testFetchBooking_cacheThenRefresh_shouldEmitTwoResults() async {
        let cachedBooking = makeBooking(shipReference: "CACHED")
        let freshBooking = makeBooking(shipReference: "FRESH")
        mockCache.setupValidCache(with: [cachedBooking])
        mockService.bookingsToReturn = [freshBooking]

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cacheThenRefresh))

        XCTAssertEqual(results.count, 2)

        XCTAssertEqual(results[0].dataResource, .cache)
        XCTAssertEqual(results[0].bookings.first?.shipReference, "CACHED")

        XCTAssertEqual(results[1].dataResource, .refresh)
        XCTAssertEqual(results[1].bookings.first?.shipReference, "FRESH")
    }

    func testFetchBooking_cacheThenRefresh_withExpiredCache_shouldEmitStaleThenFresh() async {
        let expiredBooking = makeBooking(shipReference: "STALE")
        let freshBooking = makeBooking(shipReference: "NEW")
        mockCache.setupExpiredCache(with: [expiredBooking])
        mockService.bookingsToReturn = [freshBooking]

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cacheThenRefresh))

        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results[0].dataResource, .staleCache)
        XCTAssertEqual(results[1].dataResource, .refresh)
    }

    func testFetchBooking_cacheThenRefresh_whenServiceFails_shouldStillReturnCacheFirst() async {
        let cachedBooking = makeBooking(shipReference: "CACHED_FALLBACK")
        mockCache.setupValidCache(with: [cachedBooking])
        mockService.shouldThrowError = BookingServiceError.invalidData

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cacheThenRefresh))

        XCTAssertEqual(results.count, 2)

        XCTAssertEqual(results[0].bookings.first?.shipReference, "CACHED_FALLBACK")
        XCTAssertNil(results[0].error)

        XCTAssertTrue(results[1].bookings.isEmpty)
        XCTAssertNotNil(results[1].error)
    }

    func testFetchBooking_cacheThenRefresh_withNoCache_shouldEmitEmptyThenFresh() async {
        // Given - no cache
        let freshBooking = makeBooking(shipReference: "FRESH_ONLY")
        mockService.bookingsToReturn = [freshBooking]

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cacheThenRefresh))

        XCTAssertEqual(results.count, 2)

        XCTAssertTrue(results[0].bookings.isEmpty)
        XCTAssertNotNil(results[0].error)

        XCTAssertEqual(results[1].bookings.first?.shipReference, "FRESH_ONLY")
    }

    func testTTL_cacheNotExpired_shouldReturnCacheDataSource() async {
        let booking = makeBooking()
        let futureExpiry = Date.now.addingTimeInterval(3600)
        mockCache.setupCache(with: [booking], savedAt: Date.now, expiryTime: futureExpiry)

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cache))

        XCTAssertEqual(results.first?.dataResource, .cache)
    }

    func testTTL_cacheJustExpired_shouldReturnStaleCacheDataSource() async {
        let booking = makeBooking()
        let pastExpiry = Date.now.addingTimeInterval(-1)
        mockCache.setupCache(with: [booking], savedAt: Date.now.addingTimeInterval(-3600), expiryTime: pastExpiry)

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cache))

        XCTAssertEqual(results.first?.dataResource, .staleCache)
    }

    func testFetchBooking_whenCacheLoadThrows_shouldReturnError() async {
        mockCache.shouldThrowOnLoadCacheInfo = BookingCacheError.readFailed

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cache))

        XCTAssertEqual(results.count, 1)
        XCTAssertTrue(results.first?.bookings.isEmpty ?? false)
        XCTAssertNotNil(results.first?.error)
    }

    func testFetchBooking_whenServiceThrows_fileNotFound_shouldReturnCorrectError() async {
        mockService.shouldThrowError = BookingServiceError.fileNotFound

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .refresh))

        let error = results.first?.error as? BookingServiceError
        XCTAssertEqual(error, .fileNotFound)
    }

    func testFetchBooking_whenServiceThrows_invalidData_shouldReturnCorrectError() async {
        mockService.shouldThrowError = BookingServiceError.invalidData

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .refresh))

        let error = results.first?.error as? BookingServiceError
        XCTAssertEqual(error, .invalidData)
    }

    func testFetchBooking_shouldReturnBookingsSortedByID() async {
        let bookingA = makeBooking(shipReference: "ZZZ", shipToken: "TOKEN_Z")
        let bookingB = makeBooking(shipReference: "AAA", shipToken: "TOKEN_A")
        let bookingC = makeBooking(shipReference: "MMM", shipToken: "TOKEN_M")
        mockService.bookingsToReturn = [bookingA, bookingB, bookingC]

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .refresh))

        let bookings = results.first?.bookings ?? []
        XCTAssertEqual(bookings.count, 3)

        for i in 0..<(bookings.count - 1) {
            XCTAssertLessThan(bookings[i].bookingID, bookings[i + 1].bookingID)
        }
    }

    func testScenario_expiredCacheAndRefreshSuccess_shouldUpdateCache() async {
        let oldBooking = makeBooking(shipReference: "OLD")
        mockCache.setupExpiredCache(with: [oldBooking])

        let newBooking = makeBooking(shipReference: "NEW")
        mockService.bookingsToReturn = [newBooking]

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cacheThenRefresh))

        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results[0].dataResource, .staleCache)
        XCTAssertEqual(results[1].dataResource, .refresh)

        XCTAssertEqual(mockCache.saveBookingsCallCount, 1)
        XCTAssertEqual(mockCache.lastSavedBookings?.first?.shipReference, "NEW")
    }

    func testScenario_expiredCacheAndRefreshFails_shouldReturnStaleDataWithError() async {
        let staleBooking = makeBooking(shipReference: "STALE_BUT_USABLE")
        mockCache.setupExpiredCache(with: [staleBooking])

        mockService.shouldThrowError = BookingServiceError.fileNotFound

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cacheThenRefresh))

        XCTAssertEqual(results.count, 2)

        XCTAssertEqual(results[0].dataResource, .staleCache)
        XCTAssertEqual(results[0].bookings.first?.shipReference, "STALE_BUT_USABLE")

        XCTAssertNotNil(results[1].error)
    }

    func testScenario_noCacheAndRefreshFails_shouldReturnOnlyError() async {
        mockService.shouldThrowError = BookingServiceError.invalidData

        let results = await collectResults(from: sut.fetchBooking(fetchPolicy: .cacheThenRefresh))

        XCTAssertEqual(results.count, 2)

        XCTAssertTrue(results[0].bookings.isEmpty)
        XCTAssertTrue(results[1].bookings.isEmpty)
        XCTAssertNotNil(results[0].error) // No cache error
        XCTAssertNotNil(results[1].error) // Service error
    }
}
