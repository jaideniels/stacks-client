//
//  UserData.swift
//  stacks
//
//  Created by jaydan on 12/9/21.
//

import Foundation
import Combine

let TEMP_STACK_ID = -1
let MIN_SCORE = 1
let MAX_SCORE = 5

final class Model: ObservableObject {
    static let singleton = Model()
    
    @Published var stacks = [Stack]()
    @Published var token = String()
    @Published var showAddButton = false
    @Published var onAddButton : (() -> Void)?
    @Published var forceUpdate = false
    @Published var scores = [Int : Score]()

    static func getModel() -> Model {
        return singleton
    }
    
    func updateScore(score : Score) {
        scores[score.clue_id] = score
    }
    
    // Read-only: an unscored clue gets a fresh MIN_SCORE Score that is NOT stored here.
    // It's stored when the player first scores it (Game.adjustScore -> updateScore).
    // Never insert into `scores` here: this is called while views render (GameView.init
    // runs for every row of StacksView), and publishing then is undefined behavior.
    func getScore(clue_id: Int) -> Score {
        return scores[clue_id] ?? Score(clue_id: clue_id, score: MIN_SCORE)
    }

    // Fraction of the way from every clue at MIN_SCORE (0.0) to every clue at MAX_SCORE (1.0).
    // Read-only, so it's safe to call while views are rendering.
    func progress(stack: Stack) -> Double {
        var earned = 0
        var possible = 0
        for card in stack.cards {
            for clue in card.clues {
                let score = scores[clue.id]?.score ?? MIN_SCORE
                earned += min(max(score, MIN_SCORE), MAX_SCORE) - MIN_SCORE
                possible += MAX_SCORE - MIN_SCORE
            }
        }
        return possible == 0 ? 0 : Double(earned) / Double(possible)
    }
    
    func ensureTempStack() {
        for (index, stack) in stacks.enumerated() {
            if stack.id == TEMP_STACK_ID {
                stacks.remove(at: index)
            }
        }
        let tempStack = Stack.createTempStack()
        stacks.append(tempStack)
    }

    func getTempStack() -> Stack? {
        for stack in stacks {
            if stack.id == TEMP_STACK_ID {
                return stack
            }
        }
        return nil;
    }
    
    func getTempStackIndex() -> Int {
        for (index, stack) in stacks.enumerated() {
            if stack.id == TEMP_STACK_ID {
                return index
            }
        }
        return -1
    }
    
    func getTempCard() -> Card? {
        for stack in stacks {
            if stack.id == TEMP_STACK_ID {
                for card in stack.cards {
                    if card.id == TEMP_STACK_ID {
                        return card
                    }
                }
            }
        }
        return nil;
    }
}
