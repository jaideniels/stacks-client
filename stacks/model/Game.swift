//
//  Game.swift
//  stacks
//
//  Created by jaydan on 12/10/21.
//

import Foundation


class Game {
    var stack : Stack
    var card : Card?
    var clue : Clue?
    var facts : [Fact]?
    var score : Score?
    var learning : Bool = true
    var learningDeck : [Card] = []
    
    var index = 0
    let learningDeckSize : Int = 5
    
    init (stack : Stack)
    {
        self.stack = stack;
        updateLearningDeck()
        nextCard()
    }
    
    // Looks the score up at swipe time rather than using the one cached in nextCard(),
    // because server scores can arrive after the card was dealt.
    private func adjustScore(by delta: Int) {
        guard let bangClue = clue else { return }
        let model = Model.getModel()
        let bangScore = model.getScore(clue_id: bangClue.id)
        bangScore.score = min(max(bangScore.score + delta, MIN_SCORE), MAX_SCORE)
        self.score = bangScore

        // Score is a class, so mutating it doesn't publish; setting it in the model does,
        // which stores it and refreshes the progress rings in StacksView.
        model.updateScore(score: bangScore)
        StacksService.putScore(score: bangScore)  { score in

        }
    }

    func noit() {
        adjustScore(by: 1)
    }

    func dunnoit() {
        adjustScore(by: -1)
    }
    
    func cardLearned(inCard : Card?) -> Bool {
        
        if let activeCard = inCard {
            let model = Model.getModel()
            
            var totalScore = 0
            for clue in activeCard.clues {
                totalScore += model.getScore(clue_id: clue.id).score
            }
            
            let averageScore = totalScore / activeCard.clues.count
            
            if averageScore < 5 {
                return false
            }
            
            return true;
        } else {
            return false
        }
    }
    
    func updateLearningDeck() {
        
        learningDeck.removeAll()
        
        for candidateCard in stack.cards {
            if !cardLearned(inCard:candidateCard) {
                learningDeck.append(candidateCard)
            }
            
            if learningDeck.count == 5 {
                self.learning = true;
                return
            }
        }
        
        self.learning = false
    }
    
    func nextCard() {
        if learning && cardLearned(inCard:self.card) {
            updateLearningDeck()
        }

        var activeStack = stack.cards
        if learning {
            activeStack = learningDeck
        }
        
        // Clear game state if no cards available
        guard !activeStack.isEmpty else {
            clearGameState()
            return
        }
        
        // Find next card (avoiding current card if possible)
        var nextCard: Card
        repeat {
            nextCard = activeStack.randomElement()!
        } while self.card != nil && nextCard == self.card && activeStack.count > 1
        
        // Set up new card state
        self.card = nextCard
        self.clue = nextCard.clues.randomElement()
        self.facts = nextCard.facts
        self.score = clue.map { Model.getModel().getScore(clue_id: $0.id) }
    }
    
    private func clearGameState() {
        self.card = nil
        self.clue = nil
        self.facts = nil
        self.score = nil
    }
}
