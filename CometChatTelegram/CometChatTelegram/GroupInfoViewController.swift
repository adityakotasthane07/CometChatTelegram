//
//  GroupInfoViewController.swift
//  CometChatTelegram
//
//  Group Information Screen - Shows group details, members, and admin actions
//

import UIKit
import CometChatSDK

class GroupInfoViewController: UIViewController {
    
    // MARK: - Properties
    private let groupGuid: String
    private var group: Group?
    private var members: [GroupMember] = []
    private var currentUser: User?
    private var isAdmin: Bool = false
    private var membersRequest: GroupMembersRequest?
    private var memberUsers: [String: User] = [:] // Cache of UID -> User for avatars
    
    // MARK: - UI Elements
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let activityIndicator = UIActivityIndicatorView(style: .large)
    private let headerView = UIView()
    private let groupIconView = UIView()
    private let groupImageView = UIImageView()
    private let groupInitialLabel = UILabel()
    private let groupNameLabel = UILabel()
    private let editIconButton = UIButton(type: .system)
    
    // MARK: - Init
    init(groupGuid: String) {
        self.groupGuid = groupGuid
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Group Info"
        view.backgroundColor = .systemGroupedBackground
        
        // Set navigation bar appearance
        navigationController?.navigationBar.prefersLargeTitles = false
        
        currentUser = CometChat.getLoggedInUser()
        setupTableView()
        setupActivityIndicator()
        setupImagePicker()
        
        // Fetch group info first, then members
        fetchGroupInfo()
    }
    
