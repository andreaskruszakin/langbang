import Foundation

// MARK: - Reward Quote

public struct RewardQuote: Equatable, Identifiable, Sendable {
    public enum Rarity: String, CaseIterable, Equatable, Sendable, Codable {
        case common
        case rare
        case epic
        case legendary

        public var rank: Int {
            switch self {
            case .common: return 0
            case .rare: return 1
            case .epic: return 2
            case .legendary: return 3
            }
        }
    }

    public let id: String
    public let text: String
    public let author: String
    public let field: String
    public let era: String
    public let rarity: Rarity

    public init(
        text: String,
        author: String,
        field: String,
        era: String,
        rarity: Rarity
    ) {
        self.id = Self.makeID(text: text, author: author, field: field, era: era)
        self.text = text
        self.author = author
        self.field = field
        self.era = era
        self.rarity = rarity
    }

    private static func makeID(
        text: String,
        author: String,
        field: String,
        era: String
    ) -> String {
        [author, field, era, text]
            .map { component in
                component
                    .lowercased()
                    .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
            }
            .joined(separator: "|")
    }
}

// MARK: - Reward Card State

public struct RewardCardState: Equatable, Sendable {
    public let progressValue: Int
    public let cooldownUntil: Date?
    public let pendingQuoteID: String?
    public let updatedAt: Date

    public init(
        progressValue: Int,
        cooldownUntil: Date?,
        pendingQuoteID: String?,
        updatedAt: Date = Date.now
    ) {
        self.progressValue = progressValue
        self.cooldownUntil = cooldownUntil
        self.pendingQuoteID = pendingQuoteID
        self.updatedAt = updatedAt
    }
}

// MARK: - Unlocked Reward Quote

public struct UnlockedRewardQuote: Equatable, Identifiable, Sendable {
    public let quote: RewardQuote
    public let unlockedAt: Date?

    public var id: String {
        quote.id
    }

    public init(quote: RewardQuote, unlockedAt: Date?) {
        self.quote = quote
        self.unlockedAt = unlockedAt
    }
}

// MARK: - Reward Quote Library

public enum RewardQuoteLibrary {
    public static func random() -> RewardQuote {
        nextQuote(excluding: []) ?? commonQuotes[0]
    }

    public static func nextQuote(excluding consumedIDs: Set<String>) -> RewardQuote? {
        let availableQuotes = allQuotes.filter { !consumedIDs.contains($0.id) }
        guard !availableQuotes.isEmpty else { return nil }

        let quotesByAvailableRarity = Dictionary(grouping: availableQuotes, by: \.rarity)
        let rarity = randomRarity(availableRarities: Set(quotesByAvailableRarity.keys))
        let rarityQuotes = quotesByAvailableRarity[rarity] ?? availableQuotes
        return rarityQuotes.randomElement()
    }

    public static func quote(id: String) -> RewardQuote? {
        allQuotes.first { $0.id == id }
    }

    public static func quotes(ids: [String]) -> [RewardQuote] {
        ids.compactMap(quote(id:))
    }

    private static func randomRarity(
        availableRarities: Set<RewardQuote.Rarity>
    ) -> RewardQuote.Rarity {
        let weightedRarities: [(RewardQuote.Rarity, Double)] = [
            (.common, 0.46),
            (.rare, 0.31),
            (.epic, 0.18),
            (.legendary, 0.05)
        ]
        let filteredWeights = weightedRarities.filter { availableRarities.contains($0.0) }
        guard !filteredWeights.isEmpty else { return .common }

        let roll = Double.random(in: 0...1)
        let totalWeight = filteredWeights.reduce(0) { $0 + $1.1 }
        var threshold = 0.0

        for (rarity, weight) in filteredWeights {
            threshold += weight / totalWeight
            if roll <= threshold {
                return rarity
            }
        }

        return filteredWeights.last?.0 ?? .common
    }

    private static let quotesByRarity: [RewardQuote.Rarity: [RewardQuote]] = [
        .common: commonQuotes,
        .rare: rareQuotes,
        .epic: epicQuotes,
        .legendary: legendaryQuotes
    ]

    private static let allQuotes: [RewardQuote] =
        commonQuotes + rareQuotes + epicQuotes + legendaryQuotes

