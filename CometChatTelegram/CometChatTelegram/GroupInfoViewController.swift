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
        // Modern spacing: account for larger avatar (44pt) + padding
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 68, bottom: 0, right: 0)
        // Use grouped style for card-like appearance
        tableView.separatorColor = .separator
        // Proper spacing between rows and sections
        tableView.sectionHeaderHeight = UITableView.automaticDimension
        tableView.estimatedSectionHeaderHeight = 40 // Increased for better prominence
        tableView.sectionFooterHeight = 0 // No footers for cleaner look
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 64 // Increased to account for better padding (14pt top + 14pt bottom + 36pt content ≈ 64pt)
        
        // Increased section spacing for better visual separation
        // This creates more breathing room between Group Info, Members, and Actions sections
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = 0 // Use default spacing
        }
        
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
            let iconSize: CGFloat = 100 // Larger size for better visual impact
            let iconRadius: CGFloat = 50
            let editButtonSize: CGFloat = 28
            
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
            
            // Edit icon button removed - group icon is not editable
            
            // Group initial label - larger font for bigger icon
            groupInitialLabel.translatesAutoresizingMaskIntoConstraints = false
            groupInitialLabel.font = .systemFont(ofSize: 36, weight: .bold)
            groupInitialLabel.textColor = .white
            groupInitialLabel.textAlignment = .center
            groupIconView.addSubview(groupInitialLabel)
            
            NSLayoutConstraint.activate([
                // Group image view fills icon
                groupImageView.topAnchor.constraint(equalTo: groupIconView.topAnchor),
                groupImageView.leadingAnchor.constraint(equalTo: groupIconView.leadingAnchor),
                groupImageView.trailingAnchor.constraint(equalTo: groupIconView.trailingAnchor),
                groupImageView.bottomAnchor.constraint(equalTo: groupIconView.bottomAnchor),
                
                // Initial label centered in icon
                groupInitialLabel.centerXAnchor.constraint(equalTo: groupIconView.centerXAnchor),
                groupInitialLabel.centerYAnchor.constraint(equalTo: groupIconView.centerYAnchor)
            ])
        }
    }
    
    // Create custom header view for Group Info section - Modern, clean design
    private func createGroupInfoHeaderView() -> UIView {
        let headerView = UIView()
        headerView.backgroundColor = .clear
        
        // Container for header content with proper spacing
        let contentContainer = UIView()
        contentContainer.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(contentContainer)
        
        // Remove icon view from previous superview if it exists
        groupIconView.removeFromSuperview()
        
        // Setup icon view with shadow
        setupGroupIconView()
        contentContainer.addSubview(groupIconView)
        
        // Add subtle shadow to group icon
        groupIconView.layer.shadowColor = UIColor.black.cgColor
        groupIconView.layer.shadowOffset = CGSize(width: 0, height: 2)
        groupIconView.layer.shadowRadius = 8
        groupIconView.layer.shadowOpacity = 0.1
        
        // Update icon content
        updateGroupIcon()
        
        // Group name label - not editable, no pencil icon
        let nameContainerView = UIView()
        nameContainerView.translatesAutoresizingMaskIntoConstraints = false
        nameContainerView.isUserInteractionEnabled = false // Not editable
        contentContainer.addSubview(nameContainerView)
        
        groupNameLabel.translatesAutoresizingMaskIntoConstraints = false
        groupNameLabel.font = .systemFont(ofSize: 24, weight: .bold)
        groupNameLabel.textColor = .label
        groupNameLabel.textAlignment = .center
        groupNameLabel.text = group?.name ?? "Loading..."
        nameContainerView.addSubview(groupNameLabel)
        
        // Member count subtitle - smaller, lighter, more secondary
        let memberCountLabel = UILabel()
        memberCountLabel.translatesAutoresizingMaskIntoConstraints = false
        memberCountLabel.font = .systemFont(ofSize: 13, weight: .regular) // Reduced from 15pt for better hierarchy
        memberCountLabel.textColor = .secondaryLabel
        memberCountLabel.textAlignment = .center
        let memberCount = group?.membersCount ?? members.count
        memberCountLabel.text = "\(memberCount) member\(memberCount == 1 ? "" : "s")"
        contentContainer.addSubview(memberCountLabel)
        
        NSLayoutConstraint.activate([
            // Content container centered with generous padding
            contentContainer.centerXAnchor.constraint(equalTo: headerView.centerXAnchor),
            contentContainer.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 32),
            contentContainer.leadingAnchor.constraint(greaterThanOrEqualTo: headerView.leadingAnchor, constant: 20),
            contentContainer.trailingAnchor.constraint(lessThanOrEqualTo: headerView.trailingAnchor, constant: -20),
            contentContainer.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -24),
            
            // Icon view at top, centered horizontally, larger size
            groupIconView.centerXAnchor.constraint(equalTo: contentContainer.centerXAnchor),
            groupIconView.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            groupIconView.widthAnchor.constraint(equalToConstant: 100),
            groupIconView.heightAnchor.constraint(equalToConstant: 100),
            
            // Name container below icon with proper spacing
            nameContainerView.centerXAnchor.constraint(equalTo: contentContainer.centerXAnchor),
            nameContainerView.topAnchor.constraint(equalTo: groupIconView.bottomAnchor, constant: 20),
            nameContainerView.leadingAnchor.constraint(greaterThanOrEqualTo: contentContainer.leadingAnchor),
            nameContainerView.trailingAnchor.constraint(lessThanOrEqualTo: contentContainer.trailingAnchor),
            
            // Group name label - centered, no edit button
            groupNameLabel.centerXAnchor.constraint(equalTo: nameContainerView.centerXAnchor),
            groupNameLabel.centerYAnchor.constraint(equalTo: nameContainerView.centerYAnchor),
            groupNameLabel.leadingAnchor.constraint(greaterThanOrEqualTo: nameContainerView.leadingAnchor, constant: 16),
            groupNameLabel.trailingAnchor.constraint(lessThanOrEqualTo: nameContainerView.trailingAnchor, constant: -16),
            
            // Member count label below name with increased spacing for better visual hierarchy
            // 18pt spacing matches iOS Settings / Telegram spacing patterns
            memberCountLabel.centerXAnchor.constraint(equalTo: contentContainer.centerXAnchor),
            memberCountLabel.topAnchor.constraint(equalTo: nameContainerView.bottomAnchor, constant: 18),
            memberCountLabel.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor)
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
                    guard let self = self, let user = user, let userUid = user.uid else { return }
                    self.memberUsers[userUid] = user
                    // Reload the specific row if visible
                    if let index = self.members.firstIndex(where: { $0.uid == userUid }) {
                        let indexPath = IndexPath(row: index, section: 1)
                        if let cell = self.tableView.cellForRow(at: indexPath),
                           let avatarImageView = cell.contentView.subviews.first(where: { $0.tag == 998 }) as? UIImageView {
                            // Update avatar for this cell using custom image view
                            let memberName = user.name ?? self.members[index].name ?? "Unknown"
                            self.updateCellAvatar(cell: cell, avatarImageView: avatarImageView, member: self.members[index], memberName: memberName)
                        }
                    }
                }
            }, onError: { [uid] error in
                print("⚠️ [MEMBER AVATAR] Failed to fetch user \(uid): \(error?.errorDescription ?? "Unknown error")")
            })
        }
    }
    
    private func updateCellAvatar(cell: UITableViewCell, avatarImageView: UIImageView, member: GroupMember, memberName: String) {
        let avatarSize: CGFloat = 44 // Larger avatar for better visibility
        
        // Get user from cache - use whatever URL comes from server
        if let uid = member.uid, let user = memberUsers[uid], let avatarUrl = user.avatar, !avatarUrl.isEmpty {
            // Try to load as URL first
            if let url = URL(string: avatarUrl) {
                loadMemberAvatar(url: url, imageView: avatarImageView, memberName: memberName, size: avatarSize)
                return
            } else if FileManager.default.fileExists(atPath: avatarUrl) {
                // Try as local file path
                if let image = UIImage(contentsOfFile: avatarUrl) {
                    avatarImageView.image = image
                    return
                }
            }
        }
        
        // Fallback to initial
        let avatarImage = GroupInfoViewController.createAvatarImage(text: String(memberName.prefix(1).uppercased()), size: avatarSize)
        avatarImageView.image = avatarImage
        // Re-apply frame after setting image to ensure size is maintained
        cell.imageView?.frame = CGRect(x: 16, y: (cell.contentView.bounds.height - avatarSize) / 2, width: avatarSize, height: avatarSize)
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
        
        // Load group icon if available - use whatever URL comes from server
        if let iconUrl = group.icon, !iconUrl.isEmpty {
            // Try to load as URL first
            if let url = URL(string: iconUrl) {
                loadGroupIcon(from: url)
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
        
        // Edit button removed - group icon is not editable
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
    
    // MARK: - Helper: Create Role Badge
    
    /// Creates a modern role badge view with rounded corners and background color (for accessory view)
    private func createRoleBadge(text: String, textColor: UIColor, backgroundColor: UIColor) -> UIView {
        let containerView = UIView()
        containerView.translatesAutoresizingMaskIntoConstraints = false
        
        let badgeLabel = UILabel()
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeLabel.text = text
        badgeLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        badgeLabel.textColor = textColor
        badgeLabel.textAlignment = .center
        
        containerView.addSubview(badgeLabel)
        containerView.backgroundColor = backgroundColor
        containerView.layer.cornerRadius = 8
        containerView.clipsToBounds = true
        
        NSLayoutConstraint.activate([
            badgeLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 4),
            badgeLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 8),
            badgeLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -8),
            badgeLabel.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -4),
            containerView.heightAnchor.constraint(equalToConstant: 24)
        ])
        
        return containerView
    }
    
    /// Creates a compact inline role badge for use next to member name
    /// Smaller, more subtle design that sits inline with text
    private func createInlineRoleBadge(text: String, textColor: UIColor, backgroundColor: UIColor) -> UIView {
        let containerView = UIView()
        containerView.translatesAutoresizingMaskIntoConstraints = false
        
        let badgeLabel = UILabel()
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeLabel.text = text
        badgeLabel.font = .systemFont(ofSize: 11, weight: .medium) // Slightly smaller for inline use
        badgeLabel.textColor = textColor
        badgeLabel.textAlignment = .center
        
        containerView.addSubview(badgeLabel)
        containerView.backgroundColor = backgroundColor
        containerView.layer.cornerRadius = 6 // Slightly smaller radius for compact badge
        containerView.clipsToBounds = true
        
        // Compact padding for inline badge
        NSLayoutConstraint.activate([
            badgeLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 3),
            badgeLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 6),
            badgeLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -6),
            badgeLabel.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -3),
            containerView.heightAnchor.constraint(equalToConstant: 20) // Compact height
        ])
        
        return containerView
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
        // Return nil to use custom header views (handled in Delegate)
        return nil
    }
    
    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        // Remove footer - member count is now in header subtitle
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
            
        case 1: // Members - Modern card-style design with inline admin badge
            if indexPath.row < members.count {
                let member = members[indexPath.row]
                let memberName = member.name ?? member.uid ?? "Unknown"
                
                // Clear default textLabel to build custom layout
                cell.textLabel?.text = nil
                cell.detailTextLabel?.text = nil
                cell.accessoryView = nil
                cell.accessoryType = .none
                cell.imageView?.image = nil // Clear system imageView to prevent interference
                
                // Remove any existing custom views from contentView
                cell.contentView.subviews.forEach { subview in
                    if subview.tag == 999 || subview.tag == 998 { // Tag custom views for easy removal
                        subview.removeFromSuperview()
                    }
                }
                
                // Create custom avatar image view with fixed size (not using cell.imageView)
                let avatarSize: CGFloat = 44
                let avatarImageView = UIImageView()
                avatarImageView.translatesAutoresizingMaskIntoConstraints = false
                avatarImageView.contentMode = .scaleAspectFill
                avatarImageView.clipsToBounds = true
                avatarImageView.layer.cornerRadius = avatarSize / 2
                avatarImageView.tag = 998 // Tag for easy removal
                cell.contentView.addSubview(avatarImageView)
                
                // Create horizontal stack view for name + badge
                let nameStackView = UIStackView()
                nameStackView.translatesAutoresizingMaskIntoConstraints = false
                nameStackView.axis = .horizontal
                nameStackView.alignment = .center
                nameStackView.spacing = 8 // Spacing between name and badge
                nameStackView.tag = 999
                cell.contentView.addSubview(nameStackView)
                
                // Name label
                let nameLabel = UILabel()
                nameLabel.translatesAutoresizingMaskIntoConstraints = false
                nameLabel.text = memberName
                nameLabel.font = .systemFont(ofSize: 17, weight: .regular)
                nameLabel.textColor = .label
                nameLabel.numberOfLines = 1
                nameStackView.addArrangedSubview(nameLabel)
                
                // Determine role and styling
                var roleText = ""
                var roleColor: UIColor = .secondaryLabel
                var roleBackgroundColor: UIColor = .systemGray6
                
                // Determine role - Owner shows as Admin
                if group?.owner == member.uid {
                    roleText = "Admin" // Owner displayed as Admin
                    roleColor = .systemBlue
                    roleBackgroundColor = UIColor.systemBlue.withAlphaComponent(0.15)
                } else if member.scope == .admin {
                    roleText = "Admin"
                    roleColor = .systemBlue
                    roleBackgroundColor = UIColor.systemBlue.withAlphaComponent(0.15)
                } else if member.scope == .moderator {
                    roleText = "Moderator"
                    roleColor = .systemPurple
                    roleBackgroundColor = UIColor.systemPurple.withAlphaComponent(0.15)
                }
                
                // Add badge to stack view if role exists
                if !roleText.isEmpty {
                    let badgeView = createInlineRoleBadge(text: roleText, textColor: roleColor, backgroundColor: roleBackgroundColor)
                    nameStackView.addArrangedSubview(badgeView)
                }
                
                // Add spacer to push content left (accounting for avatar on left)
                let spacerView = UIView()
                spacerView.translatesAutoresizingMaskIntoConstraints = false
                spacerView.setContentHuggingPriority(.defaultLow, for: .horizontal)
                nameStackView.addArrangedSubview(spacerView)
                
                // Layout constraints for avatar - fixed size, won't resize on selection
                NSLayoutConstraint.activate([
                    avatarImageView.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 16),
                    avatarImageView.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
                    avatarImageView.widthAnchor.constraint(equalToConstant: avatarSize),
                    avatarImageView.heightAnchor.constraint(equalToConstant: avatarSize)
                ])
                
                // Layout constraints - align with avatar (68pt from left = 16pt margin + 44pt avatar + 8pt spacing)
                // Improved vertical padding (14pt top/bottom) for better touch targets and visual breathing room
                NSLayoutConstraint.activate([
                    nameStackView.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 68),
                    nameStackView.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -16),
                    nameStackView.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
                    nameStackView.topAnchor.constraint(greaterThanOrEqualTo: cell.contentView.topAnchor, constant: 14),
                    nameStackView.bottomAnchor.constraint(lessThanOrEqualTo: cell.contentView.bottomAnchor, constant: -14)
                ])
                
                cell.selectionStyle = .default
                cell.backgroundColor = .secondarySystemGroupedBackground
                
                // Proper spacing between member rows - ensure consistent separator inset
                cell.separatorInset = UIEdgeInsets(top: 0, left: 68, bottom: 0, right: 0)
                
                // Load member avatar into custom image view
                updateCellAvatar(cell: cell, avatarImageView: avatarImageView, member: member, memberName: memberName)
            } else {
                // Fallback if members array is empty but we have a count
                cell.textLabel?.text = members.isEmpty ? "No members" : "Loading members..."
                cell.textLabel?.textColor = .secondaryLabel
                cell.textLabel?.font = .systemFont(ofSize: 16)
                cell.detailTextLabel?.text = nil
                cell.imageView?.image = nil
                cell.accessoryView = nil
                cell.selectionStyle = .none
                cell.backgroundColor = .secondarySystemGroupedBackground
            }
            
        case 2: // Actions - Modern card-style design with clear visual hierarchy
            cell.textLabel?.font = .systemFont(ofSize: 17, weight: .regular)
            cell.imageView?.image = nil // Clear any previous image
            cell.backgroundColor = .secondarySystemGroupedBackground
            cell.selectionStyle = .default
            
            if isAdmin {
                switch indexPath.row {
                case 0: // Add Members - Primary action
                    cell.textLabel?.text = "Add Members"
                    cell.textLabel?.textColor = .label
                    if let icon = UIImage(systemName: "person.badge.plus") {
                        cell.imageView?.image = icon
                        cell.imageView?.tintColor = .systemBlue
                    }
                    cell.accessoryType = .disclosureIndicator
                    cell.accessoryView = nil
                case 1: // Leave Group - Warning action
                    cell.textLabel?.text = "Leave Group"
                    cell.textLabel?.textColor = .systemOrange
                    if let icon = UIImage(systemName: "rectangle.portrait.and.arrow.right") {
                        cell.imageView?.image = icon
                        cell.imageView?.tintColor = .systemOrange
                    }
                    cell.accessoryType = .none
                    cell.accessoryView = nil
                case 2: // Delete Group - Destructive action
                    cell.textLabel?.text = "Delete Group"
                    cell.textLabel?.textColor = .systemRed
                    if let icon = UIImage(systemName: "trash") {
                        cell.imageView?.image = icon
                        cell.imageView?.tintColor = .systemRed
                    }
                    cell.accessoryType = .none
                    cell.accessoryView = nil
                default:
                    break
                }
            } else {
                // Leave Group - Warning action
                cell.textLabel?.text = "Leave Group"
                cell.textLabel?.textColor = .systemOrange
                if let icon = UIImage(systemName: "rectangle.portrait.and.arrow.right") {
                    cell.imageView?.image = icon
                    cell.imageView?.tintColor = .systemOrange
                }
                cell.accessoryType = .none
                cell.accessoryView = nil
            }
            
        default:
            break
        }
        
        return cell
    }
}

// MARK: - UITableViewDelegate
extension GroupInfoViewController: UITableViewDelegate {
    
    // Custom section headers for all sections
    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        // Section 0 (Group Info) uses custom header view with avatar and name
        if section == 0 {
            return createGroupInfoHeaderView()
        }
        
        // Create custom header view for Members and Actions sections
        let headerView = UIView()
        headerView.backgroundColor = .clear
        
        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold) // Prominent but not overwhelming
        titleLabel.textColor = .secondaryLabel
        titleLabel.text = section == 1 ? "MEMBERS" : "ACTIONS"
        
        headerView.addSubview(titleLabel)
        
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -20),
            titleLabel.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 12), // Generous top padding
            titleLabel.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -4) // Bottom padding
        ])
        
        return headerView
    }
    
    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return UITableView.automaticDimension // All headers use automatic dimension
    }
    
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
