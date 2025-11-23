//
//  SwipeAction.swift
//  Job Swipe
//
//  Created by Vlad Kistenev on 16.07.2025.
//

import Foundation

enum SwipeAction: String, CaseIterable, Codable {
    case like = "like"
    case dislike = "dislike"
    case favorite = "favorite"
    case undo = "undo"
    
    var emoji: String {
        switch self {
        case .like:
            return "❤️"
        case .dislike:
            return "✕"
        case .favorite:
            return "⭐"
        case .undo:
            return "↶"
        }
    }
    
    var description: String {
        switch self {
        case .like:
            return "Like"
        case .dislike:
            return "Pass"
        case .favorite:
            return "Favorite"
        case .undo:
            return "Undo"
        }
    }
} 