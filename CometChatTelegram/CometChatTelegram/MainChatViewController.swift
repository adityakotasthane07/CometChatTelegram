//
//  MainChatViewController.swift
//  CometChatTelegram
//
//  Created by Aditya
//


import UIKit
import CometChatSDK

class MainChatViewController: UIViewController,
                              UITableViewDataSource,
                              UITableViewDelegate,
                              CometChatMessageDelegate {
    
    private let tableView = UITableView()
    private let messageInputContainer = UIView()
    private let messageTextView = UITextView()
    private let mediaButton = UIButton(type: .system)
    private let sendButton = UIButton(type: .system)
    private var inputContainerHeightConstraint: NSLayoutConstraint!
    
    // Reply preview - appears above input bar when replying
    private let replyPreviewView = ReplyPreviewView()
    private var replyPreviewHeightConstraint: NSLayoutConstraint!
    private var replyPreviewBottomConstraint: NSLayoutConstraint!
    
    private let receiverUid: String?
    public let receiverGuid: String?
    private let receiverName: String
    public let receiverType: CometChat.ReceiverType
    private let listenerId: String
    
    private var messages: [BaseMessage] = []
    private var messagesRequest: MessagesRequest?
    private var bottomConstraint: NSLayoutConstraint!
    private var replyCounts: [Int: Int] = [:] // messageId -> reply count
    private var messageBeingEdited: TextMessage? // Track message being edited
    private var messageBeingRepliedTo: BaseMessage? // Track message being replied to
    private var deletedMessageIds: Set<Int> = [] // Track locally deleted message IDs
    private var readReceipts: [Int: [User]] = [:] // messageId -> array of users who read the message
    private var latestOutgoingMessageId: Int? // Cached latest outgoing message ID for performance
    
    // Mention feature - only for group chats
    private var groupMembers: [User] = [] // Cached group members for mention autocomplete
    private var mentionAutocompleteView: UITableView?
    private var mentionAutocompleteHeightConstraint: NSLayoutConstraint?
    private var currentMentionQuery: String = ""
    private var mentionStartIndex: Int = 0 // Position of "@" in text
    private var isShowingMentionAutocomplete: Bool = false
    private var groupMembersRequest: GroupMembersRequest? // Store request to prevent deallocation
    
    // Empty state view
    private let emptyStateView = UIView()
    private let emptyStateLabel = UILabel()
    private let emptyStateNameLabel = UILabel()
    
    // MARK: - Init
    
    // Init for user chat
    init(receiverUid: String, receiverName: String) {
        self.receiverUid = receiverUid
        self.receiverGuid = nil
        self.receiverName = receiverName
        self.receiverType = .user
        self.listenerId = "chat-user-\(receiverUid)"
        super.init(nibName: nil, bundle: nil)
    }
    
    // Init for group chat
    init(receiverGuid: String, receiverName: String) {
        self.receiverUid = nil
        self.receiverGuid = receiverGuid
        self.receiverName = receiverName
        self.receiverType = .group
        self.listenerId = "chat-group-\(receiverGuid)"
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Lifecycle
    
    // Navigation bar avatar components
    private let navAvatarImageView = UIImageView()
    private let navAvatarLabel = UILabel()
    private let navAvatarContainer = UIView()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        setupNavigationTitleView()
        // Estimated height for better performance - average of text/media/file messages
        tableView.estimatedRowHeight = 100
        tableView.rowHeight = UITableView.automaticDimension
        tableView.separatorStyle = .none
        tableView.contentInsetAdjustmentBehavior = .never
        setupInputBar()
        setupTableView()
        setupEmptyState()
        setupGroupInfoButton() // Add info button for groups
        
        // Fetch group members for mention autocomplete (only for group chats)
        if receiverType == .group {
            print("🔍 [MENTIONS DEBUG] Setting up mentions for group chat")
            fetchGroupMembersForMentions()
        } else {
            print("🔍 [MENTIONS DEBUG] Not a group chat, mentions disabled")
        }
        
        fetchMessageHistory()
        
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        view.addGestureRecognizer(tap)
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Always refetch messages when coming back to ensure deleted messages are filtered out
        // This ensures consistency with the server state
        fetchMessageHistory()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        CometChat.addMessageListener(listenerId, self)
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Update text view height when view layout changes
        if !messageTextView.text.isEmpty {
            updateInputContainerHeight()
        }
    }
    
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        CometChat.removeMessageListener(listenerId)
    }
    
    // MARK: - Navigation Title Setup
    
    private func setupNavigationTitleView() {
        let titleView = UIView()
        titleView.translatesAutoresizingMaskIntoConstraints = false
        
        // Avatar container
        navAvatarContainer.translatesAutoresizingMaskIntoConstraints = false
        navAvatarContainer.backgroundColor = receiverType == .user ? .systemBlue : .systemGreen
        navAvatarContainer.layer.cornerRadius = 16
        navAvatarContainer.clipsToBounds = true
        titleView.addSubview(navAvatarContainer)
        
        // Avatar image view
        navAvatarImageView.translatesAutoresizingMaskIntoConstraints = false
        navAvatarImageView.contentMode = .scaleAspectFill
        navAvatarImageView.clipsToBounds = true
        navAvatarImageView.layer.cornerRadius = 16
        navAvatarImageView.isHidden = true
        navAvatarContainer.addSubview(navAvatarImageView)
        
        // Avatar label (initials)
        navAvatarLabel.translatesAutoresizingMaskIntoConstraints = false
        navAvatarLabel.textColor = .white
        navAvatarLabel.font = .boldSystemFont(ofSize: 14)
        navAvatarLabel.textAlignment = .center
        navAvatarContainer.addSubview(navAvatarLabel)
        
        // Name and status stack
        let nameLabel = UILabel()
        nameLabel.text = receiverName
        nameLabel.font = .boldSystemFont(ofSize: 17)
        
        let statusLabel = UILabel()
        if receiverType == .user {
            statusLabel.text = "online"
            statusLabel.textColor = .systemGreen
        } else {
            statusLabel.text = "Group"
            statusLabel.textColor = .secondaryLabel
        }
        statusLabel.font = .systemFont(ofSize: 12)
        
        let stack = UIStackView(arrangedSubviews: [nameLabel, statusLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 2
        titleView.addSubview(stack)
        
        stack.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            // Title view width (constrain to reasonable max width)
            titleView.widthAnchor.constraint(lessThanOrEqualToConstant: 250),
            
            // Avatar container
            navAvatarContainer.leadingAnchor.constraint(equalTo: titleView.leadingAnchor),
            navAvatarContainer.centerYAnchor.constraint(equalTo: titleView.centerYAnchor),
            navAvatarContainer.widthAnchor.constraint(equalToConstant: 32),
            navAvatarContainer.heightAnchor.constraint(equalToConstant: 32),
            
            // Avatar image view
            navAvatarImageView.topAnchor.constraint(equalTo: navAvatarContainer.topAnchor),
            navAvatarImageView.leadingAnchor.constraint(equalTo: navAvatarContainer.leadingAnchor),
            navAvatarImageView.trailingAnchor.constraint(equalTo: navAvatarContainer.trailingAnchor),
            navAvatarImageView.bottomAnchor.constraint(equalTo: navAvatarContainer.bottomAnchor),
            
            // Avatar label
            navAvatarLabel.centerXAnchor.constraint(equalTo: navAvatarContainer.centerXAnchor),
            navAvatarLabel.centerYAnchor.constraint(equalTo: navAvatarContainer.centerYAnchor),
            
            // Stack (name + status)
            stack.leadingAnchor.constraint(equalTo: navAvatarContainer.trailingAnchor, constant: 8),
            stack.centerYAnchor.constraint(equalTo: titleView.centerYAnchor),
            stack.trailingAnchor.constraint(equalTo: titleView.trailingAnchor)
        ])
        
        navigationItem.titleView = titleView
        
        // Load avatar
        loadNavigationAvatar()
    }
    
    private func loadNavigationAvatar() {
        // Set initials first
        let initials = String(receiverName.prefix(1).uppercased())
        navAvatarLabel.text = initials
        navAvatarLabel.isHidden = false
        navAvatarImageView.isHidden = true
        
        var avatarUrl: String?
        
        if receiverType == .user, let uid = receiverUid {
            // Fetch user to get avatar
            CometChat.getUser(UID: uid, onSuccess: { [weak self] user in
                DispatchQueue.main.async {
                    self?.loadAvatarImage(from: user?.avatar, isUser: true)
                }
            }, onError: { _ in
                // Keep initials
            })
        } else if receiverType == .group, let guid = receiverGuid {
            // Fetch group to get icon
            CometChat.getGroup(GUID: guid, onSuccess: { [weak self] group in
                DispatchQueue.main.async {
                    self?.loadAvatarImage(from: group.icon, isUser: false)
                }
            }, onError: { _ in
                // Keep initials
            })
        }
    }
    
    private func loadAvatarImage(from avatarUrl: String?, isUser: Bool) {
        guard let avatarUrl = avatarUrl, !avatarUrl.isEmpty else {
            // No avatar URL, keep initials
            return
        }
        
        // Try to load as URL - use whatever comes from server
        if let url = URL(string: avatarUrl) {
            URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
                guard let self = self,
                      let data = data,
                      error == nil,
                      let image = UIImage(data: data) else {
                    return
                }
                
                DispatchQueue.main.async {
                    self.navAvatarImageView.image = image
                    self.navAvatarImageView.isHidden = false
                    self.navAvatarLabel.isHidden = true
                    self.navAvatarContainer.backgroundColor = .clear
                }
            }.resume()
        } else if FileManager.default.fileExists(atPath: avatarUrl) {
            // Try as local file path
            if let image = UIImage(contentsOfFile: avatarUrl) {
                navAvatarImageView.image = image
                navAvatarImageView.isHidden = false
                navAvatarLabel.isHidden = true
                navAvatarContainer.backgroundColor = .clear
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func isMessageForThisConversation(_ message: BaseMessage) -> Bool {
        if receiverType == .user {
            // For user chat, check if receiverUid matches or sender is the receiver
            return (message.receiverUid == receiverUid) || (message.sender?.uid == receiverUid)
        } else {
            // For group chat, check if receiver is a Group with matching GUID
            if let group = message.receiver as? Group {
                return group.guid == receiverGuid
            }
            // Fallback: check receiverUid (some SDK versions use this for groups)
            return message.receiverUid == receiverGuid || message.receiverUid.isEmpty
        }
    }
    
    private func createTextMessage(text: String) -> TextMessage {
        // Parse and format mentions in the text (for group chats)
        let formattedText: String
        if receiverType == .group {
            formattedText = formatMentionsInText(text)
        } else {
            formattedText = text
        }
        
        let textMessage: TextMessage
        if let uid = receiverUid {
            textMessage = TextMessage(receiverUid: uid, text: formattedText, receiverType: .user)
        } else if let guid = receiverGuid {
            textMessage = TextMessage(receiverUid: guid, text: formattedText, receiverType: .group)
        } else {
            fatalError("No receiver UID or GUID available")
        }
        
        // If replying to a message, set the quoted message reference
        if let repliedToMessage = messageBeingRepliedTo {
            textMessage.quotedMessageId = repliedToMessage.id
            textMessage.quotedMessage = repliedToMessage
        }
        
        return textMessage
    }
    
    private func createMediaMessage(fileURL: String, messageType: CometChat.MessageType) -> MediaMessage {
        if let uid = receiverUid {
            return MediaMessage(receiverUid: uid, fileurl: fileURL, messageType: messageType, receiverType: .user)
        } else if let guid = receiverGuid {
            return MediaMessage(receiverUid: guid, fileurl: fileURL, messageType: messageType, receiverType: .group)
        } else {
            fatalError("No receiver UID or GUID available")
        }
    }
    
    // MARK: - Fetch History
    
    private func fetchMessageHistory() {
        let builder = MessagesRequest.MessageRequestBuilder()
            .set(limit: 50)
            .has(reactions: true)
            .hideReplies(hide: true)
            .hideDeletedMessages(hide: true)
        
        // Set receiver based on type
        if let uid = receiverUid {
            builder.set(uid: uid)
        } else if let guid = receiverGuid {
            builder.set(guid: guid)
        } else {
            print("❌ [DEBUG] No receiver UID or GUID available")
            return
        }
        
        messagesRequest = builder.build()
        
        let receiverInfo = receiverUid != nil ? "receiverUid: \(receiverUid!)" : "receiverGuid: \(receiverGuid!)"
        print("🔍 [DEBUG] Fetching messages for \(receiverType == .user ? "user" : "group") chat with \(receiverInfo)")
        
        messagesRequest?.fetchPrevious(
            onSuccess: { [weak self] (messages: [BaseMessage]?) in
                guard let self = self, let messages = messages else { return }
                
                print("🔍 [DEBUG] Fetched \(messages.count) messages from server")
                
                // Debug: Log all fetched messages with full details
                for (index, message) in messages.enumerated() {
                    let messageType: String
                    var typeDetails = ""
                    
                    if let textMessage = message as? TextMessage {
                        messageType = "TextMessage"
                        typeDetails = " [Text: '\(textMessage.text.prefix(50))']"
                    } else if let mediaMessage = message as? MediaMessage {
                        messageType = "MediaMessage"
                        typeDetails = " [Media: \(mediaMessage.attachment?.fileUrl ?? "no URL"), Type: \(mediaMessage.attachment?.fileExtension ?? "unknown")]"
                    } else if let customMessage = message as? CustomMessage {
                        messageType = "CustomMessage"
                        typeDetails = " [Custom Type: \(customMessage.type)]"
                    } else {
                        messageType = "BaseMessage"
                        // Try to get more info about the base message
                        // Use raw message data instead of enum properties to avoid crashes
                        if let rawMessage = message.rawMessage {
                            let categoryRaw = rawMessage["category"] as? String ?? "unknown"
                            let typeRaw = rawMessage["type"] as? String ?? "unknown"
                            typeDetails = " [Category: \(categoryRaw), Type: \(typeRaw)]"
                        } else {
                            // Fallback: try to convert enums safely
                            let categoryString = String(describing: message.messageCategory)
                            let typeString = String(describing: message.messageType)
                            typeDetails = " [Category: \(categoryString), Type: \(typeString)]"
                        }
                    }
                    
                    let deletedInfo = message.deletedAt > 0 ? " ⚠️ [DELETED at \(message.deletedAt)]" : ""
                    let senderInfo = " [Sender: \(message.sender?.uid ?? "unknown")]"
                    let sentAtInfo = " [SentAt: \(message.sentAt)]"
                    
                    print("🔍 [DEBUG] Message \(index + 1)/\(messages.count): ID=\(message.id), Type=\(messageType), deletedAt=\(message.deletedAt)\(deletedInfo)\(typeDetails)\(senderInfo)\(sentAtInfo)")
                    
                    // Additional check: log the actual class name
                    print("🔍 [DEBUG]   -> Actual class: \(String(describing: type(of: message)))")
                    
                    // Check raw message data if available
                    if let rawMessage = message.rawMessage {
                        print("🔍 [DEBUG]   -> Raw message keys: \(rawMessage.keys.joined(separator: ", "))")
                        if let deletedAtRaw = rawMessage["deletedAt"] {
                            print("🔍 [DEBUG]   -> Raw deletedAt value: \(deletedAtRaw)")
                        }
                        if let categoryRaw = rawMessage["category"] {
                            print("🔍 [DEBUG]   -> Raw category: \(categoryRaw)")
                        }
                        if let typeRaw = rawMessage["type"] {
                            print("🔍 [DEBUG]   -> Raw type: \(typeRaw)")
                        }
                    }
                }
                
                DispatchQueue.main.async {
                    // Additional client-side filtering for empty text messages (safety check)
                    let filteredMessages = messages.filter { message in
                        // CRITICAL: Filter out messages that were locally deleted (even if server returns them)
                        if self.deletedMessageIds.contains(message.id) {
                            print("⚠️ [DEBUG] Filtering out locally deleted message: ID=\(message.id) (was deleted in this session)")
                            return false
                        }
                        
                        // Filter out deleted messages (client-side safety check)
                        if message.deletedAt > 0 {
                            print("⚠️ [DEBUG] Filtering out deleted message: ID=\(message.id), deletedAt=\(message.deletedAt)")
                            return false
                        }
                        
                        // Filter out ActionMessages (system messages like "user joined", "message deleted", etc.)
                        // These have category "action" and shouldn't be displayed in chat
                        if message is ActionMessage {
                            print("⚠️ [DEBUG] Filtering out ActionMessage (system message): ID=\(message.id)")
                            return false
                        }
                        
                        // Also check raw message category as fallback
                        if let rawMessage = message.rawMessage,
                           let category = rawMessage["category"] as? String,
                           category == "action" {
                            print("⚠️ [DEBUG] Filtering out ActionMessage (system message via raw category): ID=\(message.id)")
                            return false
                        }
                        
                        // Note: messageCategory and messageType are enums, not strings
                        // We rely on deletedAt > 0 to identify deleted messages
                        
                        if let textMessage = message as? TextMessage {
                            // Filter out messages with empty/whitespace text
                            let text = textMessage.text.trimmingCharacters(in: .whitespacesAndNewlines)
                            if text.isEmpty {
                                print("⚠️ [DEBUG] Filtering out empty text message: ID=\(textMessage.id)")
                                return false
                            }
                            return true
                        }
                        
                        // For media messages, check if they're actually deleted
                        if let mediaMessage = message as? MediaMessage {
                            // Check if media message has any indication it's deleted
                            if mediaMessage.deletedAt > 0 {
                                print("⚠️ [DEBUG] Filtering out deleted media message: ID=\(mediaMessage.id), deletedAt=\(mediaMessage.deletedAt)")
                                return false
                            }
                        }
                        
                        // For non-text messages, keep them (they might be media, custom, etc.)
                        return true
                    }
                    
                    print("🔍 [DEBUG] After filtering: \(filteredMessages.count) messages (filtered out \(messages.count - filteredMessages.count))")
                    
                    self.messages = filteredMessages.sorted {
                        $0.sentAt < $1.sentAt
                    }
                    
                    // Debug: Log final messages that will be displayed
                    print("🔍 [DEBUG] Final messages to display (\(self.messages.count)):")
                    for (index, message) in self.messages.enumerated() {
                        let messageType: String
                        if message is TextMessage {
                            messageType = "TextMessage"
                        } else if message is MediaMessage {
                            messageType = "MediaMessage"
                        } else if message is CustomMessage {
                            messageType = "CustomMessage"
                        } else {
                            messageType = "BaseMessage"
                        }
                        let mediaInfo = (message as? MediaMessage).map { " [Media: \($0.attachment?.fileUrl ?? "no URL")]" } ?? ""
                        print("🔍 [DEBUG] Display \(index + 1): ID=\(message.id), Type=\(messageType)\(mediaInfo)")
                    }
                    
                    // Fetch reply counts for all messages
                    self.fetchReplyCounts(for: self.messages)
                    
                    // Update latest outgoing message cache
                    self.updateLatestOutgoingMessageId()
                    
                    // Update seen indicator when read receipts arrive
                    self.updateSeenIndicatorsForVisibleCells()
                    
                    // Update empty state visibility
                    self.updateEmptyStateVisibility()
                    
                    self.tableView.reloadData()
                    self.tableView.layoutIfNeeded()
                    self.scrollToBottom()
                }
            },
            onError: { error in
                print("Message fetch failed: \(error?.errorDescription ?? "")")
            }
        )
    }
    
    private func setupEmptyState() {
        emptyStateView.translatesAutoresizingMaskIntoConstraints = false
        emptyStateView.isHidden = true
        view.addSubview(emptyStateView)
        
        emptyStateNameLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyStateNameLabel.text = receiverName
        emptyStateNameLabel.font = .boldSystemFont(ofSize: 24)
        emptyStateNameLabel.textColor = .label
        emptyStateNameLabel.textAlignment = .center
        emptyStateView.addSubview(emptyStateNameLabel)
        
        emptyStateLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyStateLabel.text = "Start the conversation"
        emptyStateLabel.font = .systemFont(ofSize: 16)
        emptyStateLabel.textColor = .secondaryLabel
        emptyStateLabel.textAlignment = .center
        emptyStateView.addSubview(emptyStateLabel)
        
        NSLayoutConstraint.activate([
            emptyStateView.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            emptyStateView.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
            emptyStateView.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 32),
            emptyStateView.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -32),
            
            emptyStateNameLabel.topAnchor.constraint(equalTo: emptyStateView.topAnchor),
            emptyStateNameLabel.leadingAnchor.constraint(equalTo: emptyStateView.leadingAnchor),
            emptyStateNameLabel.trailingAnchor.constraint(equalTo: emptyStateView.trailingAnchor),
            
            emptyStateLabel.topAnchor.constraint(equalTo: emptyStateNameLabel.bottomAnchor, constant: 8),
            emptyStateLabel.leadingAnchor.constraint(equalTo: emptyStateView.leadingAnchor),
            emptyStateLabel.trailingAnchor.constraint(equalTo: emptyStateView.trailingAnchor),
            emptyStateLabel.bottomAnchor.constraint(equalTo: emptyStateView.bottomAnchor)
        ])
    }
    
    private func updateEmptyStateVisibility() {
        emptyStateView.isHidden = !messages.isEmpty
    }
    
    private func fetchReplyCounts(for messages: [BaseMessage]) {
        for message in messages {
            let builder = MessagesRequest.MessageRequestBuilder()
                .setParentMessageId(parentMessageId: message.id)
                .set(limit: 1)
            
            let request = builder.build()
            
            request.fetchPrevious(onSuccess: { [weak self] threadMessages in
                DispatchQueue.main.async {
                    let count = threadMessages?.count ?? 0
                    self?.replyCounts[message.id] = count
                    
                    // Reload the specific cell if it's visible
                    if let index = self?.messages.firstIndex(where: { $0.id == message.id }),
                       let indexPath = IndexPath(row: index, section: 0) as IndexPath?,
                       self?.tableView.indexPathsForVisibleRows?.contains(indexPath) == true {
                        self?.tableView.reloadRows(at: [indexPath], with: .none)
                    }
                }
            }, onError: { _ in
                // Silently fail - reply count is optional
            })
        }
    }
    
    
    // MARK: - UI Setup
    
    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.separatorStyle = .none
        tableView.keyboardDismissMode = .interactive
        tableView.backgroundColor = .clear
        
        tableView.register(
            MessageBubbleCell.self,
            forCellReuseIdentifier: MessageBubbleCell.identifier
        )
        
        view.addSubview(tableView)
        
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: replyPreviewView.topAnchor)
        ])
    }
    
    private func setupInputBar() {
        // Add messageInputContainer to view first (needed for reply preview constraint)
        messageInputContainer.translatesAutoresizingMaskIntoConstraints = false
        messageInputContainer.backgroundColor = .secondarySystemBackground
        view.addSubview(messageInputContainer)
        
        // Setup reply preview (appears above input bar)
        replyPreviewView.translatesAutoresizingMaskIntoConstraints = false
        replyPreviewView.onClose = { [weak self] in
            self?.cancelReply()
        }
        view.addSubview(replyPreviewView)
        
        // Reply preview constraints - now both views are in the same hierarchy
        replyPreviewHeightConstraint = replyPreviewView.heightAnchor.constraint(equalToConstant: 0)
        replyPreviewBottomConstraint = replyPreviewView.bottomAnchor.constraint(equalTo: messageInputContainer.topAnchor)
        
        NSLayoutConstraint.activate([
            replyPreviewView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            replyPreviewView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            replyPreviewBottomConstraint!,
            replyPreviewHeightConstraint!
        ])
        
        bottomConstraint = messageInputContainer.bottomAnchor.constraint(
            equalTo: view.safeAreaLayoutGuide.bottomAnchor
        )
        
        // Dynamic height constraint (minimum 50, will grow with text)
        inputContainerHeightConstraint = messageInputContainer.heightAnchor.constraint(equalToConstant: 50)
        
        NSLayoutConstraint.activate([
            messageInputContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            messageInputContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomConstraint,
            inputContainerHeightConstraint
        ])
        
        // Media button (left side) - optimized for quick response
        mediaButton.translatesAutoresizingMaskIntoConstraints = false
        mediaButton.setImage(UIImage(systemName: "paperclip"), for: .normal)
        mediaButton.tintColor = .systemBlue
        mediaButton.addTarget(self, action: #selector(mediaButtonTapped), for: .touchUpInside)
        // Optimize for immediate response
        mediaButton.isExclusiveTouch = true
        mediaButton.adjustsImageWhenHighlighted = false
        messageInputContainer.addSubview(mediaButton)
        
        // Text view (multi-line, fixed width, dynamic height) - optimized for quick response
        messageTextView.translatesAutoresizingMaskIntoConstraints = false
        messageTextView.font = .systemFont(ofSize: 16)
        messageTextView.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        messageTextView.textContainer.lineFragmentPadding = 0
        messageTextView.layer.cornerRadius = 18
        messageTextView.layer.borderWidth = 1
        messageTextView.layer.borderColor = UIColor.separator.cgColor
        messageTextView.backgroundColor = .systemBackground
        messageTextView.delegate = self
        messageTextView.isScrollEnabled = false // Let it grow instead of scroll
        // Optimize for immediate response
        messageTextView.delaysContentTouches = false
        messageInputContainer.addSubview(messageTextView)
        
        // Placeholder label for text view
        let placeholderLabel = UILabel()
        placeholderLabel.text = "Start the conversation"
        placeholderLabel.font = .systemFont(ofSize: 16)
        placeholderLabel.textColor = .placeholderText
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        messageInputContainer.addSubview(placeholderLabel)
        
        // Send button - optimized for quick response
        sendButton.translatesAutoresizingMaskIntoConstraints = false
        sendButton.setTitle("Send", for: .normal)
        sendButton.addTarget(self, action: #selector(sendTapped), for: .touchUpInside)
        sendButton.isExclusiveTouch = true
        messageInputContainer.addSubview(sendButton)
        
        NSLayoutConstraint.activate([
            // Media button - center vertically to stay visible when container grows
            mediaButton.leadingAnchor.constraint(equalTo: messageInputContainer.leadingAnchor, constant: 12),
            mediaButton.centerYAnchor.constraint(equalTo: messageInputContainer.centerYAnchor),
            mediaButton.widthAnchor.constraint(equalToConstant: 30),
            mediaButton.heightAnchor.constraint(equalToConstant: 30),
            
            // Text view - fixed width, dynamic height
            messageTextView.leadingAnchor.constraint(equalTo: mediaButton.trailingAnchor, constant: 8),
            messageTextView.trailingAnchor.constraint(equalTo: sendButton.leadingAnchor, constant: -8),
            messageTextView.topAnchor.constraint(equalTo: messageInputContainer.topAnchor, constant: 8),
            messageTextView.bottomAnchor.constraint(equalTo: messageInputContainer.bottomAnchor, constant: -8),
            messageTextView.heightAnchor.constraint(greaterThanOrEqualToConstant: 34),
            messageTextView.heightAnchor.constraint(lessThanOrEqualToConstant: 120), // Max height before scrolling
            
            // Placeholder label
            placeholderLabel.leadingAnchor.constraint(equalTo: messageTextView.leadingAnchor, constant: 12),
            placeholderLabel.topAnchor.constraint(equalTo: messageTextView.topAnchor, constant: 8),
            
            // Send button - center vertically to stay visible when container grows
            sendButton.trailingAnchor.constraint(equalTo: messageInputContainer.trailingAnchor, constant: -12),
            sendButton.centerYAnchor.constraint(equalTo: messageInputContainer.centerYAnchor),
            sendButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 50),
            sendButton.heightAnchor.constraint(equalToConstant: 30)
        ])
        
        // Store placeholder label reference for showing/hiding
        objc_setAssociatedObject(self, &AssociatedKeys.placeholderLabel, placeholderLabel, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        
        setupKeyboardHandling()
    }
    
    // Associated object key for placeholder label
    private struct AssociatedKeys {
        static var placeholderLabel = "placeholderLabel"
    }
    
    private var placeholderLabel: UILabel? {
        get {
            return objc_getAssociatedObject(self, &AssociatedKeys.placeholderLabel) as? UILabel
        }
    }
    
    private func setupKeyboardHandling() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleKeyboard(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
    }
    
    @objc private func handleKeyboard(_ notification: Notification) {
        guard
            let userInfo = notification.userInfo,
            let frame = userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
            let duration = userInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double
        else { return }
        
        let keyboardHeight = max(0, view.bounds.height - frame.origin.y)
        
        bottomConstraint.constant = -keyboardHeight
        
        UIView.animate(withDuration: duration) {
            self.view.layoutIfNeeded()
            self.scrollToBottom()
        }
    }
    
    
    // MARK: - Actions
    
    @objc private func sendTapped() {
        guard let text = messageTextView.text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        
        // Check if we're editing a message
        if let messageToEdit = messageBeingEdited {
            // Store the original message index for potential revert
            guard let originalIndex = self.messages.firstIndex(where: { $0.id == messageToEdit.id }) else {
                // Message not found, clear editing state
                self.messageBeingEdited = nil
                self.resetTextViewToOriginalState()
                return
            }
            
            // Create the message object for editing (as per CometChat SDK requirements)
            let editedMessage = createTextMessage(text: text)
            editedMessage.id = messageToEdit.id
            
            // OPTIMISTIC UPDATE: Update UI immediately before server responds
            // Create updated message preserving all original properties
            if let originalTextMessage = messageToEdit as? TextMessage {
                // Copy all properties from original message
                let optimisticMessage = createTextMessage(text: text)
                optimisticMessage.id = originalTextMessage.id
                optimisticMessage.sentAt = originalTextMessage.sentAt
                optimisticMessage.sender = originalTextMessage.sender
                optimisticMessage.reactions = originalTextMessage.reactions
                optimisticMessage.conversationId = originalTextMessage.conversationId
                optimisticMessage.receiver = originalTextMessage.receiver
                optimisticMessage.receiverType = originalTextMessage.receiverType
                optimisticMessage.parentMessageId = originalTextMessage.parentMessageId
                optimisticMessage.rawMessage = originalTextMessage.rawMessage
                // Set editedAt to current time for optimistic update
                optimisticMessage.editedAt = Double(Int(Date().timeIntervalSince1970))
                optimisticMessage.editedBy = CometChat.getLoggedInUser()?.uid ?? ""
                
                // Update immediately in UI
                self.messages[originalIndex] = optimisticMessage
                self.tableView.reloadRows(at: [IndexPath(row: originalIndex, section: 0)], with: .none)
            }
            
            // Clear editing state immediately
            self.messageBeingEdited = nil
            self.resetTextViewToOriginalState()
            
            // Edit message on server
            CometChat.edit(message: editedMessage, onSuccess: { [weak self] serverEditedMessage in
                guard let self = self else { return }
                
                print("✅ [DEBUG] Message edited successfully on server. ID=\(serverEditedMessage.id), editedAt=\(serverEditedMessage.editedAt)")
                
                // Immediately refetch the message from server to get complete updated data
                if let index = self.messages.firstIndex(where: { $0.id == messageToEdit.id }) {
                    // Refetch the message to ensure we have all latest data from server
                    self.refetchMessage(at: index, messageId: messageToEdit.id)
                }
            }, onError: { [weak self] error in
                print("❌ [DEBUG] Edit failed: \(error.errorDescription)")
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    // Revert optimistic update on error - restore original message
                    if let index = self.messages.firstIndex(where: { $0.id == messageToEdit.id }) {
                        self.messages[index] = messageToEdit
                        self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                    }
                    // Restore editing state so user can try again
                    self.messageBeingEdited = messageToEdit
                    self.messageTextView.text = text
                    self.updatePlaceholderVisibility()
                    self.updateInputContainerHeight()
                    let alert = UIAlertController(title: "Error", message: "Failed to edit message: \(error.errorDescription)", preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    self.present(alert, animated: true)
                }
            })
        } else {
            // Send new message (may be a reply)
            let textMessage = createTextMessage(text: text)
            
            // Clear reply state before sending (optimistic)
            let wasReplying = messageBeingRepliedTo != nil
            if wasReplying {
                hideReplyPreview()
                messageBeingRepliedTo = nil
            }
        
        CometChat.sendTextMessage(
            message: textMessage,
            onSuccess: { [weak self] message in
                guard let self = self else { return }
                
                DispatchQueue.main.async {
                    self.messages.append(message)
                    // Update latest outgoing message cache
                    if message.sender?.uid == CometChat.getLoggedInUser()?.uid {
                        self.updateLatestOutgoingMessageId()
                    }
                    self.updateEmptyStateVisibility()
                    self.tableView.reloadData()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        self.scrollToBottom()
                    }
                    self.resetTextViewToOriginalState()
                    self.updatePlaceholderVisibility()
                }
            },
            onError: { error in
                print("Sending failed: \(error?.errorDescription ?? "")")
            }
        )
        }
    }
    
    /// Scrolls to a specific message in the chat
    /// - Parameter message: The message to scroll to
    private func scrollToMessage(_ message: BaseMessage) {
        guard let index = messages.firstIndex(where: { $0.id == message.id }) else {
            // Message not found - might have been deleted or not loaded yet
            print("⚠️ [Reply] Original message not found: ID=\(message.id)")
            return
        }
        
        let indexPath = IndexPath(row: index, section: 0)
        
        // Scroll to message with animation
        tableView.scrollToRow(at: indexPath, at: .middle, animated: true)
        
        // Highlight the message briefly (optional visual feedback)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            if let cell = self.tableView.cellForRow(at: indexPath) as? MessageBubbleCell {
                // Brief highlight animation
                UIView.animate(withDuration: 0.2, animations: {
                    cell.bubbleView.transform = CGAffineTransform(scaleX: 1.05, y: 1.05)
                }) { _ in
                    UIView.animate(withDuration: 0.2) {
                        cell.bubbleView.transform = .identity
                    }
                }
            }
        }
    }
    
    private func scrollToBottom() {
        DispatchQueue.main.async {
            let section = 0
            let rowCount = self.tableView.numberOfRows(inSection: section)
            
            guard rowCount > 0 else { return }
            
            let indexPath = IndexPath(row: rowCount - 1, section: section)
            self.tableView.scrollToRow(at: indexPath, at: .bottom, animated: true)
        }
    }
    
    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }
    
    // MARK: - Media Handling
    private func handleMediaTap(message: BaseMessage) {
        guard let mediaMessage = message as? MediaMessage,
              let attachment = mediaMessage.attachment else { return }
        
        let messageType = mediaMessage.messageType
        
        if messageType == .image {
            // Show image in full screen
            let imageUrl = attachment.fileUrl
            if !imageUrl.isEmpty, let url = URL(string: imageUrl) {
                showImagePreview(url: url)
            } else if let filePath = mediaMessage.filePath, !filePath.isEmpty, let url = URL(string: filePath) {
                showImagePreview(url: url)
            }
        } else if messageType == .file {
            // Open file or show preview
            let fileUrl = attachment.fileUrl
            if !fileUrl.isEmpty, let url = URL(string: fileUrl) {
                openFile(url: url, fileName: attachment.fileName)
            }
        }
    }
    
    private func showImagePreview(url: URL) {
        let previewVC = ImagePreviewViewController(imageURL: url)
        let nav = UINavigationController(rootViewController: previewVC)
        nav.modalPresentationStyle = .fullScreen
        present(nav, animated: true)
    }
    
    private func openFile(url: URL, fileName: String) {
        // Open file with system share sheet or document viewer
        let activityVC = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        
        // For iPad
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        
        present(activityVC, animated: true)
    }
    
    // MARK: - UITableViewDataSource
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        // Handle mention autocomplete table view separately
        if tableView.tag == 1001 {
            let count = filterMembersForMention(query: currentMentionQuery).count
            print("🔍 [MENTIONS DEBUG] numberOfRowsInSection for autocomplete: \(count)")
            return count
        }
        return messages.count
    }
    
    func tableView(_ tableView: UITableView,
                   cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        
        // Handle mention autocomplete table view
        if tableView.tag == 1001 {
            print("🔍 [MENTIONS DEBUG] cellForRowAt called for autocomplete at row: \(indexPath.row)")
            let cell = tableView.dequeueReusableCell(withIdentifier: "MentionCell", for: indexPath)
            let filteredMembers = filterMembersForMention(query: currentMentionQuery)
            
            print("🔍 [MENTIONS DEBUG] Filtered members count in cellForRowAt: \(filteredMembers.count)")
            
            // Reset cell to avoid reuse issues
            cell.textLabel?.text = nil
            cell.detailTextLabel?.text = nil
            cell.imageView?.image = nil
            cell.accessoryType = .none
            cell.selectionStyle = .default
            
            if indexPath.row < filteredMembers.count {
                let user = filteredMembers[indexPath.row]
                let userName = user.name ?? user.uid ?? "Unknown"
                print("🔍 [MENTIONS DEBUG] Configuring cell for user: \(userName)")
                
                // Configure cell with Instagram-style layout
                cell.textLabel?.text = userName
                cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
                cell.textLabel?.textColor = .label
                
                // Ensure imageView is properly configured for avatar with fixed size
                let avatarSize: CGFloat = 44
                cell.imageView?.layer.cornerRadius = avatarSize / 2
                cell.imageView?.clipsToBounds = true
                cell.imageView?.contentMode = .scaleAspectFill
                
                // Set fixed frame for avatar to ensure consistent size
                cell.imageView?.frame = CGRect(x: 0, y: 0, width: avatarSize, height: avatarSize)
                
                // Load avatar
                loadMentionAvatar(for: user, in: cell, size: avatarSize)
            } else {
                print("⚠️ [MENTIONS DEBUG] IndexPath row \(indexPath.row) out of bounds for \(filteredMembers.count) members")
            }
            
            return cell
        }
        
        // Main messages table view
        let cell = tableView.dequeueReusableCell(
            withIdentifier: MessageBubbleCell.identifier,
            for: indexPath
        ) as! MessageBubbleCell
        
        let message = messages[indexPath.row]
        let myUid = CometChat.getLoggedInUser()?.uid
        let isOutgoing = message.sender?.uid == myUid
        let replyCount = replyCounts[message.id] ?? 0
        
        // Determine if this is the latest outgoing message (for seen indicator)
        // Cache the latest outgoing message ID for performance
        if isOutgoing && latestOutgoingMessageId == nil {
            updateLatestOutgoingMessageId()
        }
        let isLatestOutgoingMessage = isOutgoing && (message.id == latestOutgoingMessageId)
        
        // Get read receipts for this message (group chats only)
        let readByUsers = (receiverType == .group) ? (readReceipts[message.id] ?? []) : []
        
        // Debug logging (can be removed later)
        if receiverType == .group && isOutgoing {
            print("🔍 [SeenIndicator] Message \(message.id): isLatest=\(isLatestOutgoingMessage), readByCount=\(readByUsers.count)")
        }
        
        cell.configure(
            message: message,
            isOutgoing: isOutgoing,
            replyCount: replyCount,
            receiverType: receiverType,
            isLatestOutgoingMessage: isLatestOutgoingMessage,
            readByUsers: readByUsers
        )
        
        // Set callback for reaction info tap
        cell.onReactionInfoTap = { [weak self] message in
            self?.showReactionInfo(for: message)
        }
        
        // Set up media tap handler
        cell.onMediaTap = { [weak self] message in
            self?.handleMediaTap(message: message)
        }
        cell.onLongPress = { [weak self] message in
            // Dismiss keyboard immediately if open
            self?.view.endEditing(true)
            // Show actions immediately
            self?.showMessageActions(for: message)
        }
        cell.onReplyCountTap = { [weak self] message in
            // Thread reply functionality removed
        }
        // Use reaction info tap - shows the new flat list bottom sheet with all users
        cell.onReactionTap = { [weak self] message in
            // Dismiss keyboard immediately if open
            self?.view.endEditing(true)
            // Show new reaction info sheet with flat list
            self?.showReactionInfo(for: message)
        }
        cell.onThreadReplyTap = { [weak self] message in
            // Thread reply functionality removed
        }
        cell.onSwipeToReply = { [weak self] message in
            self?.handleSwipeToReply(message: message)
        }
        cell.onReplyHeaderTap = { [weak self] originalMessage in
            self?.scrollToMessage(originalMessage)
        }
        
        // Update cell height when image loads (for precise sizing like Instagram)
        cell.onImageLoaded = { [weak self, weak tableView] in
            guard let self = self, let tableView = tableView else { return }
            // Update the specific cell's height
            DispatchQueue.main.async {
                tableView.beginUpdates()
                tableView.endUpdates()
            }
        }
        
            return cell
        }
    
    // MARK: - UITableViewDelegate
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        // Handle mention autocomplete selection
        if tableView.tag == 1001 {
            let filteredMembers = filterMembersForMention(query: currentMentionQuery)
            if indexPath.row < filteredMembers.count {
                let user = filteredMembers[indexPath.row]
                insertMention(user)
            }
            return
        }
        
        // Main table view - no selection action needed (messages are not selectable)
    }
        
    func tableView(_ tableView: UITableView, shouldShowMenuForRowAt indexPath: IndexPath) -> Bool {
        return false // We handle long press manually
    }
    
    // MARK: - Message Actions
    
    private var currentActionMessage: BaseMessage?
    private var currentReactionMessage: BaseMessage?
    
    private var menuView: MessageActionMenuView?
    private var messageCell: MessageBubbleCell?
    private var fadedCells: [UITableViewCell: CGFloat] = [:] // Store original alphas
    
    private func showReactionRemoveSheet(for message: BaseMessage) {
        currentReactionMessage = message
        
        let removeSheet = ReactionRemoveBottomSheet()
        removeSheet.delegate = self
        removeSheet.present(from: self)
    }
    
    private func showMessageActions(for message: BaseMessage) {
        let myUid = CometChat.getLoggedInUser()?.uid
        let isMyMessage = message.sender?.uid == myUid
        
        // Show menu for all messages (reactions work on all messages)
        // Edit/Delete will only be shown for own messages via configure()
        currentActionMessage = message
        
        // Determine if this is a media/file message
        let isMediaOrFile = message is MediaMessage
        
        let menuView = MessageActionMenuView()
        menuView.delegate = self
        // Configure menu based on message type and ownership
        // Only show edit/delete for own messages, but reactions work for all
        menuView.configure(isMyMessage: isMyMessage, isMediaOrFile: isMediaOrFile)
        menuView.onDismiss = { [weak self] in
            self?.restoreFadedMessages()
        }
        self.menuView = menuView
        
        // Get the cell frame for positioning
        if let index = messages.firstIndex(where: { $0.id == message.id }) {
            let indexPath = IndexPath(row: index, section: 0)
            
            // Ensure cell is visible
            tableView.scrollToRow(at: indexPath, at: .middle, animated: false)
            
            // Wait a frame for layout to update
            DispatchQueue.main.async { [weak self] in
                guard let self = self,
                      let cell = self.tableView.cellForRow(at: indexPath) as? MessageBubbleCell else {
                    return
                }
                
                self.messageCell = cell
                
                // Force layout to ensure accurate frames
                self.view.layoutIfNeeded()
                self.tableView.layoutIfNeeded()
                cell.layoutIfNeeded()
                cell.bubbleView.layoutIfNeeded()
                cell.mediaImageView.layoutIfNeeded()
                
                // Get the frame in view coordinates - use mediaImageView for images, bubbleView for others
                let messageFrameInView: CGRect
                if let mediaMessage = message as? MediaMessage, mediaMessage.messageType == .image {
                    // For images, use mediaImageView frame
                    messageFrameInView = cell.mediaImageView.convert(cell.mediaImageView.bounds, to: self.view)
                } else {
                    // For text and file messages, use bubbleView frame
                    messageFrameInView = cell.bubbleView.convert(cell.bubbleView.bounds, to: self.view)
                }
                
                // Validate the frame
                guard messageFrameInView.width > 0 && messageFrameInView.height > 0,
                      messageFrameInView.minX >= 0,
                      messageFrameInView.minY >= 0 else {
                    return
                }
                
                // Highlight the message cell to show which message is selected
                cell.highlightMessage()
                
                // Fade out all other messages to focus on the selected one
                self.fadeOutOtherMessages(except: indexPath)
                
                // Calculate if message is outgoing for proper menu positioning
                let myUid = CometChat.getLoggedInUser()?.uid
                let isOutgoing = message.sender?.uid == myUid
                
                // Show menu with message frame, background dimming, and message animation
                menuView.show(in: self.view, aboveMessageFrame: messageFrameInView, isOutgoing: isOutgoing, messageCell: cell, inputContainer: self.messageInputContainer, message: message)
            }
        }
    }
    
    private func fadeOutOtherMessages(except selectedIndexPath: IndexPath) {
        // Fade out all visible cells except the selected one
        guard let visibleIndexPaths = tableView.indexPathsForVisibleRows else { return }
        
        fadedCells.removeAll()
        
        for indexPath in visibleIndexPaths {
            if let cell = tableView.cellForRow(at: indexPath) {
                if indexPath == selectedIndexPath {
                    // Ensure selected cell stays at full opacity
                    cell.alpha = 1.0
                } else {
                    // Store original alpha
                    fadedCells[cell] = cell.alpha
                    // Fade out more aggressively for better contrast
                    UIView.animate(withDuration: 0.3) {
                        cell.alpha = 0.15
                    }
                }
            }
        }
    }
    
    private func restoreFadedMessages() {
        // Restore all faded cells to full opacity
        UIView.animate(withDuration: 0.3) {
            for (cell, originalAlpha) in self.fadedCells {
                cell.alpha = originalAlpha
            }
        }
        fadedCells.removeAll()
    }
    
    
    private func handleSwipeToReply(message: BaseMessage) {
        // Set the message being replied to
        messageBeingRepliedTo = message
        
        // Configure and show reply preview
        replyPreviewView.configure(with: message)
        showReplyPreview()
        
        // Focus input field
        messageTextView.becomeFirstResponder()
    }
    
    /// Shows the reply preview above the input bar
    private func showReplyPreview() {
        guard messageBeingRepliedTo != nil else { return }
        
        // Set preview height (approximately 60pt for 2 lines of text + padding)
        replyPreviewHeightConstraint.constant = 60
        
        // Show with animation
        replyPreviewView.show(animated: true)
        
        // Update layout
        UIView.animate(withDuration: 0.25) {
            self.view.layoutIfNeeded()
        }
    }
    
    /// Hides the reply preview and cancels reply
    private func cancelReply() {
        messageBeingRepliedTo = nil
        hideReplyPreview()
    }
    
    /// Hides the reply preview
    private func hideReplyPreview() {
        replyPreviewHeightConstraint.constant = 0
        replyPreviewView.hide(animated: true)
        
        // Update layout
        UIView.animate(withDuration: 0.25) {
            self.view.layoutIfNeeded()
        }
    }
    
    private func shareMessage(message: BaseMessage) {
        var textToShare = ""
        if let textMessage = message as? TextMessage {
            textToShare = textMessage.text
        } else {
            textToShare = "Message from \(message.sender?.name ?? "User")"
        }
        
        let activityVC = UIActivityViewController(activityItems: [textToShare], applicationActivities: nil)
        
        // For iPad
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
        }
        
        present(activityVC, animated: true)
    }
    
    private func copyMessage(message: BaseMessage) {
        // Copy silently to clipboard (no dialog)
        if let textMessage = message as? TextMessage {
            UIPasteboard.general.string = textMessage.text
        } else {
            UIPasteboard.general.string = "Message from \(message.sender?.name ?? "User")"
        }
        // No alert - just copy silently like Telegram
    }
    
    /// Shows reaction info sheet with users who reacted
    func showReactionInfo(for message: BaseMessage) {
        let reactionInfoVC = ReactionInfoViewController(message: message)
        // Set callback to refresh message when reaction is removed
        reactionInfoVC.onReactionRemoved = { [weak self] updatedMessage in
            self?.updateMessageInArray(updatedMessage)
        }
        // Present with smooth animation (background will animate in viewWillAppear)
        present(reactionInfoVC, animated: true)
    }
    
    private func editMessage(message: TextMessage) {
        // Put message text in text view for editing (Telegram behavior)
        messageBeingEdited = message
        messageTextView.text = message.text
        messageTextView.becomeFirstResponder()
        updatePlaceholderVisibility()
        
        // Update send button to show "Save" or keep "Send" - user will edit and send
        // The sendTapped method will handle editing when messageBeingEdited is set
    }
    
    private func showMessageInfo(message: BaseMessage) {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short
        
        let sentDate = Date(timeIntervalSince1970: TimeInterval(message.sentAt))
        var infoText = "Sent: \(dateFormatter.string(from: sentDate))\n"
        infoText += "From: \(message.sender?.name ?? "Unknown")\n"
        infoText += "Message ID: \(message.id)\n"
        
        if message.editedAt > 0 {
            let editedDate = Date(timeIntervalSince1970: TimeInterval(message.editedAt))
            infoText += "Edited: \(dateFormatter.string(from: editedDate))\n"
            if !message.editedBy.isEmpty {
                infoText += "Edited by: \(message.editedBy)\n"
            }
        }
        
        if let textMessage = message as? TextMessage {
            infoText += "Type: Text Message\n"
            infoText += "Text: \(textMessage.text)"
        }
        
        let alert = UIAlertController(title: "Message Info", message: infoText, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    private func deleteMessage(message: BaseMessage) {
        let confirmAlert = UIAlertController(title: "Delete Message", message: "Are you sure you want to delete this message?", preferredStyle: .alert)
        confirmAlert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        confirmAlert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            
            // First, remove all reactions from the message (if any)
            let reactionCounts = message.reactions
            let uniqueReactions = Set(reactionCounts.map { $0.reaction })
            
            // Remove all reactions before deleting the message
            // Note: If reactions don't exist or message is already deleted, errors are ignored
            if !uniqueReactions.isEmpty {
                let dispatchGroup = DispatchGroup()
                
                for emoji in uniqueReactions {
                    dispatchGroup.enter()
                    CometChat.removeReaction(messageId: message.id, reaction: emoji, onSuccess: { _ in
                        dispatchGroup.leave()
                    }, onError: { error in
                        // Ignore errors - reaction might already be removed or message might be deleted
                        // This is expected and not a critical error
                        print("⚠️ [DEBUG] Reaction removal warning (non-critical): \(emoji) - \(error?.errorDescription ?? "unknown error")")
                        dispatchGroup.leave()
                    })
                }
                
                // After all reactions are removed (or attempted), delete the message
                // Don't wait for all reactions to succeed - proceed with deletion even if some fail
                dispatchGroup.notify(queue: .main) {
                    self.performMessageDeletion(messageId: message.id)
                }
            } else {
                // No reactions, just delete the message
                self.performMessageDeletion(messageId: message.id)
            }
        })
        
        present(confirmAlert, animated: true)
    }
    
    private func performMessageDeletion(messageId: Int) {
        // Debug: Log message being deleted
        if let messageToDelete = messages.first(where: { $0.id == messageId }) {
            let messageType: String
            if messageToDelete is TextMessage {
                messageType = "TextMessage"
                let textMsg = messageToDelete as! TextMessage
                print("🗑️ [DEBUG] Deleting message: ID=\(messageId), Type=\(messageType), Text='\(textMsg.text.prefix(50))', current deletedAt=\(messageToDelete.deletedAt)")
            } else if messageToDelete is MediaMessage {
                messageType = "MediaMessage"
                let mediaMsg = messageToDelete as! MediaMessage
                print("🗑️ [DEBUG] Deleting message: ID=\(messageId), Type=\(messageType), MediaURL=\(mediaMsg.attachment?.fileUrl ?? "no URL"), current deletedAt=\(messageToDelete.deletedAt)")
            } else if messageToDelete is CustomMessage {
                messageType = "CustomMessage"
                print("🗑️ [DEBUG] Deleting message: ID=\(messageId), Type=\(messageType), current deletedAt=\(messageToDelete.deletedAt)")
            } else {
                messageType = "BaseMessage"
                print("🗑️ [DEBUG] Deleting message: ID=\(messageId), Type=\(messageType), Category=\(messageToDelete.messageCategory), Type=\(messageToDelete.messageType), current deletedAt=\(messageToDelete.deletedAt)")
            }
        } else {
            print("🗑️ [DEBUG] Attempting to delete message ID=\(messageId) (not found in local messages array)")
        }
        
        CometChat.delete(messageId: messageId, onSuccess: { [weak self] deletedMessage in
            print("🗑️ [DEBUG] Message deletion API call successful")
            print("🗑️ [DEBUG]   -> Requested deletion for ID: \(messageId)")
            print("🗑️ [DEBUG]   -> Server returned deleted message ID: \(deletedMessage.id)")
            print("🗑️ [DEBUG]   -> Deleted message deletedAt: \(deletedMessage.deletedAt)")
            print("🗑️ [DEBUG]   -> Deleted message category: \(deletedMessage.messageCategory)")
            
            // Check if deletedAt is still 0 - this indicates the server might not be properly marking it as deleted
            if deletedMessage.deletedAt == 0 {
                print("⚠️ [DEBUG] WARNING: deletedAt is still 0 after deletion! Server may not be properly marking message as deleted.")
            }
            
            DispatchQueue.main.async {
                // Add BOTH the requested ID and the returned ID to local deleted set
                // Sometimes the server returns a different ID (e.g., action message for deletion)
                self?.deletedMessageIds.insert(messageId)
                if deletedMessage.id != messageId {
                    print("⚠️ [DEBUG] Server returned different message ID (\(deletedMessage.id)) than requested (\(messageId)). Adding both to deleted set.")
                    self?.deletedMessageIds.insert(deletedMessage.id)
                }
                print("🗑️ [DEBUG] Added message ID(s) to deletedMessageIds set. Total deleted: \(self?.deletedMessageIds.count ?? 0)")
                
                if let index = self?.messages.firstIndex(where: { $0.id == messageId }) {
                    let indexPath = IndexPath(row: index, section: 0)
                    
                    // Perform removal after animation completes
                    let performRemoval: () -> Void = { [weak self] in
                        guard let self = self else { return }
                        print("🗑️ [DEBUG] Removing message from local array at index \(index)")
                        
                        // Use beginUpdates/endUpdates to batch the deletion and preserve other cell sizes
                        // This ensures other visible cells maintain their size during deletion
                        self.tableView.beginUpdates()
                        self.messages.remove(at: index)
                        self.updateEmptyStateVisibility()
                        self.tableView.deleteRows(at: [indexPath], with: .none)
                        self.tableView.endUpdates()
                        
                        print("🗑️ [DEBUG] Message removed from UI. Remaining messages: \(self.messages.count)")
                        // Note: No need to refetch - message is already deleted on server and removed locally
                        // Refetching would cause all visible cells to resize unnecessarily
                    }
                    
                    // If cell is visible, play delete animation; otherwise remove immediately
                    if let cell = self?.tableView.cellForRow(at: indexPath) as? MessageBubbleCell {
                        cell.playDeleteAnimation {
                            performRemoval()
                        }
                    } else {
                        performRemoval()
                    }
                } else {
                    print("⚠️ [DEBUG] Message ID=\(messageId) not found in local array after deletion")
                    // Message not found - might have been deleted already, no action needed
                }
            }
        }, onError: { error in
            print("❌ [DEBUG] Delete failed for message ID=\(messageId): \(error.errorDescription)")
            DispatchQueue.main.async {
                let alert = UIAlertController(title: "Error", message: "Failed to delete message: \(error.errorDescription)", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(alert, animated: true)
            }
        })
    }
    
    
    // MARK: - CometChatMessageDelegate
    
    func onTextMessageReceived(textMessage: TextMessage) {
        guard isMessageForThisConversation(textMessage) else { return }
        
        // If it's a threaded message, update the reply count for the parent
        if textMessage.parentMessageId > 0 {
            DispatchQueue.main.async {
                let currentCount = self.replyCounts[textMessage.parentMessageId] ?? 0
                self.replyCounts[textMessage.parentMessageId] = currentCount + 1
                
                // Reload the parent message cell if visible
                if let index = self.messages.firstIndex(where: { $0.id == textMessage.parentMessageId }),
                   let indexPath = IndexPath(row: index, section: 0) as IndexPath?,
                   self.tableView.indexPathsForVisibleRows?.contains(indexPath) == true {
                    self.tableView.reloadRows(at: [indexPath], with: .none)
                }
            }
            return
        }
        
        // Don't show threaded messages in main conversation
        guard textMessage.parentMessageId == 0 else { return }
        
        // Filter out deleted messages (Telegram behavior)
        guard textMessage.deletedAt == 0 else { return }
        
        if messages.contains(where: { $0.id == textMessage.id }) { return }
        
        DispatchQueue.main.async {
            self.messages.append(textMessage)
            // Update latest outgoing message cache if this is an outgoing message
            if textMessage.sender?.uid == CometChat.getLoggedInUser()?.uid {
                self.updateLatestOutgoingMessageId()
            }
            self.updateEmptyStateVisibility()
            self.tableView.reloadData()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.scrollToBottom()
            }
        }
    }
    
    func onMessageEdited(message: BaseMessage) {
        DispatchQueue.main.async {
            // Update the message in the array when we receive the edit event
            if let index = self.messages.firstIndex(where: { $0.id == message.id }) {
                // Replace with the edited message from server (has editedAt, editedBy fields)
                self.messages[index] = message
                self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                print("✅ [DEBUG] onMessageEdited delegate: Updated message ID=\(message.id) in UI")
            } else {
                print("⚠️ [DEBUG] onMessageEdited delegate: Message ID=\(message.id) not found in messages array")
            }
        }
    }
    
    func onMessageDeleted(message: BaseMessage) {
        let messageType: String
        if message is TextMessage {
            messageType = "TextMessage"
            let textMsg = message as! TextMessage
            print("🗑️ [DEBUG] onMessageDeleted delegate called: ID=\(message.id), Type=\(messageType), Text='\(textMsg.text.prefix(50))', deletedAt=\(message.deletedAt)")
        } else if message is MediaMessage {
            messageType = "MediaMessage"
            let mediaMsg = message as! MediaMessage
            print("🗑️ [DEBUG] onMessageDeleted delegate called: ID=\(message.id), Type=\(messageType), MediaURL=\(mediaMsg.attachment?.fileUrl ?? "no URL"), deletedAt=\(message.deletedAt)")
        } else if message is CustomMessage {
            messageType = "CustomMessage"
            print("🗑️ [DEBUG] onMessageDeleted delegate called: ID=\(message.id), Type=\(messageType), deletedAt=\(message.deletedAt)")
        } else {
            messageType = "BaseMessage"
            print("🗑️ [DEBUG] onMessageDeleted delegate called: ID=\(message.id), Type=\(messageType), deletedAt=\(message.deletedAt)")
        }
    }
    
    func onMessageReactionAdded(reactionEvent: ReactionEvent) {
        // Update the message with the new reaction
        guard let messageId = reactionEvent.reaction?.messageId else { return }
        
        DispatchQueue.main.async {
            if let index = self.messages.firstIndex(where: { $0.id == messageId }) {
                // Refetch the message to get updated reaction counts
                self.refetchMessage(at: index, messageId: messageId)
            }
        }
    }
    
    func onMessageReactionRemoved(reactionEvent: ReactionEvent) {
        // Update the message when reaction is removed
        guard let messageId = reactionEvent.reaction?.messageId else { return }
        
        DispatchQueue.main.async {
            if let index = self.messages.firstIndex(where: { $0.id == messageId }) {
                // Refetch the message to get updated reaction counts
                self.refetchMessage(at: index, messageId: messageId)
            }
        }
    }
    
    // Helper method to update message in array and reload cell immediately
    // Preserves quotedMessage to prevent reply header from disappearing
    private func updateMessageInArray(_ updatedMessage: BaseMessage) {
        if let index = messages.firstIndex(where: { $0.id == updatedMessage.id }) {
            let originalMessage = messages[index]
            
            // Preserve quotedMessage from original message if updated message doesn't have it
            // This prevents reply headers from disappearing when reactions are added/removed
            // quotedMessage is a property of BaseMessage, so this works for all message types
            if originalMessage.quotedMessage != nil && updatedMessage.quotedMessage == nil {
                updatedMessage.quotedMessage = originalMessage.quotedMessage
            }
            if originalMessage.quotedMessageId > 0 && updatedMessage.quotedMessageId == 0 {
                updatedMessage.quotedMessageId = originalMessage.quotedMessageId
            }
            
            messages[index] = updatedMessage
            
            // Use smooth animation for reaction updates instead of instant reload
            // This prevents the glitch where message appears to duplicate
            if let cell = tableView.cellForRow(at: IndexPath(row: index, section: 0)) as? MessageBubbleCell {
                // Update the cell's message and reactions smoothly
                let myUid = CometChat.getLoggedInUser()?.uid
                let isOutgoing = updatedMessage.sender?.uid == myUid
                let isLatestOutgoing = isOutgoing && (updatedMessage.id == latestOutgoingMessageId)
                
                UIView.performWithoutAnimation {
                    cell.configure(
                        message: updatedMessage,
                        isOutgoing: isOutgoing,
                        replyCount: replyCounts[updatedMessage.id] ?? 0,
                        receiverType: receiverType,
                        isLatestOutgoingMessage: isLatestOutgoing,
                        readByUsers: (receiverType == .group) ? (readReceipts[updatedMessage.id] ?? []) : []
                    )
                }
            } else {
                // Cell not visible, just reload normally
                tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
            }
        }
    }
    
    public func refetchMessage(at index: Int, messageId: Int) {
        // Create a new request to fetch recent messages including the one we need
        // Fetch more messages to increase chance of finding the edited message
        let builder = MessagesRequest.MessageRequestBuilder()
            .set(limit: 50)
            .has(reactions: true)
            .hideDeletedMessages(hide: true)
        
        // Set receiver based on type
        if let uid = receiverUid {
            builder.set(uid: uid)
        } else if let guid = receiverGuid {
            builder.set(guid: guid)
        } else {
            return
        }
        
        let request = builder.build()
        
        // Fetch previous messages and find the one we need
        request.fetchPrevious(onSuccess: { [weak self] messages in
            guard let self = self,
                  let messages = messages,
                  let updatedMessage = messages.first(where: { $0.id == messageId }) else {
                // If we can't find it, the optimistic update should be sufficient
                print("⚠️ [DEBUG] Could not refetch edited message ID=\(messageId) from server, using optimistic update")
                DispatchQueue.main.async {
                    if index < self?.messages.count ?? 0 {
                        self?.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                    }
                }
                return
            }
            
            DispatchQueue.main.async {
                if index < self.messages.count {
                    // Preserve quotedMessage from original message if refetched message doesn't have it
                    // This prevents reply headers from disappearing when messages are refetched
                    // quotedMessage is a property of BaseMessage, so this works for all message types
                    let originalMessage = self.messages[index]
                    if originalMessage.quotedMessage != nil && updatedMessage.quotedMessage == nil {
                        updatedMessage.quotedMessage = originalMessage.quotedMessage
                    }
                    if originalMessage.quotedMessageId > 0 && updatedMessage.quotedMessageId == 0 {
                        updatedMessage.quotedMessageId = originalMessage.quotedMessageId
                    }
                    
                    // Update with the fresh message from server (has all metadata including editedAt, editedBy)
                    self.messages[index] = updatedMessage
                    self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                    print("✅ [DEBUG] Successfully refetched edited message ID=\(messageId) from server. editedAt=\(updatedMessage.editedAt)")
                }
            }
        }, onError: { [weak self] error in
            // If refetch fails, the optimistic update should still be visible
            print("⚠️ [DEBUG] Failed to refetch edited message ID=\(messageId): \(error?.errorDescription ?? "unknown error")")
            DispatchQueue.main.async {
                if let self = self, index < self.messages.count {
                    self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                }
            }
        })
    }
    
    func onMediaMessageReceived(mediaMessage: MediaMessage) {
        print("📥 [DEBUG] onMediaMessageReceived: ID=\(mediaMessage.id), MediaURL=\(mediaMessage.attachment?.fileUrl ?? "no URL"), deletedAt=\(mediaMessage.deletedAt), parentMessageId=\(mediaMessage.parentMessageId)")
        
        guard isMessageForThisConversation(mediaMessage) else {
            print("⚠️ [DEBUG] Media message filtered out: wrong receiver/sender")
            return
        }
        
        // Don't show threaded messages in main conversation
        guard mediaMessage.parentMessageId == 0 else {
            print("⚠️ [DEBUG] Media message filtered out: threaded message (parentMessageId=\(mediaMessage.parentMessageId))")
            return
        }
        
        // Filter out deleted messages (Telegram behavior)
        guard mediaMessage.deletedAt == 0 else {
            print("⚠️ [DEBUG] Media message filtered out: deleted message (deletedAt=\(mediaMessage.deletedAt))")
            return
        }
        
        if messages.contains(where: { $0.id == mediaMessage.id }) {
            print("⚠️ [DEBUG] Media message filtered out: already exists in messages array")
            return
        }
        
        print("✅ [DEBUG] Adding media message to UI: ID=\(mediaMessage.id)")
        DispatchQueue.main.async {
            self.messages.append(mediaMessage)
            self.updateEmptyStateVisibility()
            self.tableView.reloadData()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.scrollToBottom()
            }
        }
    }
    
    func onCustomMessageReceived(customMessage: CustomMessage) {
        guard isMessageForThisConversation(customMessage) else { return }
        
        // Don't show threaded messages in main conversation
        guard customMessage.parentMessageId == 0 else { return }
        
        if messages.contains(where: { $0.id == customMessage.id }) { return }
        
        DispatchQueue.main.async {
            self.messages.append(customMessage)
            self.tableView.reloadData()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.scrollToBottom()
            }
        }
    }
    
    func onTypingStarted(_ typingDetails: TypingIndicator) {
        // Handle typing indicator if needed
    }
    
    func onTypingEnded(_ typingDetails: TypingIndicator) {
        // Handle typing indicator if needed
    }
    
    func onMessagesRead(receipt: MessageReceipt) {
        // Handle read receipts for seen indicators
        guard receiverType == .group,
              receipt.receiptType == .read,
              let sender = receipt.sender else {
            return
        }
        
        // Convert messageId string to Int for lookup
        guard let messageIdInt = Int(receipt.messageId) else { return }
        
        // Add user to read receipts for this message
        if var users = readReceipts[messageIdInt] {
            // Check if user is already in the list
            if !users.contains(where: { $0.uid == sender.uid }) {
                users.append(sender)
                readReceipts[messageIdInt] = users
                
                // Reload the cell if it's visible
                DispatchQueue.main.async { [weak self] in
                    self?.reloadMessageCell(messageId: messageIdInt)
                    // Also update latest outgoing message cache in case this affects it
                    self?.updateLatestOutgoingMessageId()
                }
            }
        } else {
            // First read receipt for this message
            readReceipts[messageIdInt] = [sender]
            
            // Reload the cell if it's visible
            DispatchQueue.main.async { [weak self] in
                self?.reloadMessageCell(messageId: messageIdInt)
            }
        }
    }
    
    private func reloadMessageCell(messageId: Int) {
        // Find the message index and reload the cell
        if let index = messages.firstIndex(where: { $0.id == messageId }),
           let indexPath = IndexPath(row: index, section: 0) as IndexPath?,
           tableView.indexPathsForVisibleRows?.contains(indexPath) == true {
            tableView.reloadRows(at: [indexPath], with: .none)
        }
    }
    
    private func updateSeenIndicatorsForVisibleCells() {
        // Update all visible cells that might need seen indicator updates
        guard receiverType == .group else { return }
        
        let myUid = CometChat.getLoggedInUser()?.uid
        if let visibleIndexPaths = tableView.indexPathsForVisibleRows {
            for indexPath in visibleIndexPaths {
                if indexPath.row < messages.count {
                    let message = messages[indexPath.row]
                    if message.sender?.uid == myUid && message.id == latestOutgoingMessageId {
                        // This is the latest outgoing message - reload to update seen indicator
                        tableView.reloadRows(at: [indexPath], with: .none)
                    }
                }
            }
        }
    }
    
    private func updateLatestOutgoingMessageId() {
        let myUid = CometChat.getLoggedInUser()?.uid
        let outgoingMessages = messages.filter { $0.sender?.uid == myUid }
        if let latestOutgoing = outgoingMessages.max(by: { $0.sentAt < $1.sentAt }) {
            latestOutgoingMessageId = latestOutgoing.id
            print("🔍 [SeenIndicator] Updated latest outgoing message ID: \(latestOutgoing.id)")
        } else {
            latestOutgoingMessageId = nil
        }
    }
    
    private func isLatestOutgoingMessage(message: BaseMessage) -> Bool {
        let myUid = CometChat.getLoggedInUser()?.uid
        guard message.sender?.uid == myUid else { return false }
        
        // Use cached value if available, otherwise compute
        if let cachedId = latestOutgoingMessageId {
            return message.id == cachedId
        }
        
        // Fallback: compute on demand
        updateLatestOutgoingMessageId()
        return message.id == latestOutgoingMessageId
    }
    
    func onMessagesDelivered(receipt: MessageReceipt) {
        // Handle delivery receipts if needed
    }
}

