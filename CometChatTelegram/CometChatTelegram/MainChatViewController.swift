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
    private let messageTextField = UITextField()
    private let sendButton = UIButton(type: .system)
    
    private let receiverUid: String
    private let receiverName: String
    private let listenerId: String
    
    private var messages: [BaseMessage] = []
    private var messagesRequest: MessagesRequest?
    private var bottomConstraint: NSLayoutConstraint!
    private var replyCounts: [Int: Int] = [:] // messageId -> reply count
    private var messageBeingEdited: TextMessage? // Track message being edited
    private var deletedMessageIds: Set<Int> = [] // Track locally deleted message IDs
    
    // Empty state view
    private let emptyStateView = UIView()
    private let emptyStateLabel = UILabel()
    private let emptyStateNameLabel = UILabel()
    
    // MARK: - Init
    
    init(receiverUid: String, receiverName: String) {
        self.receiverUid = receiverUid
        self.receiverName = receiverName
        self.listenerId = "chat-\(receiverUid)"
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let titleView = UIView()
        
        let nameLabel = UILabel()
        nameLabel.text = receiverName
        nameLabel.font = .boldSystemFont(ofSize: 17)
        
        let statusLabel = UILabel()
        statusLabel.text = "online"
        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textColor = .systemGreen
        
        let stack = UIStackView(arrangedSubviews: [nameLabel, statusLabel])
        stack.axis = .vertical
        stack.alignment = .center
        
        titleView.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: titleView.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: titleView.centerYAnchor)
        ])
        
        navigationItem.titleView = titleView
        tableView.estimatedRowHeight = 100
        tableView.rowHeight = UITableView.automaticDimension
        setupInputBar()
        setupTableView()
        setupEmptyState()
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
    
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        CometChat.removeMessageListener(listenerId)
    }
    
    // MARK: - Fetch History
    
    private func fetchMessageHistory() {
        
        let builder = MessagesRequest.MessageRequestBuilder()
            .set(uid: receiverUid)
            .set(limit: 50)
            .has(reactions: true)
            .hideReplies(hide: true)
            .hideDeletedMessages(hide: true) // Don't fetch deleted messages from server
        
        messagesRequest = builder.build()
        
        print("🔍 [DEBUG] Fetching messages for chat with receiverUid: \(receiverUid)")
        print("🔍 [DEBUG] Request settings: hideDeletedMessages=true, limit=50, hideReplies=true")
        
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
            tableView.bottomAnchor.constraint(equalTo: messageInputContainer.topAnchor)
        ])
    }
    
    private func setupInputBar() {
        messageInputContainer.translatesAutoresizingMaskIntoConstraints = false
        messageInputContainer.backgroundColor = .secondarySystemBackground
        view.addSubview(messageInputContainer)
        
        bottomConstraint = messageInputContainer.bottomAnchor.constraint(
            equalTo: view.safeAreaLayoutGuide.bottomAnchor
        )
        
        NSLayoutConstraint.activate([
            messageInputContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            messageInputContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomConstraint,
            messageInputContainer.heightAnchor.constraint(equalToConstant: 50)
        ])
        
        messageTextField.translatesAutoresizingMaskIntoConstraints = false
        messageTextField.placeholder = "Message"
        messageTextField.borderStyle = .roundedRect
        messageInputContainer.addSubview(messageTextField)
        
        sendButton.translatesAutoresizingMaskIntoConstraints = false
        sendButton.setTitle("Send", for: .normal)
        sendButton.addTarget(self, action: #selector(sendTapped), for: .touchUpInside)
        messageInputContainer.addSubview(sendButton)
        
        NSLayoutConstraint.activate([
            messageTextField.leadingAnchor.constraint(equalTo: messageInputContainer.leadingAnchor, constant: 12),
            messageTextField.centerYAnchor.constraint(equalTo: messageInputContainer.centerYAnchor),
            messageTextField.trailingAnchor.constraint(equalTo: sendButton.leadingAnchor, constant: -8),
            
            sendButton.trailingAnchor.constraint(equalTo: messageInputContainer.trailingAnchor, constant: -12),
            sendButton.centerYAnchor.constraint(equalTo: messageInputContainer.centerYAnchor)
        ])
        
        setupKeyboardHandling()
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
        guard let text = messageTextField.text, !text.isEmpty else { return }
        
        // Check if we're editing a message
        if let messageToEdit = messageBeingEdited {
            // OPTIMISTIC UPDATE: Update UI immediately before server responds
            if let index = self.messages.firstIndex(where: { $0.id == messageToEdit.id }) {
                // Create updated message with new text immediately
                let optimisticMessage = TextMessage(receiverUid: receiverUid, text: text, receiverType: .user)
                optimisticMessage.id = messageToEdit.id
                optimisticMessage.sentAt = messageToEdit.sentAt
                optimisticMessage.sender = messageToEdit.sender
                optimisticMessage.reactions = messageToEdit.reactions
                
                // Update immediately in UI
                self.messages[index] = optimisticMessage
                self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                
                // Clear editing state immediately
                self.messageBeingEdited = nil
                self.messageTextField.text = nil
            }
            
            // Edit existing message (Telegram behavior - replace old message with new text)
            let editedMessage = TextMessage(receiverUid: receiverUid, text: text, receiverType: .user)
            editedMessage.id = messageToEdit.id
            
            CometChat.edit(message: editedMessage, onSuccess: { [weak self] editedMessage in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    
                    // Update message in array with server response (may have additional metadata)
                    if let index = self.messages.firstIndex(where: { $0.id == messageToEdit.id }) {
                        self.messages[index] = editedMessage
                        self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                    }
                }
            }, onError: { [weak self] error in
                print("Edit failed: \(error.errorDescription)")
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    // Revert optimistic update on error
                    if let index = self.messages.firstIndex(where: { $0.id == messageToEdit.id }) {
                        self.messages[index] = messageToEdit
                        self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                    }
                    // Clear editing state on error
                    self.messageBeingEdited = nil
                    let alert = UIAlertController(title: "Error", message: "Failed to edit message: \(error.errorDescription)", preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: "OK", style: .default))
                    self.present(alert, animated: true)
                }
            })
        } else {
            // Send new message
            let textMessage = TextMessage(
                receiverUid: receiverUid,
                text: text,
                receiverType: .user
            )
            
            CometChat.sendTextMessage(
                message: textMessage,
                onSuccess: { [weak self] message in
                    guard let self = self else { return }
                    
                    DispatchQueue.main.async {
                        self.messages.append(message)
                        self.updateEmptyStateVisibility()
                        self.tableView.reloadData()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                            self.scrollToBottom()
                        }
                        self.messageTextField.text = nil
                    }
                },
                onError: { error in
                    print("Sending failed: \(error?.errorDescription ?? "")")
                }
            )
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
    
    // MARK: - UITableViewDataSource
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        messages.count
    }
    
    func tableView(_ tableView: UITableView,
                   cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        
        let cell = tableView.dequeueReusableCell(
            withIdentifier: MessageBubbleCell.identifier,
            for: indexPath
        ) as! MessageBubbleCell
        
        let message = messages[indexPath.row]
        let myUid = CometChat.getLoggedInUser()?.uid
        let isOutgoing = message.sender?.uid == myUid
        let replyCount = replyCounts[message.id] ?? 0
        
        cell.configure(message: message, isOutgoing: isOutgoing, replyCount: replyCount)
        cell.onLongPress = { [weak self] message in
            self?.showMessageActions(for: message)
        }
        cell.onReplyCountTap = { [weak self] message in
            self?.replyInThread(message: message)
        }
        cell.onReactionTap = { [weak self] message in
            self?.showReactionRemoveSheet(for: message)
        }
        return cell
    }
    
    func tableView(_ tableView: UITableView, shouldShowMenuForRowAt indexPath: IndexPath) -> Bool {
        return false // We handle long press manually
    }
    
    // MARK: - Message Actions
    
    private var currentActionMessage: BaseMessage?
    private var currentReactionMessage: BaseMessage?
    
    private var menuView: MessageActionMenuView?
    private var messageCell: MessageBubbleCell?
    
    private func showReactionRemoveSheet(for message: BaseMessage) {
        currentReactionMessage = message
        
        let removeSheet = ReactionRemoveBottomSheet()
        removeSheet.delegate = self
        removeSheet.present(from: self)
    }
    
    private func showMessageActions(for message: BaseMessage) {
        let myUid = CometChat.getLoggedInUser()?.uid
        let isMyMessage = message.sender?.uid == myUid
        
        // Only show menu for own messages (Telegram behavior)
        guard isMyMessage else { return }
        
        currentActionMessage = message
        
        let menuView = MessageActionMenuView()
        menuView.delegate = self
        menuView.configure(isMyMessage: true)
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
                
                // Get the bubble frame in view coordinates
                let bubbleFrameInView = cell.bubbleView.convert(cell.bubbleView.bounds, to: self.view)
                
                // Validate the frame
                guard bubbleFrameInView.width > 0 && bubbleFrameInView.height > 0,
                      bubbleFrameInView.minX >= 0,
                      bubbleFrameInView.minY >= 0 else {
                    return
                }
                
                // Show menu with bubble frame, background dimming, and message animation
                menuView.show(in: self.view, aboveMessageFrame: bubbleFrameInView, isOutgoing: true, messageCell: cell, inputContainer: self.messageInputContainer, message: message)
            }
        }
    }
    
    private func replyInThread(message: BaseMessage) {
        let threadVC = ThreadViewController(parentMessage: message, receiverUid: receiverUid, receiverName: receiverName)
        navigationController?.pushViewController(threadVC, animated: true)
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
    
    private func editMessage(message: TextMessage) {
        // Put message text in text field for editing (Telegram behavior)
        messageBeingEdited = message
        messageTextField.text = message.text
        messageTextField.becomeFirstResponder()
        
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
            if !uniqueReactions.isEmpty {
                let dispatchGroup = DispatchGroup()
                
                for emoji in uniqueReactions {
                    dispatchGroup.enter()
                    CometChat.removeReaction(messageId: message.id, reaction: emoji, onSuccess: { _ in
                        dispatchGroup.leave()
                    }, onError: { error in
                        print("Failed to remove reaction \(emoji): \(error?.errorDescription ?? "")")
                        dispatchGroup.leave()
                    })
                }
                
                // After all reactions are removed, delete the message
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
                    print("🗑️ [DEBUG] Removing message from local array at index \(index)")
                    self?.messages.remove(at: index)
                    self?.updateEmptyStateVisibility()
                    self?.tableView.deleteRows(at: [IndexPath(row: index, section: 0)], with: .fade)
                    print("🗑️ [DEBUG] Message removed from UI. Remaining messages: \(self?.messages.count ?? 0)")
                } else {
                    print("⚠️ [DEBUG] Message ID=\(messageId) not found in local array after deletion")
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
        guard
            textMessage.receiverUid == receiverUid ||
                textMessage.sender?.uid == receiverUid
        else { return }
        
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
            self.updateEmptyStateVisibility()
            self.tableView.reloadData()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.scrollToBottom()
            }
        }
    }
    
    func onMessageEdited(message: BaseMessage) {
        DispatchQueue.main.async {
            if let index = self.messages.firstIndex(where: { $0.id == message.id }) {
                self.messages[index] = message
                self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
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
        
        DispatchQueue.main.async {
            // Add to local deleted set
            self.deletedMessageIds.insert(message.id)
            print("🗑️ [DEBUG] Added message ID=\(message.id) to deletedMessageIds set via delegate. Total deleted: \(self.deletedMessageIds.count)")
            
            if let index = self.messages.firstIndex(where: { $0.id == message.id }) {
                print("🗑️ [DEBUG] Removing deleted message from UI at index \(index)")
                self.messages.remove(at: index)
                self.updateEmptyStateVisibility()
                self.tableView.deleteRows(at: [IndexPath(row: index, section: 0)], with: .fade)
                print("🗑️ [DEBUG] Message removed from UI. Remaining messages: \(self.messages.count)")
            } else {
                print("⚠️ [DEBUG] Deleted message ID=\(message.id) not found in local messages array")
            }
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
    private func updateMessageInArray(_ updatedMessage: BaseMessage) {
        if let index = messages.firstIndex(where: { $0.id == updatedMessage.id }) {
            messages[index] = updatedMessage
            tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
        }
    }
    
    private func refetchMessage(at index: Int, messageId: Int) {
        // Create a new request to fetch this specific message with reactions
        let builder = MessagesRequest.MessageRequestBuilder()
            .set(uid: receiverUid)
            .set(limit: 1)
            .has(reactions: true)
        
        let request = builder.build()
        
        // Fetch previous messages and find the one we need
        request.fetchPrevious(onSuccess: { [weak self] messages in
            guard let self = self,
                  let messages = messages,
                  let updatedMessage = messages.first(where: { $0.id == messageId }) else {
                // If we can't find it, just reload the cell
                DispatchQueue.main.async {
                    if index < self?.messages.count ?? 0 {
                        self?.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                    }
                }
                return
            }
            
            DispatchQueue.main.async {
                if index < self.messages.count {
                    self.messages[index] = updatedMessage
                    self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                }
            }
        }, onError: { [weak self] error in
            // If refetch fails, just reload the cell
            DispatchQueue.main.async {
                if let self = self, index < self.messages.count {
                    self.tableView.reloadRows(at: [IndexPath(row: index, section: 0)], with: .none)
                }
            }
        })
    }
    
    func onMediaMessageReceived(mediaMessage: MediaMessage) {
        print("📥 [DEBUG] onMediaMessageReceived: ID=\(mediaMessage.id), MediaURL=\(mediaMessage.attachment?.fileUrl ?? "no URL"), deletedAt=\(mediaMessage.deletedAt), parentMessageId=\(mediaMessage.parentMessageId)")
        
        guard
            mediaMessage.receiverUid == receiverUid ||
                mediaMessage.sender?.uid == receiverUid
        else {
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
        guard
            customMessage.receiverUid == receiverUid ||
                customMessage.sender?.uid == receiverUid
        else { return }
        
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
        // Handle read receipts if needed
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
    
    func didSelectReplyInThread() {
        guard let message = currentActionMessage else { return }
        replyInThread(message: message)
    }
    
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
                print("Failed to remove reaction: \(error?.errorDescription ?? "")")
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
                    }, onError: { _ in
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
            print("Failed to remove reaction: \(error?.errorDescription ?? "")")
        })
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