    private static let commonQuotes: [RewardQuote] = [
        RewardQuote(
            text: "What you do every day matters more than what you do once in a while.",
            author: "Gretchen Rubin",
            field: "Habits",
            era: "Modern",
            rarity: .common
        ),
        RewardQuote(
            text: "The secret of getting ahead is getting started.",
            author: "Mark Twain",
            field: "Action",
            era: "1835",
            rarity: .common
        ),
        RewardQuote(
            text: "Small deeds done are better than great deeds planned.",
            author: "Peter Marshall",
            field: "Execution",
            era: "1902",
            rarity: .common
        ),
        RewardQuote(
            text: "Well done is better than well said.",
            author: "Benjamin Franklin",
            field: "Discipline",
            era: "1706",
            rarity: .common
        ),
        RewardQuote(
            text: "The happiness of your life depends upon the quality of your thoughts.",
            author: "Marcus Aurelius",
            field: "Stoicism",
            era: "121 AD",
            rarity: .common
        ),
        RewardQuote(
            text: "First say to yourself what you would be; then do what you must do.",
            author: "Epictetus",
            field: "Stoicism",
            era: "50 AD",
            rarity: .common
        ),
        RewardQuote(
            text: "It is not that we have a short time to live, but that we waste much of it.",
            author: "Seneca",
            field: "Stoicism",
            era: "4 BC",
            rarity: .common
        ),
        RewardQuote(
            text: "The soul is dyed the color of its thoughts.",
            author: "Marcus Aurelius",
            field: "Stoicism",
            era: "121 AD",
            rarity: .common
        ),
        RewardQuote(
            text: "What lies in our power to do lies in our power not to do.",
            author: "Aristotle",
            field: "Philosophy",
            era: "384 BC",
            rarity: .common
        ),
        RewardQuote(
            text: "I count him braver who conquers his desires than him who conquers his enemies.",
            author: "Aristotle",
            field: "Philosophy",
            era: "384 BC",
            rarity: .common
        ),
        RewardQuote(
            text: "The unexamined life is not worth living for a human being.",
            author: "Socrates",
            field: "Philosophy",
            era: "470 BC",
            rarity: .common
        ),
        RewardQuote(
            text: "We are what we repeatedly think; the mind shapes the world we see.",
            author: "Buddha",
            field: "Spirituality",
            era: "563 BC",
            rarity: .common
        ),
        RewardQuote(
            text: "Better to conquer yourself than a thousand battles.",
            author: "Buddha",
            field: "Spirituality",
            era: "563 BC",
            rarity: .common
        ),
        RewardQuote(
            text: "The man who moves a mountain begins by carrying away small stones.",
            author: "Confucius",
            field: "Philosophy",
            era: "551 BC",
            rarity: .common
        ),
        RewardQuote(
            text: "When it is obvious that the goals cannot be reached, do not adjust the goals, adjust the action steps.",
            author: "Confucius",
            field: "Philosophy",
            era: "551 BC",
            rarity: .common
        ),
        RewardQuote(
            text: "Mastering others is strength; mastering yourself is true power.",
            author: "Lao Tzu",
            field: "Taoism",
            era: "6th C. BC",
            rarity: .common
        ),
        RewardQuote(
            text: "Long is the way and hard that leads up to light.",
            author: "John Milton",
            field: "Literature",
            era: "1608",
            rarity: .common
        ),
        RewardQuote(
            text: "The future depends on what you do today.",
            author: "Mahatma Gandhi",
            field: "Leadership",
            era: "1869",
            rarity: .common
        ),
        RewardQuote(
            text: "What you get by achieving your goals is not as important as what you become by achieving them.",
            author: "Zig Ziglar",
            field: "Motivation",
            era: "1926",
            rarity: .common
        ),
        RewardQuote(
            text: "Success is the sum of small efforts, repeated day in and day out.",
            author: "Robert Collier",
            field: "Self-Help",
            era: "1885",
            rarity: .common
        ),
        RewardQuote(
            text: "Act as if what you do makes a difference. It does.",
            author: "William James",
            field: "Psychology",
            era: "1842",
            rarity: .common
        ),
        RewardQuote(
            text: "You cannot dream yourself into a character; you must hammer and forge yourself one.",
            author: "James A. Froude",
            field: "History",
            era: "1818",
            rarity: .common
        ),
        RewardQuote(
            text: "We first make our habits, and then our habits make us.",
            author: "John Dryden",
            field: "Literature",
            era: "1631",
            rarity: .common
        ),
        RewardQuote(
            text: "Circumstances do not make the man; they reveal him to himself.",
            author: "James Allen",
            field: "Philosophy",
            era: "1864",
            rarity: .common
        ),
        RewardQuote(
            text: "What you do speaks so loudly that I cannot hear what you say.",
            author: "Ralph Waldo Emerson",
            field: "Philosophy",
            era: "1803",
            rarity: .common
        ),
        RewardQuote(
            text: "Go confidently in the direction of your dreams. Live the life you have imagined.",
            author: "Henry David Thoreau",
            field: "Philosophy",
            era: "1817",
            rarity: .common
        ),
        RewardQuote(
            text: "Energy and persistence conquer all things.",
            author: "Benjamin Franklin",
            field: "Statesmanship",
            era: "1706",
            rarity: .common
        ),
        RewardQuote(
            text: "In the long run, we shape our lives, and we shape ourselves.",
            author: "Eleanor Roosevelt",
            field: "Leadership",
            era: "1884",
            rarity: .common
        ),
        RewardQuote(
            text: "It always seems impossible until it is done.",
            author: "Nelson Mandela",
            field: "Leadership",
            era: "1918",
            rarity: .common
        )
    ]