    // MARK: - Setup
    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Cell")
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Value1Cell")
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "GroupIconCell")
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 60, bottom: 0, right: 0)
        
        // Add pull to refresh
        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(self, action: #selector(refreshData), for: .valueChanged)
        refreshControl.tintColor = .systemBlue
        tableView.refreshControl = refreshControl
        
        view.addSubview(tableView)
        
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }
    
    private func setupActivityIndicator() {
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.hidesWhenStopped = true
        activityIndicator.color = .systemBlue
        view.addSubview(activityIndicator)
        
        NSLayoutConstraint.activate([
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
    
    // Setup group icon view
    private func setupGroupIconView() {
        // Only setup if not already configured
        if groupIconView.subviews.isEmpty {
            let iconSize: CGFloat = 75
            let iconRadius: CGFloat = 37.5
            let editButtonSize: CGFloat = 26
            
            groupIconView.translatesAutoresizingMaskIntoConstraints = false
            groupIconView.backgroundColor = .systemBlue
            groupIconView.layer.cornerRadius = iconRadius
            groupIconView.clipsToBounds = true
            groupIconView.isUserInteractionEnabled = true
            
            // Group image view for avatar
            groupImageView.translatesAutoresizingMaskIntoConstraints = false
            groupImageView.contentMode = .scaleAspectFill
            groupImageView.layer.cornerRadius = iconRadius
            groupImageView.clipsToBounds = true
            groupImageView.isHidden = true
            groupIconView.addSubview(groupImageView)
            
            // Edit icon button overlay - bigger and more visible
            editIconButton.translatesAutoresizingMaskIntoConstraints = false
            editIconButton.setImage(UIImage(systemName: "pencil.circle.fill"), for: .normal)
            editIconButton.tintColor = .white
            editIconButton.backgroundColor = .systemBlue
            editIconButton.layer.cornerRadius = editButtonSize / 2
            editIconButton.layer.borderWidth = 2.5
            editIconButton.layer.borderColor = UIColor.white.cgColor
            editIconButton.addTarget(self, action: #selector(editAvatarTapped), for: .touchUpInside)
            groupIconView.addSubview(editIconButton)
            
            // Group initial label
            groupInitialLabel.translatesAutoresizingMaskIntoConstraints = false
            groupInitialLabel.font = .systemFont(ofSize: 28, weight: .bold)
            groupInitialLabel.textColor = .white
            groupInitialLabel.textAlignment = .center
            groupIconView.addSubview(groupInitialLabel)
            
            NSLayoutConstraint.activate([
                // Group image view fills icon
                groupImageView.topAnchor.constraint(equalTo: groupIconView.topAnchor),
                groupImageView.leadingAnchor.constraint(equalTo: groupIconView.leadingAnchor),
                groupImageView.trailingAnchor.constraint(equalTo: groupIconView.trailingAnchor),
                groupImageView.bottomAnchor.constraint(equalTo: groupIconView.bottomAnchor),
                
                // Edit button - bottom right corner, bigger
                editIconButton.trailingAnchor.constraint(equalTo: groupIconView.trailingAnchor, constant: -2),
                editIconButton.bottomAnchor.constraint(equalTo: groupIconView.bottomAnchor, constant: -2),
                editIconButton.widthAnchor.constraint(equalToConstant: editButtonSize),
                editIconButton.heightAnchor.constraint(equalToConstant: editButtonSize),
                
                // Initial label centered in icon
                groupInitialLabel.centerXAnchor.constraint(equalTo: groupIconView.centerXAnchor),
                groupInitialLabel.centerYAnchor.constraint(equalTo: groupIconView.centerYAnchor)
            ])
        }
    }
    
    // Create custom header view for Group Info section
    private func createGroupInfoHeaderView() -> UIView {
        let headerView = UIView()
        headerView.backgroundColor = .clear
        
        // Remove icon view from previous superview if it exists
        groupIconView.removeFromSuperview()
        
        // Setup icon view
        setupGroupIconView()
        headerView.addSubview(groupIconView)
        
        // Update icon content
        updateGroupIcon()
        
        // Group name label with pencil icon
        let nameContainerView = UIView()
        nameContainerView.translatesAutoresizingMaskIntoConstraints = false
        nameContainerView.isUserInteractionEnabled = true
        headerView.addSubview(nameContainerView)
        
        // Add tap gesture for editing name (if admin)
        if isAdmin {
            let tapGesture = UITapGestureRecognizer(target: self, action: #selector(editGroupNameTapped))
            nameContainerView.addGestureRecognizer(tapGesture)
        }
        
        groupNameLabel.translatesAutoresizingMaskIntoConstraints = false
        groupNameLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        groupNameLabel.textColor = .label
        groupNameLabel.textAlignment = .center
        groupNameLabel.text = group?.name ?? "Loading..."
        nameContainerView.addSubview(groupNameLabel)
        
        // Pencil icon button (only for admins)
        let pencilButton = UIButton(type: .system)
        pencilButton.translatesAutoresizingMaskIntoConstraints = false
        pencilButton.setImage(UIImage(systemName: "pencil"), for: .normal)
        pencilButton.tintColor = .systemBlue
        pencilButton.addTarget(self, action: #selector(editGroupNameTapped), for: .touchUpInside)
        pencilButton.isHidden = !isAdmin
        pencilButton.isEnabled = isAdmin
        nameContainerView.addSubview(pencilButton)
        
        NSLayoutConstraint.activate([
            // Icon view at top, centered horizontally
            groupIconView.centerXAnchor.constraint(equalTo: headerView.centerXAnchor),
            groupIconView.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 20),
            groupIconView.widthAnchor.constraint(equalToConstant: 75),
            groupIconView.heightAnchor.constraint(equalToConstant: 75),
            
            // Name container below icon, centered with proper spacing
            nameContainerView.centerXAnchor.constraint(equalTo: headerView.centerXAnchor),
            nameContainerView.topAnchor.constraint(equalTo: groupIconView.bottomAnchor, constant: 14),
            nameContainerView.heightAnchor.constraint(equalToConstant: 28),
            nameContainerView.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -16),
            
            // Group name label
            groupNameLabel.centerXAnchor.constraint(equalTo: nameContainerView.centerXAnchor),
            groupNameLabel.centerYAnchor.constraint(equalTo: nameContainerView.centerYAnchor),
            groupNameLabel.leadingAnchor.constraint(greaterThanOrEqualTo: nameContainerView.leadingAnchor, constant: 16),
            groupNameLabel.trailingAnchor.constraint(lessThanOrEqualTo: pencilButton.leadingAnchor, constant: -8),
            
            // Pencil button
            pencilButton.leadingAnchor.constraint(equalTo: groupNameLabel.trailingAnchor, constant: 8),
            pencilButton.centerYAnchor.constraint(equalTo: nameContainerView.centerYAnchor),
            pencilButton.widthAnchor.constraint(equalToConstant: 22),
            pencilButton.heightAnchor.constraint(equalToConstant: 22),
            pencilButton.trailingAnchor.constraint(lessThanOrEqualTo: nameContainerView.trailingAnchor, constant: -16)
        ])
        
        return headerView
    }
    
    @objc private func editGroupNameTapped() {
        editGroupName()
    }
    
    // MARK: - Data Fetching
    private func fetchGroupInfo() {
        print("🔍 [GROUP INFO] Fetching group info for GUID: \(groupGuid)")
        activityIndicator.startAnimating()
        
        CometChat.getGroup(GUID: groupGuid,
            onSuccess: { [weak self] group in
                print("✅ [GROUP INFO] Group fetched successfully:")
                print("   - Name: \(group.name ?? "nil")")
                print("   - GUID: \(group.guid)")
                print("   - Owner: \(group.owner ?? "nil")")
                print("   - Members Count: \(group.membersCount)")
                print("   - Group Type: \(group.groupType)")
                
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.group = group
                    self.checkAdminStatus()
                    self.tableView.reloadData()
                    
                    // Fetch members after group info is loaded with a small delay to ensure UI is ready
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        self.fetchGroupMembers()
                    }
                }
            },
            onError: { [weak self] error in
                print("❌ [GROUP INFO] Failed to fetch group: \(error?.errorDescription ?? "Unknown error")")
                DispatchQueue.main.async {
                    self?.activityIndicator.stopAnimating()
                    self?.showAlert(title: "Error", message: error?.errorDescription ?? "Failed to fetch group info")
                }
            }
        )
    }
    
    private func fetchGroupMembers() {
        print("🔍 [GROUP MEMBERS] Fetching members for GUID: \(groupGuid)")
        
        // Store the request to prevent it from being deallocated
        let builder = GroupMembersRequest.GroupMembersRequestBuilder(guid: groupGuid)
            .set(limit: 100)
        
        membersRequest = builder.build()
        
        guard let request = membersRequest else {
            print("❌ [GROUP MEMBERS] Failed to build request")
            return
        }
        
        print("🔍 [GROUP MEMBERS] Request built, calling fetchNext...")
        print("🔍 [GROUP MEMBERS] Request GUID: \(request.guid ?? "nil"), Limit: \(request.limit)")
        
        request.fetchNext(
            onSuccess: { [weak self] members in
                print("✅ [GROUP MEMBERS] Success callback received with \(members.count) members")
                print("✅ [GROUP MEMBERS] Fetched \(members.count) members:")
                for (index, member) in members.enumerated() {
                    let uid = member.uid ?? "nil"
                    let name = member.name ?? "nil"
                    print("   [\(index + 1)] UID: \(uid), Name: \(name), Scope: \(member.scope)")
                }
                
                DispatchQueue.main.async {
                    guard let self = self else {
                        print("⚠️ [GROUP MEMBERS] Self is nil in success callback")
                        return
                    }
                    
                    print("📊 [GROUP MEMBERS] Updating members array. Old count: \(self.members.count), New count: \(members.count)")
                    self.members = members
                    print("📊 [GROUP MEMBERS] Members array updated. Count: \(self.members.count)")
                    
                    // Fetch user data for members to get avatars
                    self.fetchMemberUsers()
                    
                    self.checkAdminStatus()
                    self.activityIndicator.stopAnimating()
                    self.tableView.refreshControl?.endRefreshing()
                    self.tableView.reloadData()
                    print("📊 [GROUP MEMBERS] Table view reloaded with \(self.members.count) members")
                }
            },
            onError: { [weak self] error in
                print("❌ [GROUP MEMBERS] Error callback received")
                print("❌ [GROUP MEMBERS] Failed to fetch members: \(error?.errorDescription ?? "Unknown error")")
                if let error = error {
                    print("❌ [GROUP MEMBERS] Error code: \(error.errorCode)")
                    print("❌ [GROUP MEMBERS] Error details: \(error.errorDescription)")
                }
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.activityIndicator.stopAnimating()
                    self.tableView.refreshControl?.endRefreshing()
                    // Don't show alert, just log - members might still show from group.membersCount
                    print("⚠️ [GROUP MEMBERS] Continuing without member list")
                    // Still reload to show group info even if members failed
                    self.tableView.reloadData()
                }
            }
        )
    }
    
    private func fetchMemberUsers() {
        // Fetch User objects for all members to get their avatars
        let memberUids = members.compactMap { $0.uid }.filter { memberUsers[$0] == nil }
        
        guard !memberUids.isEmpty else { return }
        
        // Fetch users in batches
        for uid in memberUids {
            CometChat.getUser(UID: uid, onSuccess: { [weak self] user in
                DispatchQueue.main.async {
                    guard let self = self, let userUid = user?.uid else { return }
                    self.memberUsers[userUid] = user
                    // Reload the specific row if visible
                    if let index = self.members.firstIndex(where: { $0.uid == userUid }) {
                        let indexPath = IndexPath(row: index, section: 1)
                        if let cell = self.tableView.cellForRow(at: indexPath) {
                            // Update avatar for this cell
                            self.updateCellAvatar(cell: cell, member: self.members[index], memberName: user?.name ?? self.members[index].name ?? "Unknown")
                        }
                    }
                }
            }, onError: { [uid] error in
                print("⚠️ [MEMBER AVATAR] Failed to fetch user \(uid): \(error?.errorDescription ?? "Unknown error")")
            })
        }
    }
    
    private func updateCellAvatar(cell: UITableViewCell, member: GroupMember, memberName: String) {
        let avatarSize: CGFloat = 36
        cell.imageView?.layer.cornerRadius = avatarSize / 2
        cell.imageView?.clipsToBounds = true
        
        // Get user from cache
        if let uid = member.uid, let user = memberUsers[uid], let avatarUrl = user.avatar, !avatarUrl.isEmpty {
            if avatarUrl.hasPrefix("http://") || avatarUrl.hasPrefix("https://") {
                if let url = URL(string: avatarUrl) {
                    loadMemberAvatar(url: url, imageView: cell.imageView, memberName: memberName, size: avatarSize)
                    return
                }
            } else if FileManager.default.fileExists(atPath: avatarUrl) {
                if let image = UIImage(contentsOfFile: avatarUrl) {
                    cell.imageView?.image = image
                    return
                }
            }
        }
        
        // Fallback to initial
        let avatarImage = GroupInfoViewController.createAvatarImage(text: String(memberName.prefix(1).uppercased()), size: avatarSize)
        cell.imageView?.image = avatarImage
    }
    
    private func checkAdminStatus() {
        guard let currentUser = currentUser,
              let group = group else {
            print("⚠️ [ADMIN CHECK] Missing currentUser or group")
            return
        }
        
        print("🔍 [ADMIN CHECK] Current user UID: \(currentUser.uid ?? "nil")")
        print("   - Group owner: \(group.owner ?? "nil")")
        
        // Check if current user is the owner
        isAdmin = group.owner == currentUser.uid
        print("   - Is owner: \(isAdmin)")
        
        // Also check if current user has admin scope in members list
        if !isAdmin {
            if let member = members.first(where: { $0.uid == currentUser.uid }) {
                print("   - Found member with scope: \(member.scope)")
                isAdmin = member.scope == .admin || member.scope == .moderator
            } else {
                print("   - Current user not found in members list")
            }
        }
        
        print("   - Final isAdmin status: \(isAdmin)")
    }
    
    // MARK: - Helper Methods
    private func updateGroupIcon() {
        guard let group = group else {
            let initial = "?"
            groupInitialLabel.text = initial
            groupImageView.isHidden = true
            groupInitialLabel.isHidden = false
            groupNameLabel.text = "Loading..."
            return
        }
        
        let groupName = group.name ?? "Group"
        let initial = String(groupName.prefix(1).uppercased())
        groupInitialLabel.text = initial
        groupNameLabel.text = groupName
        
        // Load group icon if available
        if let iconUrl = group.icon, !iconUrl.isEmpty {
            // Check if it's a URL or file path
            if iconUrl.hasPrefix("http://") || iconUrl.hasPrefix("https://") {
                if let url = URL(string: iconUrl) {
                    loadGroupIcon(from: url)
                } else {
                    groupImageView.isHidden = true
                    groupInitialLabel.isHidden = false
                }
            } else if FileManager.default.fileExists(atPath: iconUrl) {
                // Local file path
                if let image = UIImage(contentsOfFile: iconUrl) {
                    groupImageView.image = image
                    groupImageView.isHidden = false
                    groupInitialLabel.isHidden = true
                } else {
                    groupImageView.isHidden = true
                    groupInitialLabel.isHidden = false
                }
            } else {
                // Try as URL anyway
                if let url = URL(string: iconUrl) {
                    loadGroupIcon(from: url)
                } else {
                    groupImageView.isHidden = true
                    groupInitialLabel.isHidden = false
                }
            }
        } else {
            // Show initial if no icon
            groupImageView.isHidden = true
            groupInitialLabel.isHidden = false
        }
        
        // Only show edit button if user is admin/owner
        editIconButton.isHidden = !isAdmin
    }
    
    private func editGroupName() {
        guard let group = group, isAdmin else { return }
        
        let alert = UIAlertController(title: "Edit Group Name", message: nil, preferredStyle: .alert)
        alert.addTextField { [weak self] textField in
            textField.text = group.name ?? ""
            textField.placeholder = "Group Name"
            textField.autocapitalizationType = .words
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self] _ in
            guard let self = self,
                  let textField = alert.textFields?.first,
                  let newName = textField.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !newName.isEmpty else {
                return
            }
            
            self.updateGroupName(newName: newName)
        })
        
        present(alert, animated: true)
    }
    
    private func updateGroupName(newName: String) {
        guard var group = group else { return }
        
        activityIndicator.startAnimating()
        group.name = newName
        
        CometChat.updateGroup(
            group: group,
            onSuccess: { [weak self] updatedGroup in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.activityIndicator.stopAnimating()
                    self.group = updatedGroup
                    self.updateGroupIcon()
                    // Reload section 0 header to update the name display
                    self.tableView.reloadSections(IndexSet(integer: 0), with: .none)
                    self.showAlert(title: "Success", message: "Group name updated successfully")
                }
            },
            onError: { [weak self] error in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.activityIndicator.stopAnimating()
                    self.showAlert(title: "Error", message: error?.errorDescription ?? "Failed to update group name")
                }
            }
        )
    }
    
    private func loadGroupIcon(from url: URL) {
        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self,
                  let data = data,
                  error == nil,
                  let image = UIImage(data: data) else {
                return
            }
            
            DispatchQueue.main.async {
                self.groupImageView.image = image
                self.groupImageView.isHidden = false
                self.groupInitialLabel.isHidden = true
            }
        }.resume()
    }
    
    private func loadMemberAvatar(url: URL, imageView: UIImageView?, memberName: String, size: CGFloat) {
        URLSession.shared.dataTask(with: url) { data, response, error in
            guard let data = data,
                  error == nil,
                  let image = UIImage(data: data) else {
                // Fallback to initial on error
                DispatchQueue.main.async {
                    let avatarImage = GroupInfoViewController.createAvatarImage(text: String(memberName.prefix(1).uppercased()), size: size)
                    imageView?.image = avatarImage
                }
                return
            }
            
            DispatchQueue.main.async {
                imageView?.image = image
            }
        }.resume()
    }
    
    private func setupImagePicker() {
        // Image picker will be presented when edit button is tapped
    }
    
    @objc private func editAvatarTapped() {
        guard isAdmin else { return }
        
        let alert = UIAlertController(title: "Change Group Avatar", message: "Choose an option", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Photo Library", style: .default) { [weak self] _ in
            self?.presentImagePicker(sourceType: .photoLibrary)
        })
        
        alert.addAction(UIAlertAction(title: "Camera", style: .default) { [weak self] _ in
            self?.presentImagePicker(sourceType: .camera)
        })
        
        if groupImageView.image != nil {
            alert.addAction(UIAlertAction(title: "Remove Avatar", style: .destructive) { [weak self] _ in
                self?.removeGroupAvatar()
            })
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad
        if let popover = alert.popoverPresentationController {
            popover.sourceView = editIconButton
            popover.sourceRect = editIconButton.bounds
        }
        
        present(alert, animated: true)
    }
    
    private func presentImagePicker(sourceType: UIImagePickerController.SourceType) {
        guard UIImagePickerController.isSourceTypeAvailable(sourceType) else {
            showAlert(title: "Error", message: "This source type is not available")
            return
        }
        
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = self
        picker.allowsEditing = true
        picker.modalPresentationStyle = .fullScreen
        present(picker, animated: true)
    }
    
    private func uploadGroupAvatar(image: UIImage) {
        guard let group = group else { return }
        
        // Show loading indicator
        activityIndicator.startAnimating()
        
        // Convert image to data
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            activityIndicator.stopAnimating()
            showAlert(title: "Error", message: "Failed to process image")
            return
        }
        
        // Create a temporary file
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
        do {
            try imageData.write(to: tempURL)
            
            // Update group with new icon
            group.icon = tempURL.path
            
            // Upload using CometChat SDK
            CometChat.updateGroup(
                group: group,
                onSuccess: { [weak self] updatedGroup in
                    DispatchQueue.main.async {
                        guard let self = self else { return }
                        self.activityIndicator.stopAnimating()
                        self.group = updatedGroup
                        // Update UI immediately with selected image
                        self.groupImageView.image = image
                        self.groupImageView.isHidden = false
                        self.groupInitialLabel.isHidden = true
                        self.updateGroupIcon()
                        self.tableView.reloadData()
                        self.showAlert(title: "Success", message: "Group avatar updated successfully")
                    }
                },
                onError: { [weak self] error in
                    DispatchQueue.main.async {
                        guard let self = self else { return }
                        self.activityIndicator.stopAnimating()
                        self.showAlert(title: "Error", message: error?.errorDescription ?? "Failed to update group avatar")
                    }
                }
            )
        } catch {
            activityIndicator.stopAnimating()
            showAlert(title: "Error", message: "Failed to save image: \(error.localizedDescription)")
        }
    }
    
    private func removeGroupAvatar() {
        guard group != nil else { return }
        
        let alert = UIAlertController(
            title: "Remove Avatar",
            message: "Are you sure you want to remove the group avatar?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Remove", style: .destructive) { [weak self] _ in
            self?.performRemoveAvatar()
        })
        
        present(alert, animated: true)
    }
    
    private func performRemoveAvatar() {
        guard let group = group else { return }
        
        activityIndicator.startAnimating()
        
        // Update group with empty icon string
        group.icon = ""
        
        CometChat.updateGroup(
            group: group,
            onSuccess: { [weak self] updatedGroup in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.activityIndicator.stopAnimating()
                    self.group = updatedGroup
                    self.groupImageView.isHidden = true
                    self.groupInitialLabel.isHidden = false
                    self.groupImageView.image = nil
                    self.updateGroupIcon()
                    self.tableView.reloadData()
                    self.showAlert(title: "Success", message: "Avatar removed successfully")
                }
            },
            onError: { [weak self] error in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.activityIndicator.stopAnimating()
                    self.showAlert(title: "Error", message: error?.errorDescription ?? "Failed to remove avatar")
                }
            }
        )
    }
    
    
    @objc private func refreshData() {
        print("🔄 [REFRESH] Pull to refresh triggered")
        fetchGroupInfo()
    }
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UITableViewDataSource
extension GroupInfoViewController: UITableViewDataSource {
    