extension MainChatViewController: UIGestureRecognizerDelegate {
    
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldReceive touch: UITouch) -> Bool {
        
        // Ignore taps on input bar
        if touch.view?.isDescendant(of: messageInputContainer) == true {
            return false
        }
        
        return true
    }
}

extension MainChatViewController: MessageActionMenuDelegate {
    
    func didSelectShare() {
        guard let message = currentActionMessage else { return }
        shareMessage(message: message)
    }
    
    func didSelectCopy() {
        guard let message = currentActionMessage else { return }
        copyMessage(message: message)
    }
    
    func didSelectEdit() {
        guard let message = currentActionMessage,
              let textMessage = message as? TextMessage else { return }
        editMessage(message: textMessage)
    }
    
    func didSelectInfo() {
        guard let message = currentActionMessage else { return }
        showMessageInfo(message: message)
    }
    
    func didSelectDelete() {
        guard let message = currentActionMessage else { return }
        deleteMessage(message: message)
    }
    
    func didSelectReaction(_ emoji: String) {
        guard let message = currentActionMessage else { return }
        // Add reaction to message
        CometChat.addReaction(messageId: message.id, reaction: emoji, onSuccess: { [weak self] updatedMessage in
            print("Reaction added successfully")
            // Update immediately in the UI
            DispatchQueue.main.async {
                self?.updateMessageInArray(updatedMessage)
            }
        }, onError: { error in
            print("Failed to add reaction: \(error?.errorDescription ?? "")")
        })
    }
    