    private static let rareQuotes: [RewardQuote] = [
        RewardQuote(
            text: "We are what we repeatedly do. Excellence, then, is not an act but a habit.",
            author: "Will Durant",
            field: "Habits",
            era: "1885",
            rarity: .rare
        ),
        RewardQuote(
            text: "Successful people start before they feel ready.",
            author: "TunnelVision",
            field: "Momentum",
            era: "Original",
            rarity: .rare
        ),
        RewardQuote(
            text: "Consistency is a form of self-respect.",
            author: "TunnelVision",
            field: "Identity",
            era: "Original",
            rarity: .rare
        ),
        RewardQuote(
            text: "You have power over your mind, not outside events; strength begins when you remember the difference.",
            author: "Marcus Aurelius",
            field: "Stoicism",
            era: "121 AD",
            rarity: .rare
        ),
        RewardQuote(
            text: "No great thing is created suddenly; habits are the slow work of many days.",
            author: "Epictetus",
            field: "Stoicism",
            era: "50 AD",
            rarity: .rare
        ),
        RewardQuote(
            text: "Most powerful is the one who has himself in his own power.",
            author: "Seneca",
            field: "Stoicism",
            era: "4 BC",
            rarity: .rare
        ),
        RewardQuote(
            text: "When you arise in the morning, think what a privilege it is to be alive, to think, to act, to love.",
            author: "Marcus Aurelius",
            field: "Stoicism",
            era: "121 AD",
            rarity: .rare
        ),
        RewardQuote(
            text: "We are the sum of our actions, and therefore our habits make all the difference.",
            author: "Aristotle",
            field: "Philosophy",
            era: "384 BC",
            rarity: .rare
        ),
        RewardQuote(
            text: "Be as you wish to seem.",
            author: "Socrates",
            field: "Philosophy",
            era: "470 BC",
            rarity: .rare
        ),
        RewardQuote(
            text: "What you think, you become; what you feel, you attract; what you imagine, you create.",
            author: "Buddha",
            field: "Spirituality",
            era: "563 BC",
            rarity: .rare
        ),
        RewardQuote(
            text: "The will to win is not nearly as important as the will to prepare.",
            author: "Confucius",
            field: "Philosophy",
            era: "551 BC",
            rarity: .rare
        ),
        RewardQuote(
            text: "A journey of a thousand miles is sustained by each step that follows the last.",
            author: "Lao Tzu",
            field: "Taoism",
            era: "6th C. BC",
            rarity: .rare
        ),
        RewardQuote(
            text: "Strength does not come from physical capacity. It comes from an indomitable will.",
            author: "Mahatma Gandhi",
            field: "Leadership",
            era: "1869",
            rarity: .rare
        ),
        RewardQuote(
            text: "People often say that motivation does not last. Neither does bathing; that is why we recommend it daily.",
            author: "Zig Ziglar",
            field: "Motivation",
            era: "1926",
            rarity: .rare
        ),
        RewardQuote(
            text: "Your present circumstances do not determine where you can go; they merely determine where you start.",
            author: "Nido Qubein",
            field: "Motivation",
            era: "1948",
            rarity: .rare
        ),
        RewardQuote(
            text: "The chains of habit are too weak to be felt until they are too strong to be broken.",
            author: "Samuel Johnson",
            field: "Literature",
            era: "1709",
            rarity: .rare
        ),
        RewardQuote(
            text: "You are today where your thoughts have brought you; you will be tomorrow where your thoughts take you.",
            author: "James Allen",
            field: "Philosophy",
            era: "1864",
            rarity: .rare
        ),
        RewardQuote(
            text: "That which we persist in doing becomes easier to do; not that the nature of the thing has changed, but our power to do has increased.",
            author: "Ralph Waldo Emerson",
            field: "Philosophy",
            era: "1803",
            rarity: .rare
        ),
        RewardQuote(
            text: "What you get by achieving your goals is not as important as what you become in the process.",
            author: "Henry David Thoreau",
            field: "Philosophy",
            era: "1817",
            rarity: .rare
        ),
        RewardQuote(
            text: "You must do the things you think you cannot do.",
            author: "Eleanor Roosevelt",
            field: "Leadership",
            era: "1884",
            rarity: .rare
        ),
        RewardQuote(
            text: "The greatest glory in living lies not in never falling, but in rising every time we fall.",
            author: "Nelson Mandela",
            field: "Leadership",
            era: "1918",
            rarity: .rare
        )
    ]

