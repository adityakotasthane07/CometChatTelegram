//
//  NewChatViewController.swift
//  CometChatTelegram
//
//  Created by Aditya on 05/01/26.
//

import UIKit
import CometChatSDK

class NewChatViewController: UIViewController,
                             UITableViewDataSource,
                             UITableViewDelegate,
                             UISearchResultsUpdating {

    // MARK: - UI
    private let tableView = UITableView()
    private let searchController = UISearchController(searchResultsController: nil)

    // MARK: - Data
    private var users: [User] = []
    private var filteredUsers: [User] = []

    private var usersRequest: UsersRequest?
    private var usersRequestBuilder =
        UsersRequest.UsersRequestBuilder(limit: 50)

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()

        title = "New Chat"
        view.backgroundColor = .systemBackground

        setupSearchController()
        setupTableView()
        fetchUsers()
    }

    // MARK: - Setup Search
    private func setupSearchController() {
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Search"

        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
    }

    // MARK: - Setup TableView
    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 56
        tableView.tableFooterView = UIView()

        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    // MARK: - Fetch Users
    private func fetchUsers() {

        usersRequest = usersRequestBuilder.build()

        usersRequest?.fetchNext(
            onSuccess: { [weak self] users in
                guard let self = self else { return }

                let currentUid = CometChat.getLoggedInUser()?.uid
                self.users = users.filter { $0.uid != currentUid }
                self.filteredUsers = self.users

                DispatchQueue.main.async {
                    self.tableView.reloadData()
                }
            },
            onError: { error in
                print("Fetch users failed: \(error?.errorDescription ?? "")")
            }
        )
    }

    // MARK: - Search Logic
    func updateSearchResults(for searchController: UISearchController) {

        let searchText = searchController.searchBar.text ?? ""

        if searchText.isEmpty {
            filteredUsers = users
        } else {
            filteredUsers = users.filter {
                $0.name?.lowercased().contains(searchText.lowercased()) == true
            }
        }

        tableView.reloadData()
    }

    // MARK: - UITableViewDataSource
    func tableView(_ tableView: UITableView,
                   numberOfRowsInSection section: Int) -> Int {
        return filteredUsers.count
    }

    func tableView(_ tableView: UITableView,
                   cellForRowAt indexPath: IndexPath) -> UITableViewCell {

        let cell = UITableViewCell(style: .default, reuseIdentifier: "UserCell")
        let user = filteredUsers[indexPath.row]
        cell.textLabel?.text = user.name
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    // MARK: - UITableViewDelegate
    func tableView(_ tableView: UITableView,
                   didSelectRowAt indexPath: IndexPath) {

        tableView.deselectRow(at: indexPath, animated: true)

        let user = filteredUsers[indexPath.row]
        guard let uid = user.uid, let name = user.name else { return }

        let chatVC = MainChatViewController(
            receiverUid: uid,
            receiverName: name
        )

        guard let nav = navigationController else { return }

        var vcs = nav.viewControllers
        vcs.removeLast()
        vcs.append(chatVC)            
        nav.setViewControllers(vcs, animated: true)
    }

}