    func didSelectAddCustomReaction() {
        // Show Instagram-style bottom sheet with emoji picker
        let emojiPicker = EmojiPickerBottomSheet()
        emojiPicker.delegate = self
        emojiPicker.present(from: self)
    }
    
    func didToggleReaction(_ emoji: String, isCurrentlyReacted: Bool) {
        guard let message = currentActionMessage else { return }
        
        if isCurrentlyReacted {
            // Remove reaction
            CometChat.removeReaction(messageId: message.id, reaction: emoji, onSuccess: { [weak self] updatedMessage in
                print("Reaction removed successfully")
                // Update immediately in the UI
                DispatchQueue.main.async {
                    self?.updateMessageInArray(updatedMessage)
                }
            }, onError: { error in
                // Ignore errors - reaction might already be removed or message might be deleted
                // This is expected and not a critical error
                print("⚠️ [DEBUG] Reaction removal warning (non-critical): \(emoji) - \(error?.errorDescription ?? "unknown error")")
            })
        } else {
            // For 1-on-1 chats: Remove existing reaction before adding new one (only one reaction per message)
            // Check if this is a 1-on-1 chat (not a group)
            let existingReactions = message.reactions
            if !existingReactions.isEmpty {
                // Remove all existing reactions first (1-on-1 chat behavior)
                let dispatchGroup = DispatchGroup()
                let uniqueReactions = Set(existingReactions.map { $0.reaction })
                
                for existingEmoji in uniqueReactions {
                    dispatchGroup.enter()
                    CometChat.removeReaction(messageId: message.id, reaction: existingEmoji, onSuccess: { [weak self] updatedMessage in
                        // Update immediately after each removal
                        DispatchQueue.main.async {
                            self?.updateMessageInArray(updatedMessage)
                        }
                        dispatchGroup.leave()
                    }, onError: { error in
                        // Ignore errors - reaction might already be removed or message might be deleted
                        // This is expected and not a critical error
                        print("⚠️ [DEBUG] Reaction removal warning (non-critical): \(existingEmoji) - \(error?.errorDescription ?? "unknown error")")
                        dispatchGroup.leave()
                    })
                }
                
                // After removing existing reactions, add the new one
                dispatchGroup.notify(queue: .main) {
                    CometChat.addReaction(messageId: message.id, reaction: emoji, onSuccess: { [weak self] updatedMessage in
                        print("Reaction added successfully")
                        // Update immediately in the UI
                        DispatchQueue.main.async {
                            self?.updateMessageInArray(updatedMessage)
                        }
                    }, onError: { error in
                        print("Failed to add reaction: \(error?.errorDescription ?? "")")
                    })
                }
            } else {
                // No existing reactions, just add the new one
                CometChat.addReaction(messageId: message.id, reaction: emoji, onSuccess: { [weak self] updatedMessage in
                    print("Reaction added successfully")
                    // Update immediately in the UI
                    DispatchQueue.main.async {
                        self?.updateMessageInArray(updatedMessage)
                    }
                }, onError: { error in
                    print("Failed to add reaction: \(error?.errorDescription ?? "")")
                })
            }
        }
    }
}

