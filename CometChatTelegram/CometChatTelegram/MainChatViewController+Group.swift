//
//  MainChatViewController+Group.swift
//  CometChatTelegram
//
//  Extension for Group Chat Functionality
//  Keeps group-related code separate from main chat controller
//

import UIKit
import CometChatSDK

extension MainChatViewController {
    
    // MARK: - Group Info Button Setup
    
    func setupGroupInfoButton() {
        // Only show info button for group chats
        guard receiverType == .group else { return }
        
        let infoButton = UIBarButtonItem(
            image: UIImage(systemName: "info.circle"),
            style: .plain,
            target: self,
            action: #selector(showGroupInfo)
        )
        
        navigationItem.rightBarButtonItem = infoButton
    }
    
    @objc private func showGroupInfo() {
        guard let guid = receiverGuid else { return }
        
        let groupInfoVC = GroupInfoViewController(groupGuid: guid)
        navigationController?.pushViewController(groupInfoVC, animated: true)
    }
}