    func numberOfSections(in tableView: UITableView) -> Int {
        return 3 // Group Info, Members, Actions
    }
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: // Group Info
            return 0 // No rows, everything in header
        case 1: // Members
            return max(members.count, 1) // At least 1 row to show loading state
        case 2: // Actions
            if isAdmin {
                return 3 // Add Members, Leave Group, Delete Group
            } else {
                return 1 // Leave Group
            }
        default:
            return 0
        }
    }
    
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0:
            return "Group Info"
        case 1:
            let memberCount = group?.membersCount ?? members.count
            return "MEMBERS (\(memberCount))"
        case 2:
            return "Actions"
        default:
            return nil
        }
    }
    
    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        if section == 0 {
            return createGroupInfoHeaderView()
        }
        return nil
    }
    
    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        if section == 0 {
            return 153 // 20 top + 75 icon + 14 spacing + 28 name + 16 bottom = 153
        }
        return UITableView.automaticDimension
    }
    
    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 1 && !members.isEmpty {
            return "\(members.count) member\(members.count == 1 ? "" : "s")"
        }
        return nil
    }
    
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell: UITableViewCell
        
        switch indexPath.section {
        case 0: // Group Info - no cells, everything in header
            cell = tableView.dequeueReusableCell(withIdentifier: "Cell", for: indexPath)
            cell.textLabel?.text = nil
            return cell
        default:
            cell = tableView.dequeueReusableCell(withIdentifier: "Cell", for: indexPath)
        }
        
        cell.accessoryType = .none
        
        switch indexPath.section {
            
        case 1: // Members
            if indexPath.row < members.count {
                let member = members[indexPath.row]
                let memberName = member.name ?? member.uid ?? "Unknown"
                cell.textLabel?.text = memberName
                cell.textLabel?.font = .systemFont(ofSize: 16)
                print("📋 [CELL] Member cell [\(indexPath.row)]: \(memberName), UID: \(member.uid ?? "nil"), Scope: \(member.scope)")
                
                // Show role badge with better styling
                var roleText = ""
                var roleColor: UIColor = .secondaryLabel
                
                // Check if this member is the owner first
                if group?.owner == member.uid {
                    roleText = "Owner"
                    roleColor = .systemOrange
                } else if member.scope == .admin {
                    roleText = "Admin"
                    roleColor = .systemBlue
                } else if member.scope == .moderator {
                    roleText = "Moderator"
                    roleColor = .systemPurple
                } else {
                    roleText = "Member"
                    roleColor = .secondaryLabel
                }
                
                cell.detailTextLabel?.text = roleText
                cell.detailTextLabel?.font = .systemFont(ofSize: 14, weight: .medium)
                cell.detailTextLabel?.textColor = roleColor
                cell.selectionStyle = .default
                
                // Load member avatar or use placeholder
                updateCellAvatar(cell: cell, member: member, memberName: memberName)
            } else {
                // Fallback if members array is empty but we have a count
                cell.textLabel?.text = members.isEmpty ? "No members" : "Loading members..."
                cell.textLabel?.textColor = .secondaryLabel
                cell.textLabel?.font = .systemFont(ofSize: 16)
                cell.detailTextLabel?.text = nil
                cell.imageView?.image = nil
                cell.selectionStyle = .none
            }
            
        case 2: // Actions
            cell.textLabel?.font = .systemFont(ofSize: 16)
            cell.imageView?.image = nil // Clear any previous image
            if isAdmin {
                switch indexPath.row {
                case 0:
                    cell.textLabel?.text = "Add Members"
                    cell.textLabel?.textColor = .systemBlue
                    if let icon = UIImage(systemName: "person.badge.plus") {
                        cell.imageView?.image = icon
                        cell.imageView?.tintColor = .systemBlue
                    }
                    cell.accessoryType = .disclosureIndicator
                case 1:
                    cell.textLabel?.text = "Leave Group"
                    cell.textLabel?.textColor = .systemOrange
                    if let icon = UIImage(systemName: "rectangle.portrait.and.arrow.right") {
                        cell.imageView?.image = icon
                        cell.imageView?.tintColor = .systemOrange
                    }
                case 2:
                    cell.textLabel?.text = "Delete Group"
                    cell.textLabel?.textColor = .systemRed
                    if let icon = UIImage(systemName: "trash") {
                        cell.imageView?.image = icon
                        cell.imageView?.tintColor = .systemRed
                    }
                default:
                    break
                }
            } else {
                cell.textLabel?.text = "Leave Group"
                cell.textLabel?.textColor = .systemOrange
                if let icon = UIImage(systemName: "rectangle.portrait.and.arrow.right") {
                    cell.imageView?.image = icon
                    cell.imageView?.tintColor = .systemOrange
                }
            }
            
        default:
            break
        }
        
        return cell
    }
}

