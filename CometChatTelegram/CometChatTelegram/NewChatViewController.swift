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
    private let segmentedControl = UISegmentedControl(items: ["New Chat", "New Group"])
    private let createGroupButton = UIButton(type: .system)
    
    // MARK: - Data
    private var users: [User] = []
    private var filteredUsers: [User] = []
    private var selectedUsers: Set<String> = [] // Selected user UIDs for group creation
    
    private var usersRequest: UsersRequest?
    private var usersRequestBuilder = UsersRequest.UsersRequestBuilder(limit: 50)
    
    private var isGroupMode: Bool = false {
        didSet {
            updateUIForMode()
        }
    }

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupSearchController()
        setupTableView()
        fetchUsers()
    }
    
    // MARK: - UI Setup
    
    private func setupUI() {
        view.backgroundColor = .systemBackground
        
        // Segmented control for mode selection
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false
        segmentedControl.selectedSegmentIndex = 0
        segmentedControl.addTarget(self, action: #selector(modeChanged), for: .valueChanged)
        view.addSubview(segmentedControl)
        
        // Create group button (hidden in chat mode)
        createGroupButton.translatesAutoresizingMaskIntoConstraints = false
        createGroupButton.setTitle("Create Group", for: .normal)
        createGroupButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        createGroupButton.setTitleColor(.white, for: .normal)
        createGroupButton.backgroundColor = .systemBlue
        createGroupButton.layer.cornerRadius = 8
        createGroupButton.addTarget(self, action: #selector(createGroupTapped), for: .touchUpInside)
        createGroupButton.isHidden = true
        view.addSubview(createGroupButton)
        
        NSLayoutConstraint.activate([
            segmentedControl.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            segmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            
            createGroupButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            createGroupButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            createGroupButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            createGroupButton.heightAnchor.constraint(equalToConstant: 50)
        ])
    }
    
    private func updateUIForMode() {
        title = isGroupMode ? "New Group" : "New Chat"
        createGroupButton.isHidden = !isGroupMode
        createGroupButton.setTitle(selectedUsers.isEmpty ? "Create Group" : "Create Group (\(selectedUsers.count))", for: .normal)
        tableView.allowsMultipleSelection = isGroupMode
        tableView.reloadData()
    }
    
    @objc private func modeChanged() {
        isGroupMode = segmentedControl.selectedSegmentIndex == 1
        selectedUsers.removeAll()
    }
    
    @objc private func createGroupTapped() {
        guard !selectedUsers.isEmpty else {
            showAlert(title: "No Members", message: "Please select at least one member for the group")
            return
        }
        
        showGroupNameAlert()
    }
    
    private func showGroupNameAlert() {
        let alert = UIAlertController(title: "Create Group", message: "Enter group name", preferredStyle: .alert)
        
        alert.addTextField { textField in
            textField.placeholder = "Group Name"
            textField.autocapitalizationType = .words
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Create", style: .default) { [weak self] _ in
            guard let self = self,
                  let groupName = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !groupName.isEmpty else {
                return
            }
            self.createGroup(name: groupName)
        })
        
        present(alert, animated: true)
    }
    
    private func createGroup(name: String) {
        // Create group with selected members
        let group = Group(guid: UUID().uuidString, name: name, groupType: .public, password: nil)
        
        // Convert selected UIDs to GroupMember objects with participant scope
        let groupMembers = selectedUsers.map { uid in
            GroupMember(UID: uid, groupMemberScope: .participant)
        }
        
        CometChat.createGroup(
            group: group,
            onSuccess: { [weak self] createdGroup in
                guard let self = self else { return }
                
                // Add members to the group
                if !groupMembers.isEmpty {
                    CometChat.addMembersToGroup(
                        guid: createdGroup.guid,
                        groupMembers: groupMembers,
                        bannedUIDs: nil,
                        onSuccess: { [weak self] _ in
                            DispatchQueue.main.async {
                                self?.openGroupChat(group: createdGroup)
                            }
                        },
                        onError: { [weak self] error in
                            print("Failed to add members: \(error?.errorDescription ?? "")")
                            // Still open chat even if adding members failed
                            DispatchQueue.main.async {
                                self?.openGroupChat(group: createdGroup)
                            }
                        }
                    )
                } else {
                    DispatchQueue.main.async {
                        self.openGroupChat(group: createdGroup)
                    }
                }
            },
            onError: { [weak self] error in
                DispatchQueue.main.async {
                    self?.showAlert(title: "Error", message: error?.errorDescription ?? "")
                }
            }
        )
    }
    
    private func openGroupChat(group: Group) {
        let chatVC = MainChatViewController(
            receiverGuid: group.guid,
            receiverName: group.name ?? ""
        )
        
        guard let nav = navigationController else { return }
        var vcs = nav.viewControllers
        vcs.removeLast()
        vcs.append(chatVC)
        nav.setViewControllers(vcs, animated: true)
    }

    // MARK: - Setup Search
    private func setupSearchController() {
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Search users"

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
        tableView.allowsMultipleSelection = false

        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 16),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: createGroupButton.topAnchor, constant: -16)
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
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return filteredUsers.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: "UserCell")
        let user = filteredUsers[indexPath.row]
        cell.textLabel?.text = user.name
        
        if isGroupMode {
            // Show checkmark for selected users in group mode
            if let uid = user.uid, selectedUsers.contains(uid) {
                cell.accessoryType = .checkmark
                cell.tintColor = .systemBlue
            } else {
                cell.accessoryType = .none
            }
        } else {
            cell.accessoryType = .disclosureIndicator
        }
        
        return cell
    }

    // MARK: - UITableViewDelegate
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        let user = filteredUsers[indexPath.row]
        guard let uid = user.uid, let name = user.name else { return }

        if isGroupMode {
            // Toggle selection for group mode
            if selectedUsers.contains(uid) {
                selectedUsers.remove(uid)
            } else {
                selectedUsers.insert(uid)
            }
            tableView.reloadRows(at: [indexPath], with: .none)
            createGroupButton.setTitle(selectedUsers.isEmpty ? "Create Group" : "Create Group (\(selectedUsers.count))", for: .normal)
        } else {
            // Open one-on-one chat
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
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
