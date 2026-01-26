//
//  BookingListViewController.swift
//  MobileTest
//
//  Created by stone on 2026/1/21.
//

import UIKit

// MARK: BookingListViewController

class BookingListViewController: UIViewController {

    private enum Constants {
        static let margin: CGFloat = 16
    }

    private var bookings = [Booking]()
    private var viewModel: BookingListViewModel?
    private var alert: UIAlertController?

    private let tableView: UITableView = {
        let table = UITableView()
        table.translatesAutoresizingMaskIntoConstraints = false
        return table
    }()

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        do {
            let bookingManager = try BookingManager(bookingCache: BookingCacheImpl(), bookingService: BookingServiceImpl())
            viewModel = BookingListViewModel(bookingManager: bookingManager)
            bindViewModel()
        } catch {
            showError(error.localizedDescription)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        viewModel?.load(policy: .cacheThenRefresh)
    }
}

// MARK: extension of BookingListViewController

extension BookingListViewController {
    func setupUI() {
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: Constants.margin),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -Constants.margin),
            tableView.topAnchor.constraint(equalTo: view.topAnchor, constant: Constants.margin),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -Constants.margin)
        ])

        tableView.delegate = self
        tableView.dataSource = self
        tableView.register(BookingTableCell.self, forCellReuseIdentifier: BookingTableCell.reuseIdentifier)
    }

    private func bindViewModel() {
        viewModel?.onStateChanged = { [weak self] state in
            guard let self else { return }
            switch state {
            case .loading:
                print("loading")
            case .empty(let source):
                print("[\(source)] empty")
                self.bookings = []
                self.tableView.reloadData()
            case .data(let bookings, let source):
                self.logBookings(source: source, count: bookings.count)

                let oldFingerPrint = self.bookings.map {
                    $0.fingerPrint
                }.joined(separator: "#")

                let newBookings = self.merge(old: self.bookings, new: bookings)
                let newFingerPrint = newBookings.map {
                    $0.fingerPrint
                }.joined(separator: "#")

                if newFingerPrint != oldFingerPrint {
                    self.bookings = newBookings
                    self.tableView.reloadData()
                    if source == .staleCache {
                        self.showToast(message: "Showing cached data. Will refresh...")
                    }
                }
            case .error(let errorString, let source):
                print(errorString)
                if !self.bookings.isEmpty && source == .refresh {
                        self.showToast(message: "Refresh failed. Data may be outdated.")
                } else {
                    self.showError(errorString)
                }
                break
            case .idle:
                print("idle")
            }
        }
    }

    private func showError(_ message: String, title: String = "Error") {
        self.alert?.dismiss(animated: true)

        let alert = UIAlertController(title: title,
                                      message: message,
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
        self.alert = alert
    }

    private func merge(old: [Booking], new: [Booking]) -> [Booking] {
        guard !new.isEmpty else { return old }
        guard !old.isEmpty else { return new }

        return Array(Set(new).union(old)).sorted {
            $0.bookingID < $1.bookingID
        }
    }

    private func logBookings(source: BookingResult.DataResource, count: Int) {
        print("[\(source)] bookings count: \(count)")
    }


    func showToast(message: String, duration: TimeInterval = 2.0) {
        let toastLabel = UILabel()
        toastLabel.text = message
        toastLabel.textColor = .white
        toastLabel.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        toastLabel.textAlignment = .center
        toastLabel.font = .systemFont(ofSize: 14)
        toastLabel.numberOfLines = 0
        toastLabel.layer.cornerRadius = 8
        toastLabel.clipsToBounds = true
        toastLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(toastLabel)

        NSLayoutConstraint.activate([
            toastLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toastLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -50),
            toastLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
            toastLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20)
        ])

        // 添加内边距
        toastLabel.layoutMargins = UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)

        // 动画淡出
        UIView.animate(withDuration: 0.3, delay: duration, options: .curveEaseOut) {
            toastLabel.alpha = 0
        } completion: { _ in
            toastLabel.removeFromSuperview()
        }
    }

}

// MARK: UITableViewDataSource

extension BookingListViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        bookings.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: BookingTableCell.reuseIdentifier,
                                                       for: indexPath) as? BookingTableCell else {
            return UITableViewCell()
        }

        cell.configure(with: bookings[indexPath.row])
        return cell
    }


}

// MARK: UITableViewDelegate

extension BookingListViewController: UITableViewDelegate {
}