    private static let epicQuotes: [RewardQuote] = [
        RewardQuote(
            text: "First say to yourself what you would be; and then do what you have to do.",
            author: "Epictetus",
            field: "Stoicism",
            era: "50 AD",
            rarity: .epic
        ),
        RewardQuote(
            text: "Discipline is choosing what you want most over what you want now.",
            author: "Abraham Lincoln",
            field: "Focus",
            era: "1809",
            rarity: .epic
        ),
        RewardQuote(
            text: "Waste no more time debating what a good person should be. Be one.",
            author: "Marcus Aurelius",
            field: "Stoicism",
            era: "121 AD",
            rarity: .epic
        ),
        RewardQuote(
            text: "Freedom is found not in having all you want, but in wanting only what is in your power.",
            author: "Epictetus",
            field: "Stoicism",
            era: "50 AD",
            rarity: .epic
        ),
        RewardQuote(
            text: "Luck is what happens when preparation meets opportunity.",
            author: "Seneca",
            field: "Stoicism",
            era: "4 BC",
            rarity: .epic
        ),
        RewardQuote(
            text: "To enjoy the things we ought and to hate the things we ought has the greatest bearing on excellence of character.",
            author: "Aristotle",
            field: "Philosophy",
            era: "384 BC",
            rarity: .epic
        ),
        RewardQuote(
            text: "All that we are is the result of what we have thought.",
            author: "Buddha",
            field: "Spirituality",
            era: "563 BC",
            rarity: .epic
        ),
        RewardQuote(
            text: "He who conquers himself is the mightiest warrior.",
            author: "Confucius",
            field: "Philosophy",
            era: "551 BC",
            rarity: .epic
        ),
        RewardQuote(
            text: "Care about what other people think and you will always be their prisoner.",
            author: "Lao Tzu",
            field: "Taoism",
            era: "6th C. BC",
            rarity: .epic
        ),
        RewardQuote(
            text: "The greatest discovery of my generation is that a human being can alter his life by altering his attitudes.",
            author: "William James",
            field: "Psychology",
            era: "1842",
            rarity: .epic
        ),
        RewardQuote(
            text: "Self-control is strength. Right thought is mastery. Calmness is power.",
            author: "James Allen",
            field: "Philosophy",
            era: "1864",
            rarity: .epic
        ),
        RewardQuote(
            text: "The only person you are destined to become is the person you decide to be.",
            author: "Ralph Waldo Emerson",
            field: "Philosophy",
            era: "1803",
            rarity: .epic
        ),
        RewardQuote(
            text: "By failing to prepare, you are preparing to fail.",
            author: "Benjamin Franklin",
            field: "Statesmanship",
            era: "1706",
            rarity: .epic
        ),
        RewardQuote(
            text: "Nothing can stop the person with the right mental attitude from achieving his goal.",
            author: "Thomas Jefferson",
            field: "Statesmanship",
            era: "1743",
            rarity: .epic
        ),
        RewardQuote(
            text: "Long-term consistency beats short-term intensity.",
            author: "Bruce Lee",
            field: "Martial Arts",
            era: "1940",
            rarity: .epic
        )
    ]

    private static let legendaryQuotes: [RewardQuote] = [
        RewardQuote(
            text: "A person is what they do, not what they say they will do.",
            author: "Carl Jung",
            field: "Identity",
            era: "1875",
            rarity: .legendary
        ),
        RewardQuote(
            text: "You become what you give your attention to.",
            author: "Epictetus",
            field: "Attention",
            era: "50 AD",
            rarity: .legendary
        ),
        RewardQuote(
            text: "Do not pray for an easy life; pray for the strength to endure a difficult one.",
            author: "Bruce Lee",
            field: "Martial Arts",
            era: "1940",
            rarity: .legendary
        )
    ]
}