// MARK: - UITableViewDelegate
extension GroupInfoViewController: UITableViewDelegate {
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        switch indexPath.section {
        case 0: // Group Info - no rows, handled in header
            break
            
        case 1: // Member selected
            guard indexPath.row < members.count else {
                print("⚠️ [SELECT] Member index out of bounds: \(indexPath.row), members count: \(members.count)")
                return
            }
            let member = members[indexPath.row]
            showMemberActions(member: member)
            
        case 2: // Actions
            if isAdmin {
                switch indexPath.row {
                case 0: // Add Members
                    showAddMembers()
                case 1: // Leave Group
                    showLeaveGroupConfirmation()
                case 2: // Delete Group
                    showDeleteGroupConfirmation()
                default:
                    break
                }
            } else {
                // Leave Group
                showLeaveGroupConfirmation()
            }
            
        default:
            break
        }
    }
    
    // MARK: - Action Handlers
    private func showMemberActions(member: GroupMember) {
        guard let currentUser = currentUser else { return }
        let memberName = member.name ?? member.uid ?? "Unknown"
        
        let alert = UIAlertController(title: memberName, message: "Choose an action", preferredStyle: .actionSheet)
        
        // Only allow actions if current user is admin/owner and not acting on themselves
        if isAdmin && member.uid != currentUser.uid {
            // Change Member Scope actions (only for owner/admin)
            if group?.owner == currentUser.uid || (members.first(where: { $0.uid == currentUser.uid })?.scope == .admin) {
                if member.scope != .admin {
                    alert.addAction(UIAlertAction(title: "Make Admin", style: .default) { [weak self] _ in
                        self?.updateMemberScope(member: member, scope: .admin)
                    })
                }
                
                if member.scope != .moderator {
                    alert.addAction(UIAlertAction(title: "Make Moderator", style: .default) { [weak self] _ in
                        self?.updateMemberScope(member: member, scope: .moderator)
                    })
                }
                
                if member.scope != .participant {
                    alert.addAction(UIAlertAction(title: "Make Member", style: .default) { [weak self] _ in
                        self?.updateMemberScope(member: member, scope: .participant)
                    })
                }
            }
            
            // Transfer Ownership (only for owner)
            if group?.owner == currentUser.uid {
                alert.addAction(UIAlertAction(title: "Transfer Ownership", style: .default) { [weak self] _ in
                    self?.showTransferOwnershipConfirmation(member: member)
                })
            }
            
            // Kick Member
            alert.addAction(UIAlertAction(title: "Kick Member", style: .destructive) { [weak self] _ in
                self?.showKickMemberConfirmation(member: member)
            })
        } else if member.uid == currentUser.uid {
            // User viewing their own profile - no actions
            alert.message = "This is you"
        }
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad
        if let popover = alert.popoverPresentationController {
            if let cell = tableView.cellForRow(at: IndexPath(row: 0, section: 1)) {
                popover.sourceView = cell
                popover.sourceRect = cell.bounds
            }
        }
        
        present(alert, animated: true)
    }
    
    private func showAddMembers() {
        let addMembersVC = AddGroupMembersViewController(groupGuid: groupGuid, existingMembers: members)
        let nav = UINavigationController(rootViewController: addMembersVC)
        present(nav, animated: true)
    }
    
    private func showLeaveGroupConfirmation() {
        let alert = UIAlertController(
            title: "Leave Group",
            message: "Are you sure you want to leave this group?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Leave", style: .destructive) { [weak self] _ in
            self?.leaveGroup()
        })
        
        present(alert, animated: true)
    }
    
    private func showDeleteGroupConfirmation() {
        let alert = UIAlertController(
            title: "Delete Group",
            message: "Are you sure you want to delete this group? This action cannot be undone.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            self?.deleteGroup()
        })
        
        present(alert, animated: true)
    }
    
    // MARK: - Group Actions
    private func updateMemberScope(member: GroupMember, scope: CometChat.MemberScope) {
        guard let uid = member.uid else {
            showAlert(title: "Error", message: "Invalid member UID")
            return
        }
        
        let scopeName = scope == .admin ? "Admin" : (scope == .moderator ? "Moderator" : "Member")
        print("🔄 [CHANGE SCOPE] Changing \(member.name ?? uid) to \(scopeName)")
        
        CometChat.updateGroupMemberScope(
            UID: uid,
            GUID: groupGuid,
            scope: scope,
            onSuccess: { [weak self] response in
                print("✅ [CHANGE SCOPE] Success: \(response)")
                DispatchQueue.main.async {
                    self?.fetchGroupMembers() // Refresh members list
                }
            },
            onError: { [weak self] error in
                print("❌ [CHANGE SCOPE] Failed: \(error?.errorDescription ?? "Unknown error")")
                DispatchQueue.main.async {
                    self?.showAlert(title: "Error", message: error?.errorDescription ?? "Failed to update member role")
                }
            }
        )
    }
    
    private func showKickMemberConfirmation(member: GroupMember) {
        let memberName = member.name ?? member.uid ?? "this member"
        let alert = UIAlertController(
            title: "Kick Member",
            message: "Are you sure you want to kick \(memberName) from the group?",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Kick", style: .destructive) { [weak self] _ in
            self?.kickMember(member: member)
        })
        
        present(alert, animated: true)
    }
    
    private func kickMember(member: GroupMember) {
        guard let uid = member.uid else {
            showAlert(title: "Error", message: "Invalid member UID")
            return
        }
        
        print("🚫 [KICK MEMBER] Kicking member: \(uid)")
        CometChat.kickGroupMember(
            UID: uid,
            GUID: groupGuid,
            onSuccess: { [weak self] response in
                print("✅ [KICK MEMBER] Success: \(response)")
                DispatchQueue.main.async {
                    self?.fetchGroupMembers() // Refresh members list
                }
            },
            onError: { [weak self] error in
                print("❌ [KICK MEMBER] Failed: \(error?.errorDescription ?? "Unknown error")")
                DispatchQueue.main.async {
                    self?.showAlert(title: "Error", message: error?.errorDescription ?? "Failed to kick member")
                }
            }
        )
    }
    
    private func showTransferOwnershipConfirmation(member: GroupMember) {
        let memberName = member.name ?? member.uid ?? "this member"
        let alert = UIAlertController(
            title: "Transfer Ownership",
            message: "Are you sure you want to transfer group ownership to \(memberName)? You will no longer be the owner.",
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Transfer", style: .destructive) { [weak self] _ in
            self?.transferOwnership(member: member)
        })
        
        present(alert, animated: true)
    }
    
    private func transferOwnership(member: GroupMember) {
        guard let uid = member.uid else {
            showAlert(title: "Error", message: "Invalid member UID")
            return
        }
        
        print("👑 [TRANSFER OWNERSHIP] Transferring to: \(uid)")
        CometChat.transferGroupOwnership(
            UID: uid,
            GUID: groupGuid,
            onSuccess: { [weak self] response in
                print("✅ [TRANSFER OWNERSHIP] Success: \(response)")
                DispatchQueue.main.async {
                    // Refresh group info and members
                    self?.fetchGroupInfo()
                    self?.fetchGroupMembers()
                }
            },
            onError: { [weak self] error in
                print("❌ [TRANSFER OWNERSHIP] Failed: \(error?.errorDescription ?? "Unknown error")")
                DispatchQueue.main.async {
                    self?.showAlert(title: "Error", message: error?.errorDescription ?? "Failed to transfer ownership")
                }
            }
        )
    }
    
    private func leaveGroup() {
        CometChat.leaveGroup(
            GUID: groupGuid,
            onSuccess: { [weak self] _ in
                DispatchQueue.main.async {
                    self?.navigationController?.popToRootViewController(animated: true)
                }
            },
            onError: { [weak self] error in
                DispatchQueue.main.async {
                    self?.showAlert(title: "Error", message: error?.errorDescription ?? "Failed to leave group")
                }
            }
        )
    }
    
    private func deleteGroup() {
        CometChat.deleteGroup(
            GUID: groupGuid,
            onSuccess: { [weak self] _ in
                DispatchQueue.main.async {
                    self?.navigationController?.popToRootViewController(animated: true)
                }
            },
            onError: { [weak self] error in
                DispatchQueue.main.async {
                    self?.showAlert(title: "Error", message: error?.errorDescription ?? "Failed to delete group")
                }
            }
        )
    }
}

