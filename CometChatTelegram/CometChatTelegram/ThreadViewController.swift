//
//  ThreadViewController.swift
//  CometChatTelegram
//
//  Created by Aditya
//

import UIKit
import CometChatSDK

class ThreadViewController: UIViewController,
                            UITableViewDataSource,
                            UITableViewDelegate,
                            CometChatMessageDelegate {
    
    private let tableView = UITableView()
    private let messageInputContainer = UIView()
    private let messageTextField = UITextField()
    private let sendButton = UIButton(type: .system)
    
    private let parentMessage: BaseMessage
    private let receiverUid: String
    private let receiverName: String
    private let listenerId: String
    
    private var messages: [BaseMessage] = []
    private var messagesRequest: MessagesRequest?
    private var bottomConstraint: NSLayoutConstraint!
    
    // MARK: - Init
    
    init(parentMessage: BaseMessage, receiverUid: String, receiverName: String) {
        self.parentMessage = parentMessage
        self.receiverUid = receiverUid
        self.receiverName = receiverName
        self.listenerId = "thread-\(parentMessage.id)"
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "Thread"
        
        setupParentMessageView()
        setupInputBar()
        setupTableView()
        fetchThreadMessages()
        
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        CometChat.addMessageListener(listenerId, self)
    }
    
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        CometChat.removeMessageListener(listenerId)
    }
    
    // MARK: - Setup Parent Message View
    
    private func setupParentMessageView() {
        let parentView = UIView()
        parentView.backgroundColor = .systemBackground
        parentView.layer.borderWidth = 0.5
        parentView.layer.borderColor = UIColor.separator.cgColor
        parentView.translatesAutoresizingMaskIntoConstraints = false
        
        // Container for message bubble
        let bubbleContainer = UIView()
        bubbleContainer.backgroundColor = .systemGray6
        bubbleContainer.layer.cornerRadius = 12
        bubbleContainer.translatesAutoresizingMaskIntoConstraints = false
        
        // Sender name
        let nameLabel = UILabel()
        nameLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        nameLabel.textColor = .label
        nameLabel.text = parentMessage.sender?.name ?? "User"
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Message text
        let messageLabel = UILabel()
        messageLabel.numberOfLines = 2
        messageLabel.font = .systemFont(ofSize: 14)
        messageLabel.textColor = .secondaryLabel
        
        if let textMessage = parentMessage as? TextMessage {
            messageLabel.text = textMessage.text
        } else {
            messageLabel.text = "Message"
        }
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        
        // Arrow indicator
        let arrowIcon = UIImageView(image: UIImage(systemName: "arrow.turn.down.right"))
        arrowIcon.tintColor = .systemBlue
        arrowIcon.contentMode = .scaleAspectFit
        arrowIcon.translatesAutoresizingMaskIntoConstraints = false
        
        bubbleContainer.addSubview(nameLabel)
        bubbleContainer.addSubview(messageLabel)
        parentView.addSubview(bubbleContainer)
        parentView.addSubview(arrowIcon)
        view.addSubview(parentView)
        
        NSLayoutConstraint.activate([
            parentView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            parentView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            parentView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            parentView.heightAnchor.constraint(equalToConstant: 80),
            
            arrowIcon.leadingAnchor.constraint(equalTo: parentView.leadingAnchor, constant: 16),
            arrowIcon.centerYAnchor.constraint(equalTo: parentView.centerYAnchor),
            arrowIcon.widthAnchor.constraint(equalToConstant: 20),
            arrowIcon.heightAnchor.constraint(equalToConstant: 20),
            
            bubbleContainer.leadingAnchor.constraint(equalTo: arrowIcon.trailingAnchor, constant: 12),
            bubbleContainer.trailingAnchor.constraint(equalTo: parentView.trailingAnchor, constant: -16),
            bubbleContainer.centerYAnchor.constraint(equalTo: parentView.centerYAnchor),
            bubbleContainer.heightAnchor.constraint(equalToConstant: 60),
            
            nameLabel.topAnchor.constraint(equalTo: bubbleContainer.topAnchor, constant: 8),
            nameLabel.leadingAnchor.constraint(equalTo: bubbleContainer.leadingAnchor, constant: 12),
            nameLabel.trailingAnchor.constraint(equalTo: bubbleContainer.trailingAnchor, constant: -12),
            
            messageLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 4),
            messageLabel.leadingAnchor.constraint(equalTo: bubbleContainer.leadingAnchor, constant: 12),
            messageLabel.trailingAnchor.constraint(equalTo: bubbleContainer.trailingAnchor, constant: -12),
            messageLabel.bottomAnchor.constraint(lessThanOrEqualTo: bubbleContainer.bottomAnchor, constant: -8)
        ])
    }
    
    // MARK: - Fetch Thread Messages
    
    private func fetchThreadMessages() {
        let builder = MessagesRequest.MessageRequestBuilder()
            .setParentMessageId(parentMessageId: parentMessage.id)
            .set(limit: 50)
            .has(reactions: true)
        
        messagesRequest = builder.build()
        
        messagesRequest?.fetchPrevious(
            onSuccess: { [weak self] (messages: [BaseMessage]?) in
                guard let self = self, let messages = messages else { return }
                
                DispatchQueue.main.async {
                    self.messages = messages.sorted {
                        $0.sentAt < $1.sentAt
                    }
                    
                    self.tableView.reloadData()
                    self.tableView.layoutIfNeeded()
                    self.scrollToBottom()
                }
            },
            onError: { error in
                print("Thread message fetch failed: \(error?.errorDescription ?? "")")
            }
        )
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
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 80),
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
        messageTextField.placeholder = "Reply in thread..."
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
        
        let textMessage = TextMessage(
            receiverUid: receiverUid,
            text: text,
            receiverType: .user
        )
        textMessage.parentMessageId = parentMessage.id
        
        CometChat.sendTextMessage(
            message: textMessage,
            onSuccess: { [weak self] message in
                guard let self = self else { return }
                
                DispatchQueue.main.async {
                    self.messages.append(message)
                    self.tableView.reloadData()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        self.scrollToBottom()
                    }
                    self.messageTextField.text = nil
                }
            },
            onError: { error in
                print("Thread message sending failed: \(error?.errorDescription ?? "")")
            }
        )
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
        
        cell.configure(message: message, isOutgoing: isOutgoing)
        return cell
    }
    
    // MARK: - CometChatMessageDelegate
    
    func onTextMessageReceived(textMessage: TextMessage) {
        // Only show messages that belong to this thread
        guard textMessage.parentMessageId == parentMessage.id else { return }
        
        if messages.contains(where: { $0.id == textMessage.id }) { return }
        
        DispatchQueue.main.async {
            self.messages.append(textMessage)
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
        DispatchQueue.main.async {
            if let index = self.messages.firstIndex(where: { $0.id == message.id }) {
                self.messages.remove(at: index)
                self.tableView.deleteRows(at: [IndexPath(row: index, section: 0)], with: .fade)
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
    
    private func refetchMessage(at index: Int, messageId: Int) {
        // Create a new request to fetch this specific message with reactions
        let builder = MessagesRequest.MessageRequestBuilder()
            .setParentMessageId(parentMessageId: parentMessage.id)
            .set(limit: 50)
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
        // Only show messages that belong to this thread
        guard mediaMessage.parentMessageId == parentMessage.id else { return }
        
        if messages.contains(where: { $0.id == mediaMessage.id }) { return }
        
        DispatchQueue.main.async {
            self.messages.append(mediaMessage)
            self.tableView.reloadData()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.scrollToBottom()
            }
        }
    }
    
    func onCustomMessageReceived(customMessage: CustomMessage) {
        // Only show messages that belong to this thread
        guard customMessage.parentMessageId == parentMessage.id else { return }
        
        if messages.contains(where: { $0.id == customMessage.id }) { return }
        
        DispatchQueue.main.async {
            self.messages.append(customMessage)
            self.tableView.reloadData()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.scrollToBottom()
            }
        }
    }
}
