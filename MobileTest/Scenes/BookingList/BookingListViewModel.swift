//
//  BookingListViewModel.swift
//  MobileTest
//
//  Created by stone on 2026/1/23.
//

import Foundation

// MARK: BookingListViewModel

final class BookingListViewModel {
    enum ViewState {
        case idle
        case loading
        case data([Booking], source: BookingResult.DataResource)
        case empty(source: BookingResult.DataResource)
        case error(String, source: BookingResult.DataResource)
    }
    
    private let bookingManager: BookingManagerProtocol
    private var task: Task<Void, Never>?
    var onStateChanged: ((ViewState) -> Void)?

    init(bookingManager: BookingManagerProtocol) {
        self.bookingManager = bookingManager
    }

    func load(policy: FetchPolicy = .cacheThenRefresh) {
        print("load policy : \(policy)")
        task?.cancel()
        send(.loading)

        task = Task {
            let stream = bookingManager.fetchBooking(fetchPolicy: policy)
            for await result in stream {
                if let error = result.error {
                    send(.error(error.localizedDescription,
                                           source: result.dataResource))
                }
                if result.bookings.isEmpty {
                    send(.empty(source: result.dataResource))
                } else {
                    send(.data(result.bookings, source: result.dataResource))
                }
            }
        }
    }

    func cancel() {
        task?.cancel()
    }

    @MainActor
    private func send(_ state: ViewState) {
        onStateChanged?(state)
    }
}