extension MainChatViewController: ReactionRemoveDelegate {
    func didSelectRemoveReaction() {
        guard let message = currentReactionMessage else { return }
        
        // Get the current reaction emoji
        let reactionCounts = message.reactions
        guard let firstReaction = reactionCounts.first else { return }
        
        let emoji = firstReaction.reaction
        
        // Remove the reaction
        CometChat.removeReaction(messageId: message.id, reaction: emoji, onSuccess: { [weak self] updatedMessage in
            print("Reaction removed successfully")
            // Update immediately in the UI
            DispatchQueue.main.async {
                self?.updateMessageInArray(updatedMessage)
            }
        }, onError: { error in
            // Ignore errors - reaction might already be removed or message might be deleted
            // This is expected and not a critical error
            print("⚠️ [DEBUG] Reaction removal warning (non-critical): \(emoji) - \(error?.errorDescription ?? "unknown error")")
        })
    }
}

extension MainChatViewController: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        // Update immediately without delay for responsiveness
        updatePlaceholderVisibility()
        
        // Handle mention detection for group chats only
        if receiverType == .group {
            handleMentionDetection(in: textView)
        }
        
        // Use async to avoid blocking UI during typing
        DispatchQueue.main.async { [weak self] in
            self?.updateInputContainerHeight()
        }
    }
    
    func textViewShouldBeginEditing(_ textView: UITextView) -> Bool {
        // Ensure immediate response when tapping text view
        return true
    }
}

