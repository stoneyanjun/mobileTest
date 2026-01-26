//
//  BookingCacheImpl.swift
//  MobileTest
//
//  Created by stone on 2026/1/21.
//

import Foundation

// MARK: BookingCacheImpl

class BookingCacheImpl:  BookingCacheProtocol {

    nonisolated private enum Constants {
        static let indexFileName = "index"
        static let bookingCacheFolderName = "Booking"
        static let jsonFileExtension = "json"
    }

    private let fileManager: FileManager
    private let cacheFolderURL: URL

    init(fileManager: FileManager = FileManager.default) throws {
        self.fileManager = fileManager

        let cachesURL = try fileManager.url(for: .cachesDirectory,
                                            in: .userDomainMask,
                                            appropriateFor: nil,
                                            create: true)
        cacheFolderURL = cachesURL.appendingPathComponent(Constants.bookingCacheFolderName,
                                                          isDirectory: true)
        if !fileManager.fileExists(atPath: cacheFolderURL.path) {
            try fileManager.createDirectory(at: cacheFolderURL, withIntermediateDirectories: true)
        }
    }

    func loadCacheInfo() throws -> CacheInfo? {
        let cacheInfo: CacheInfo?

        do {
            cacheInfo = try loadData(fileName: Constants.indexFileName)
        } catch BookingCacheError.fileNotFound {
            cacheInfo = nil
        } catch {
            throw error
        }

        return cacheInfo
    }

    func loadBooking(by bookingID: String) throws -> Booking? {
        let booking: Booking?

        do {
            booking = try loadData(fileName: bookingID)
        } catch BookingCacheError.fileNotFound {
            booking = nil
        } catch {
            throw error
        }

        return booking
    }

    func loadBookings(by bookingIDs: [String]) -> LoadBookingsResult {
        var bookings = [Booking]()
        var failures = [(String, Error)]()

        for bookingID in bookingIDs {
            do {
                let booking: Booking = try loadData(fileName: bookingID)
                bookings.append(booking)
            } catch {
                failures.append((bookingID, error))
            }
        }
        
        return LoadBookingsResult(bookings: bookings,
                                  failures: failures)
    }

    func saveBookings(with bookings: [Booking], expiryTime: Date) async throws {
        guard !bookings.isEmpty else { return }

        let cacheFolderURL = self.cacheFolderURL
        var results = [(String, Error?)]()
        await withTaskGroup(of: (String, Error?).self) { group in
            for booking in bookings {
                group.addTask {
                    do {
                        try BookingCacheImpl.saveBooking(with: booking, cacheFolderURL: cacheFolderURL)
                        return (booking.bookingID, nil)
                    } catch {
                        return (booking.bookingID, error)
                    }
                }
            }

            for await result in group {
                results.append(result)
            }
        }


        let bookingIDs: [String] = results.compactMap {
            $0.1 == nil ? $0.0 : nil
        }

        let cacheInfo = try loadCacheInfo()
        let oldBookingIDs = cacheInfo?.bookingIDs ?? []
        let newBookingIDs: [String] = Array(Set(oldBookingIDs).union(bookingIDs))

        try saveCache(bookingIDs: newBookingIDs, expiryTime: expiryTime)

        if bookingIDs.count < results.count {
            let failures = results.compactMap {
                $0.1 == nil ? nil : $0
            }
            throw BookingCacheError.partialWrite(failures)
        }
    }

    func removeCacheBookings(by bookingIDS: [String]) throws {
        guard !bookingIDS.isEmpty else { return }
        
        for bookingID in bookingIDS {
            try deleteFile(with: bookingID)
        }

        guard let previousCacheInfo = try loadCacheInfo() else { return }

        var currentBookingIDs = previousCacheInfo.bookingIDs

        currentBookingIDs.removeAll {
            bookingIDS.contains($0)
        }

        try saveCache(bookingIDs: currentBookingIDs, expiryTime: previousCacheInfo.expiryTime)
    }

    func clearAllCacheBookings() async throws {
        let path = cacheFolderURL.path
        try await Task {
            let fileManager = FileManager.default
            if fileManager.fileExists(atPath: path) {
                try fileManager.removeItem(atPath: path)
            }
            try fileManager.createDirectory(at: URL(fileURLWithPath: path), withIntermediateDirectories: true)
            try saveCache(bookingIDs: [], expiryTime: Date.now)
        }.value
    }
}

extension BookingCacheImpl {
    private func loadData<T: Codable>(fileName: String) throws -> T {
        let fileURL = cacheFolderURL.appendingPathComponent("\(fileName).\(Constants.jsonFileExtension)")
        guard fileManager.fileExists(atPath: fileURL.path) else {
            throw BookingCacheError.fileNotFound
        }

        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw BookingCacheError.readFailed
        }

        do {
            let decodeData = try JSONDecoder().decode(T.self, from: data)
            return decodeData
        } catch {
            throw BookingCacheError.decodeFailed
        }
    }

    private func deleteFile(with fileName: String) throws {
        let fileURL = cacheFolderURL.appendingPathComponent("\(fileName).\(Constants.jsonFileExtension)")
        do {
            try fileManager.removeItem(at: fileURL)
        } catch {
            throw BookingCacheError.deleteFailed
        }
    }

    nonisolated static func saveBooking(with book: Booking, cacheFolderURL: URL) throws {
        guard !book.bookingID.isEmpty else {
            throw BookingCacheError.invalidBookingID
        }

        let fileURL = cacheFolderURL.appendingPathComponent("\(book.bookingID).\(Constants.jsonFileExtension)")

        let data: Data
        do {
            data = try JSONEncoder().encode(book)
        } catch {
            throw BookingCacheError.encodeFailed
        }

        do {
            try data.write(to: fileURL)
        } catch {
            throw BookingCacheError.writeFailed
        }
    }

    private func saveCache(bookingIDs: [String], expiryTime: Date) throws {
        let cacheInfo = CacheInfo(bookingIDs: bookingIDs,
                                              savedAt: Date.now,
                                              expiryTime: expiryTime)

        let fileURL = cacheFolderURL.appendingPathComponent("\(Constants.indexFileName).\(Constants.jsonFileExtension)")

        let data: Data
        do {
            data = try JSONEncoder().encode(cacheInfo)
        } catch {
            throw BookingCacheError.encodeFailed
        }

        do {
            try data.write(to: fileURL)
        } catch {
            throw BookingCacheError.writeFailed
        }
    }
}