// MARK: - Avatar Helper Extension
extension GroupInfoViewController {
    static func createAvatarImage(text: String, size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { context in
            // Draw circle background
            let rect = CGRect(origin: .zero, size: CGSize(width: size, height: size))
            UIColor.systemGray4.setFill()
            context.cgContext.fillEllipse(in: rect)
            
            // Draw text
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: size * 0.45, weight: .semibold),
                .foregroundColor: UIColor.label
            ]
            let attributedString = NSAttributedString(string: text, attributes: attributes)
            let textSize = attributedString.size()
            let textRect = CGRect(
                x: (size - textSize.width) / 2,
                y: (size - textSize.height) / 2,
                width: textSize.width,
                height: textSize.height
            )
            attributedString.draw(in: textRect)
        }
    }
}

// MARK: - Add Group Members View Controller
class AddGroupMembersViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UISearchResultsUpdating {
    
    private let groupGuid: String
    private let existingMembers: [GroupMember]
    private var users: [User] = []
    private var filteredUsers: [User] = []
    private var selectedUsers: Set<String> = []
    
    private let tableView = UITableView()
    private let searchController = UISearchController(searchResultsController: nil)
    private let addButton = UIButton(type: .system)
    private var usersRequest: UsersRequest?
    
    init(groupGuid: String, existingMembers: [GroupMember]) {
        self.groupGuid = groupGuid
        self.existingMembers = existingMembers
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Add Members"
        view.backgroundColor = .systemBackground
        
        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancelTapped))
        
        setupTableView()
        setupSearchController()
        setupAddButton()
        fetchUsers()
    }
    
    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.allowsMultipleSelection = true
        view.addSubview(tableView)
    }
    
    private func setupSearchController() {
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = searchController
        definesPresentationContext = true
    }
    
    private func setupAddButton() {
        addButton.translatesAutoresizingMaskIntoConstraints = false
        addButton.setTitle("Add Members", for: .normal)
        addButton.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        addButton.setTitleColor(.white, for: .normal)
        addButton.setTitleColor(.white.withAlphaComponent(0.6), for: .disabled)
        addButton.backgroundColor = .systemBlue
        addButton.layer.cornerRadius = 12
        addButton.addTarget(self, action: #selector(addMembersTapped), for: .touchUpInside)
        addButton.isEnabled = false
        view.addSubview(addButton)
        
        // Setup constraints after both views are added to hierarchy
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: addButton.topAnchor, constant: -16),
            
            addButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            addButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            addButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            addButton.heightAnchor.constraint(equalToConstant: 50)
        ])
    }
    
    private func fetchUsers() {
        let currentUid = CometChat.getLoggedInUser()?.uid
        let existingUids = Set(existingMembers.map { $0.uid })
        
        usersRequest = UsersRequest.UsersRequestBuilder(limit: 100).build()
        
        usersRequest?.fetchNext(
            onSuccess: { [weak self] users in
                guard let self = self else { return }
                // Filter out current user and existing members
                self.users = users.filter {
                    $0.uid != currentUid && !existingUids.contains($0.uid)
                }
                self.filteredUsers = self.users
                
                DispatchQueue.main.async {
                    self.tableView.reloadData()
                }
            },
            onError: { error in
                print("Failed to fetch users: \(error?.errorDescription ?? "")")
            }
        )
    }
    
    @objc private func cancelTapped() {
        dismiss(animated: true)
    }
    
    @objc private func addMembersTapped() {
        guard !selectedUsers.isEmpty else { return }
        
        let groupMembers = selectedUsers.map { uid in
            GroupMember(UID: uid, groupMemberScope: .participant)
        }
        
        CometChat.addMembersToGroup(
            guid: groupGuid,
            groupMembers: groupMembers,
            bannedUIDs: nil,
            onSuccess: { [weak self] _ in
                DispatchQueue.main.async {
                    self?.dismiss(animated: true)
                }
            },
            onError: { [weak self] error in
                DispatchQueue.main.async {
                    let alert = UIAlertController(title: "Error", message: error?.errorDescription ?? "Failed to add members", preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    self?.present(alert, animated: true)
                }
            }
        )
    }
    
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
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return filteredUsers.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: "Cell")
        let user = filteredUsers[indexPath.row]
        let userName = user.name ?? user.uid ?? "Unknown"
        cell.textLabel?.text = userName
        cell.textLabel?.font = .systemFont(ofSize: 16)
        
        // Add avatar placeholder
        let avatarSize: CGFloat = 36
        let avatarImage = GroupInfoViewController.createAvatarImage(text: String(userName.prefix(1).uppercased()), size: avatarSize)
        cell.imageView?.image = avatarImage
        cell.imageView?.layer.cornerRadius = avatarSize / 2
        cell.imageView?.clipsToBounds = true
        
        if let uid = user.uid, selectedUsers.contains(uid) {
            cell.accessoryType = .checkmark
            cell.tintColor = .systemBlue
        } else {
            cell.accessoryType = .none
        }
        
        return cell
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        let user = filteredUsers[indexPath.row]
        guard let uid = user.uid else { return }
        
        if selectedUsers.contains(uid) {
            selectedUsers.remove(uid)
        } else {
            selectedUsers.insert(uid)
        }
        
        tableView.reloadRows(at: [indexPath], with: .none)
        let count = selectedUsers.count
        addButton.setTitle(count == 0 ? "Add Members" : "Add \(count) Member\(count == 1 ? "" : "s")", for: .normal)
        addButton.isEnabled = count > 0
        addButton.alpha = count > 0 ? 1.0 : 0.6
    }
}

// MARK: - UIImagePickerControllerDelegate
extension GroupInfoViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)
        
        // Get edited image if available, otherwise original
        if let editedImage = info[.editedImage] as? UIImage {
            uploadGroupAvatar(image: editedImage)
        } else if let originalImage = info[.originalImage] as? UIImage {
            uploadGroupAvatar(image: originalImage)
        }
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
}