// MARK: - Mention Feature Implementation
extension MainChatViewController {
    
    /// Fetches group members for mention autocomplete
    private func fetchGroupMembersForMentions() {
        guard let guid = receiverGuid else {
            print("❌ [MENTIONS DEBUG] No receiverGuid available")
            return
        }
        
        print("🔍 [MENTIONS DEBUG] Fetching group members for GUID: \(guid)")
        
        // Store the request to prevent it from being deallocated
        let builder = GroupMembersRequest.GroupMembersRequestBuilder(guid: guid)
            .set(limit: 100)
        
        groupMembersRequest = builder.build()
        
        guard let request = groupMembersRequest else {
            print("❌ [MENTIONS DEBUG] Failed to build GroupMembersRequest")
            return
        }
        
        print("🔍 [MENTIONS DEBUG] Request built, calling fetchNext...")
        print("🔍 [MENTIONS DEBUG] Request GUID: \(request.guid ?? "nil"), Limit: \(request.limit)")
        
        request.fetchNext(onSuccess: { [weak self] members in
            print("✅ [MENTIONS DEBUG] Received \(members.count) group members from API")
            print("✅ [MENTIONS DEBUG] Group members details:")
            for (index, member) in members.enumerated() {
                let uid = member.uid ?? "nil"
                let name = member.name ?? "nil"
                print("   [\(index + 1)] UID: \(uid), Name: \(name), Scope: \(member.scope)")
            }
            
            DispatchQueue.main.async {
                guard let self = self else {
                    print("⚠️ [MENTIONS DEBUG] Self is nil in success callback")
                    return
                }
                
                // Fetch User objects for all members
                let memberUids = members.compactMap { $0.uid }
                print("🔍 [MENTIONS DEBUG] Fetching User objects for \(memberUids.count) member UIDs")
                
                guard !memberUids.isEmpty else {
                    print("⚠️ [MENTIONS DEBUG] No member UIDs to fetch")
                    return
                }
                
                var fetchedUsers: [User] = []
                let dispatchGroup = DispatchGroup()
                
                for uid in memberUids {
                    dispatchGroup.enter()
                    CometChat.getUser(UID: uid, onSuccess: { user in
                        if let user = user {
                            fetchedUsers.append(user)
                            print("✅ [MENTIONS DEBUG] Fetched user: \(user.name ?? user.uid ?? "Unknown")")
                        } else {
                            print("⚠️ [MENTIONS DEBUG] User object is nil for UID: \(uid)")
                        }
                        dispatchGroup.leave()
                    }, onError: { error in
                        print("⚠️ [MENTIONS DEBUG] Failed to fetch user \(uid): \(error?.errorDescription ?? "Unknown")")
                        dispatchGroup.leave()
                    })
                }
                
                dispatchGroup.notify(queue: .main) {
                    self.groupMembers = fetchedUsers
                    print("✅ [MENTIONS DEBUG] Successfully fetched \(fetchedUsers.count) User objects for mention autocomplete")
                    if !fetchedUsers.isEmpty {
                        print("🔍 [MENTIONS DEBUG] Group members: \(fetchedUsers.map { $0.name ?? $0.uid ?? "Unknown" })")
                    } else {
                        print("⚠️ [MENTIONS DEBUG] No users were fetched - autocomplete will be empty")
                    }
                }
            }
        }, onError: { [weak self] error in
            print("❌ [MENTIONS DEBUG] Failed to fetch group members")
            if let error = error {
                print("❌ [MENTIONS DEBUG] Error code: \(error.errorCode)")
                print("❌ [MENTIONS DEBUG] Error description: \(error.errorDescription)")
            } else {
                print("❌ [MENTIONS DEBUG] Unknown error")
            }
        })
    }
    
