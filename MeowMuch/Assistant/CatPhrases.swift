import Foundation

/// What the cat has to say about a task, shown beside the notch. The task's name is in the
/// open island. Kept short, because there's only room for about 17 letters.
enum CatPhrases {
    /// How long each one stays before the next.
    static let duration: TimeInterval = 10

    static func all(for state: AssistantSession.State) -> [String] {
        switch state {
        case .working: ["Meowch is cooking", "Stirring the pot", "Paws at work", "Chef's on it"]
        case .needsInput: ["Psst, hooman!", "Chef needs you", "Meow? Your turn"]
        case .finished: ["Dinner is ready!", "Purrfect!", "Order up, meow!"]
        case .failed: ["Burnt the dinner", "Cat-astrophe!", "Hairball! Oops"]
        }
    }
}

extension AssistantSession {
    /// The phrase to show right now. Each task starts with a different one.
    func catPhrase(at now: Date = Date()) -> String {
        let phrases = CatPhrases.all(for: state)
        let turn = Int(max(0, now.timeIntervalSince(stateSince)) / CatPhrases.duration)
        return phrases[abs(turn + Int(startedAt.timeIntervalSinceReferenceDate)) % phrases.count]
    }
}