    /// Detects "@" symbol and shows mention autocomplete
    private func handleMentionDetection(in textView: UITextView) {
        guard let text = textView.text,
              let selectedRange = textView.selectedTextRange else {
            print("🔍 [MENTIONS DEBUG] No text or selectedRange, hiding autocomplete")
            hideMentionAutocomplete()
            return
        }
        
        let cursorPosition = textView.offset(from: textView.beginningOfDocument, to: selectedRange.start)
        let textBeforeCursor = String(text.prefix(cursorPosition))
        
        print("🔍 [MENTIONS DEBUG] Text before cursor: '\(textBeforeCursor)'")
        
        // Find the last "@" symbol before cursor
        if let atIndex = textBeforeCursor.lastIndex(of: "@") {
            let indexAfterAt = textBeforeCursor.index(after: atIndex)
            let textAfterAt = String(textBeforeCursor[indexAfterAt...])
            
            print("🔍 [MENTIONS DEBUG] Found @ symbol, text after @: '\(textAfterAt)'")
            
            // Check if there's a space or newline after @ (mention is complete)
            if textAfterAt.contains(" ") || textAfterAt.contains("\n") {
                print("🔍 [MENTIONS DEBUG] Space/newline found after @, hiding autocomplete")
                hideMentionAutocomplete()
                return
            }
            
            // Get the query string after "@"
            let query = textAfterAt.lowercased()
            mentionStartIndex = textBeforeCursor.distance(from: textBeforeCursor.startIndex, to: atIndex)
            currentMentionQuery = query
            
            print("🔍 [MENTIONS DEBUG] Showing autocomplete with query: '\(query)'")
            // Show autocomplete
            showMentionAutocomplete(with: query)
        } else {
            print("🔍 [MENTIONS DEBUG] No @ symbol found, hiding autocomplete")
            hideMentionAutocomplete()
        }
    }
    
    /// Shows mention autocomplete table view
    private func showMentionAutocomplete(with query: String) {
        print("🔍 [MENTIONS DEBUG] showMentionAutocomplete called with query: '\(query)'")
        let filteredMembers = filterMembersForMention(query: query)
        print("🔍 [MENTIONS DEBUG] Filtered members count: \(filteredMembers.count)")
        
        guard !filteredMembers.isEmpty else {
            print("⚠️ [MENTIONS DEBUG] No filtered members, hiding autocomplete")
            hideMentionAutocomplete()
            return
        }
        
        if mentionAutocompleteView == nil {
            print("🔍 [MENTIONS DEBUG] Autocomplete view is nil, setting up...")
            setupMentionAutocompleteView()
        }
        
        guard let autocompleteView = mentionAutocompleteView else {
            print("❌ [MENTIONS DEBUG] Failed to create autocomplete view")
            return
        }
        
        isShowingMentionAutocomplete = true
        autocompleteView.isHidden = false
        autocompleteView.reloadData()
        
        print("🔍 [MENTIONS DEBUG] Autocomplete view is now visible: \(!autocompleteView.isHidden)")
        
        // Update height constraint based on number of results (max 5 visible, min 1)
        let rowCount = min(max(filteredMembers.count, 1), 5)
        let rowHeight: CGFloat = 60
        let totalHeight = CGFloat(rowCount) * rowHeight
        mentionAutocompleteHeightConstraint?.constant = totalHeight
        
        print("🔍 [MENTIONS DEBUG] Setting autocomplete height to: \(totalHeight)")
        
        UIView.animate(withDuration: 0.2) {
            self.view.layoutIfNeeded()
        }
    }
    
    /// Hides mention autocomplete
    private func hideMentionAutocomplete() {
        guard isShowingMentionAutocomplete else { return }
        isShowingMentionAutocomplete = false
        mentionAutocompleteView?.isHidden = true
        mentionAutocompleteHeightConstraint?.constant = 0
        
        UIView.animate(withDuration: 0.2) {
            self.view.layoutIfNeeded()
        }
    }
    
    /// Filters group members based on mention query
    private func filterMembersForMention(query: String) -> [User] {
        print("🔍 [MENTIONS DEBUG] filterMembersForMention called with query: '\(query)'")
        print("🔍 [MENTIONS DEBUG] Total group members available: \(groupMembers.count)")
        
        guard !groupMembers.isEmpty else {
            print("⚠️ [MENTIONS DEBUG] groupMembers array is empty!")
            return []
        }
        
        let currentUserId = CometChat.getLoggedInUser()?.uid
        print("🔍 [MENTIONS DEBUG] Current user ID: \(currentUserId ?? "nil")")
        
        if query.isEmpty {
            // Show all members except current user
            let filtered = groupMembers.filter { $0.uid != currentUserId }
            print("🔍 [MENTIONS DEBUG] Query empty, returning \(filtered.count) members (excluding current user)")
            return filtered
        } else {
            // Filter by name or uid
            let filtered = groupMembers.filter { member in
                guard member.uid != currentUserId else { return false }
                let name = (member.name ?? "").lowercased()
                let uid = (member.uid ?? "").lowercased()
                return name.contains(query) || uid.contains(query)
            }
            print("🔍 [MENTIONS DEBUG] Query '\(query)', returning \(filtered.count) filtered members")
            return filtered
        }
    }
    
    /// Sets up mention autocomplete table view
    private func setupMentionAutocompleteView() {
        print("🔍 [MENTIONS DEBUG] Setting up mention autocomplete view")
        let tableView = UITableView()
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.backgroundColor = .systemBackground
        tableView.layer.cornerRadius = 12
        tableView.layer.shadowColor = UIColor.black.cgColor
        tableView.layer.shadowOffset = CGSize(width: 0, height: 2)
        tableView.layer.shadowRadius = 8
        tableView.layer.shadowOpacity = 0.15
        tableView.separatorStyle = .singleLine
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 60, bottom: 0, right: 0)
        tableView.rowHeight = 60
        tableView.isScrollEnabled = true
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "MentionCell")
        tableView.tag = 1001 // Tag to identify mention autocomplete table view
        
        view.addSubview(tableView)
        print("🔍 [MENTIONS DEBUG] Autocomplete table view added to view hierarchy")
        
        mentionAutocompleteHeightConstraint = tableView.heightAnchor.constraint(equalToConstant: 0)
        
        NSLayoutConstraint.activate([
            tableView.leadingAnchor.constraint(equalTo: messageInputContainer.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: messageInputContainer.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: messageInputContainer.topAnchor, constant: -8),
            mentionAutocompleteHeightConstraint!
        ])
        
        mentionAutocompleteView = tableView
        tableView.isHidden = true
        print("✅ [MENTIONS DEBUG] Autocomplete view setup complete, initially hidden")
    }
    
    /// Loads avatar for mention autocomplete cell with fixed size
    private func loadMentionAvatar(for user: User, in cell: UITableViewCell, size: CGFloat) {
        guard let avatarUrl = user.avatar, !avatarUrl.isEmpty else {
            // Show initials as fallback
            let initials = String((user.name ?? user.uid ?? "?").prefix(1).uppercased())
            cell.imageView?.image = createAvatarImage(text: initials, size: size)
            cell.imageView?.layer.cornerRadius = size / 2
            cell.imageView?.clipsToBounds = true
            cell.imageView?.contentMode = .scaleAspectFill
            // Set fixed frame
            cell.imageView?.frame = CGRect(x: 0, y: 0, width: size, height: size)
            return
        }
        
        // Try to load as URL
        if let url = URL(string: avatarUrl) {
            URLSession.shared.dataTask(with: url) { [weak cell] data, response, error in
                guard let data = data,
                      error == nil,
                      let image = UIImage(data: data) else {
                    // Fallback to initials on error
                    DispatchQueue.main.async {
                        let initials = String((user.name ?? user.uid ?? "?").prefix(1).uppercased())
                        cell?.imageView?.image = self.createAvatarImage(text: initials, size: size)
                        cell?.imageView?.layer.cornerRadius = size / 2
                        cell?.imageView?.clipsToBounds = true
                        cell?.imageView?.contentMode = .scaleAspectFill
                        cell?.imageView?.frame = CGRect(x: 0, y: 0, width: size, height: size)
                    }
                    return
                }
                
                DispatchQueue.main.async {
                    // Resize image to fixed size to ensure consistency
                    let resizedImage = self.resizeImage(image, to: CGSize(width: size, height: size))
                    cell?.imageView?.image = resizedImage
                    cell?.imageView?.layer.cornerRadius = size / 2
                    cell?.imageView?.clipsToBounds = true
                    cell?.imageView?.contentMode = .scaleAspectFill
                    cell?.imageView?.frame = CGRect(x: 0, y: 0, width: size, height: size)
                    cell?.setNeedsLayout()
                }
            }.resume()
        } else if FileManager.default.fileExists(atPath: avatarUrl) {
            // Try as local file path
            if let image = UIImage(contentsOfFile: avatarUrl) {
                let resizedImage = resizeImage(image, to: CGSize(width: size, height: size))
                cell.imageView?.image = resizedImage
                cell.imageView?.layer.cornerRadius = size / 2
                cell.imageView?.clipsToBounds = true
                cell.imageView?.contentMode = .scaleAspectFill
                cell.imageView?.frame = CGRect(x: 0, y: 0, width: size, height: size)
            }
        } else {
            // Fallback to initials
            let initials = String((user.name ?? user.uid ?? "?").prefix(1).uppercased())
            cell.imageView?.image = createAvatarImage(text: initials, size: size)
            cell.imageView?.layer.cornerRadius = size / 2
            cell.imageView?.clipsToBounds = true
            cell.imageView?.contentMode = .scaleAspectFill
            cell.imageView?.frame = CGRect(x: 0, y: 0, width: size, height: size)
        }
    }
    
    /// Resizes an image to a specific size
    private func resizeImage(_ image: UIImage, to size: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
    
    /// Creates avatar image with initials
    private func createAvatarImage(text: String, size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { context in
            // Draw circle background with random color
            let rect = CGRect(origin: .zero, size: CGSize(width: size, height: size))
            let colors: [UIColor] = [.systemBlue, .systemGreen, .systemOrange, .systemPurple, .systemPink, .systemRed, .systemTeal]
            let color = colors[abs(text.hashValue) % colors.count]
            color.setFill()
            context.cgContext.fillEllipse(in: rect)
            
            // Draw text
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: size * 0.4, weight: .semibold),
                .foregroundColor: UIColor.white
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
    
    /// Formats mentions in text using CometChat's format: <@uid:USER_UID>
    private func formatMentionsInText(_ text: String) -> String {
        var formattedText = text
        let pattern = "@([A-Za-z0-9_]+)"
        
        do {
            let regex = try NSRegularExpression(pattern: pattern, options: [])
            let nsString = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsString.length))
            
            // Process matches in reverse order to maintain correct indices
            for match in matches.reversed() {
                let mentionText = nsString.substring(with: match.range(at: 1)) // Get text after @
                
                // Find matching user by name or uid
                if let user = groupMembers.first(where: { member in
                    let name = (member.name ?? "").lowercased()
                    let uid = (member.uid ?? "").lowercased()
                    return name == mentionText.lowercased() || uid == mentionText.lowercased()
                }), let uid = user.uid {
                    // Replace @username with <@uid:USER_UID>
                    let replacement = "<@uid:\(uid)>"
                    formattedText = (formattedText as NSString).replacingCharacters(in: match.range, with: replacement)
                }
            }
        } catch {
            print("⚠️ [MENTIONS] Error formatting mentions: \(error)")
        }
        
        return formattedText
    }
    
    /// Inserts mention into text view at current cursor position
    private func insertMention(_ user: User) {
        let textView = messageTextView
        guard let selectedRange = textView.selectedTextRange,
              let text = textView.text else { return }
        
        let cursorPosition = textView.offset(from: textView.beginningOfDocument, to: selectedRange.start)
        let textBeforeCursor = String(text.prefix(cursorPosition))
        
        // Find the @ symbol position
        guard let atIndex = textBeforeCursor.lastIndex(of: "@") else {
            hideMentionAutocomplete()
            return
        }
        
        let mentionStartPos = textBeforeCursor.distance(from: textBeforeCursor.startIndex, to: atIndex)
        let textAfterAt = String(textBeforeCursor[textBeforeCursor.index(after: atIndex)...])
        
        // Calculate range to replace (from @ to cursor)
        let rangeToReplace = NSRange(location: mentionStartPos, length: cursorPosition - mentionStartPos)
        
        // Get mention display name (prefer name, fallback to uid)
        let mentionName = user.name ?? user.uid ?? "Unknown"
        
        // Replace @query with @mentionName
        let newText = (text as NSString).replacingCharacters(in: rangeToReplace, with: "@\(mentionName) ")
        
        // Update text view
        textView.text = newText
        
        // Move cursor after the inserted mention
        if let newCursorPosition = textView.position(from: textView.beginningOfDocument, offset: mentionStartPos + mentionName.count + 2) {
            textView.selectedTextRange = textView.textRange(from: newCursorPosition, to: newCursorPosition)
        }
        
        hideMentionAutocomplete()
        updatePlaceholderVisibility()
    }
}

// MARK: - Text View Helper Methods
extension MainChatViewController {
    func updatePlaceholderVisibility() {
        placeholderLabel?.isHidden = !messageTextView.text.isEmpty
    }
    
    func resetTextViewToOriginalState() {
        messageTextView.text = nil
        messageTextView.isScrollEnabled = false
        updatePlaceholderVisibility()
        
        // Reset height to original (50pt container = 34pt text view + 16pt padding)
        inputContainerHeightConstraint.constant = 50
        
        // Update immediately for quick response
        view.layoutIfNeeded()
    }
    
    func updateInputContainerHeight() {
        // Calculate available width for text view
        // Account for: media button (30) + leading (12) + spacing (8) + send button (50) + trailing (12) + spacing (8)
        let mediaButtonWidth: CGFloat = 30 + 12 + 8
        let sendButtonWidth: CGFloat = 50 + 12 + 8
        let fixedWidth = view.bounds.width - mediaButtonWidth - sendButtonWidth
        
        // Ensure we have a valid width
        guard fixedWidth > 0 else { return }
        
        let newSize = messageTextView.sizeThatFits(CGSize(width: fixedWidth, height: .greatestFiniteMagnitude))
        let newHeight = min(max(newSize.height, 34), 120) // Min 34, max 120
        let containerHeight = newHeight + 16 // 8pt top + 8pt bottom padding
        
        inputContainerHeightConstraint.constant = containerHeight
        
        // Enable scrolling if content exceeds max height
        messageTextView.isScrollEnabled = newSize.height > 120
        
        // Update layout immediately without animation for responsiveness
        view.layoutIfNeeded()
    }
}

// MARK: - Media Actions
extension MainChatViewController {
    @objc func mediaButtonTapped() {
        // Dismiss keyboard immediately for quick response
        view.endEditing(true)
        
        let alert = UIAlertController(title: "Send Media", message: "Choose an option", preferredStyle: .actionSheet)
        
        alert.addAction(UIAlertAction(title: "Photo Library", style: .default) { [weak self] _ in
            self?.presentImagePicker(sourceType: .photoLibrary)
        })
        
        alert.addAction(UIAlertAction(title: "Camera", style: .default) { [weak self] _ in
            self?.presentImagePicker(sourceType: .camera)
        })
        
        alert.addAction(UIAlertAction(title: "Document", style: .default) { [weak self] _ in
            self?.presentDocumentPicker()
        })
        
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        
        // For iPad
        if let popover = alert.popoverPresentationController {
            popover.sourceView = mediaButton
            popover.sourceRect = mediaButton.bounds
        }
        
        present(alert, animated: true)
    }
    
    private func presentImagePicker(sourceType: UIImagePickerController.SourceType) {
        guard UIImagePickerController.isSourceTypeAvailable(sourceType) else {
            let alert = UIAlertController(title: "Error", message: "This source type is not available", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = self
        picker.allowsEditing = false
        present(picker, animated: true)
    }
    
    private func presentDocumentPicker() {
        // Use older API compatible with iOS 8.0+
        let picker = UIDocumentPickerViewController(documentTypes: ["public.item"], in: .import)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        present(picker, animated: true)
    }
    
    func sendMediaMessage(fileURL: URL, fileType: CometChat.MessageType) {
        let mediaMessage = createMediaMessage(fileURL: fileURL.absoluteString, messageType: fileType)
        
        CometChat.sendMediaMessage(
            message: mediaMessage,
            onSuccess: { [weak self] message in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.messages.append(message)
                    // Update latest outgoing message cache
                    if message.sender?.uid == CometChat.getLoggedInUser()?.uid {
                        self.updateLatestOutgoingMessageId()
                    }
                    self.tableView.reloadData()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        self.scrollToBottom()
                    }
                }
            },
            onError: { error in
                print("Media sending failed: \(error?.errorDescription ?? "")")
            }
        )
    }
}

extension MainChatViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)
        
        if let image = info[.originalImage] as? UIImage {
            // Save image to temporary file
            if let imageData = image.jpegData(compressionQuality: 0.8) {
                let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
                do {
                    try imageData.write(to: tempURL)
                    sendMediaMessage(fileURL: tempURL, fileType: .image)
                } catch {
                    print("Failed to save image: \(error)")
                }
            }
        }
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
}

extension MainChatViewController: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let fileURL = urls.first else { return }
        
        // Copy file to temporary location (UIDocumentPicker gives temporary access)
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileURL.lastPathComponent)
        
        do {
            if FileManager.default.fileExists(atPath: tempURL.path) {
                try FileManager.default.removeItem(at: tempURL)
            }
            try FileManager.default.copyItem(at: fileURL, to: tempURL)
            sendMediaMessage(fileURL: tempURL, fileType: .file)
        } catch {
            print("Failed to copy file: \(error)")
        }
    }
    
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        controller.dismiss(animated: true)
    }
}

extension MainChatViewController: EmojiPickerDelegate {
    func didSelectEmoji(_ emoji: String) {
        guard let message = currentActionMessage else { return }
        
        // For 1-on-1 chats: Remove existing reaction before adding new one
        let existingReactions = message.reactions
        if !existingReactions.isEmpty {
            // Remove all existing reactions first
            let dispatchGroup = DispatchGroup()
            let uniqueReactions = Set(existingReactions.map { $0.reaction })
            
            for existingEmoji in uniqueReactions {
                dispatchGroup.enter()
                CometChat.removeReaction(messageId: message.id, reaction: existingEmoji, onSuccess: { [weak self] updatedMessage in
                    // Update immediately after each removal
                    DispatchQueue.main.async {
                        self?.updateMessageInArray(updatedMessage)
                    }
                    dispatchGroup.leave()
                }, onError: { _ in
                    dispatchGroup.leave()
                })
            }
            
            // After removing existing reactions, add the new one
            dispatchGroup.notify(queue: .main) {
                CometChat.addReaction(messageId: message.id, reaction: emoji, onSuccess: { [weak self] updatedMessage in
                    print("Custom reaction added successfully")
                    // Update immediately in the UI
                    DispatchQueue.main.async {
                        self?.updateMessageInArray(updatedMessage)
                    }
                }, onError: { error in
                    print("Failed to add custom reaction: \(error?.errorDescription ?? "")")
                })
            }
        } else {
            // No existing reactions, just add the new one
            CometChat.addReaction(messageId: message.id, reaction: emoji, onSuccess: { [weak self] updatedMessage in
                print("Custom reaction added successfully")
                // Update immediately in the UI
                DispatchQueue.main.async {
                    self?.updateMessageInArray(updatedMessage)
                }
            }, onError: { error in
                print("Failed to add custom reaction: \(error?.errorDescription ?? "")")
            })
        }
    }
}



