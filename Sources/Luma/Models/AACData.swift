import SwiftUI

struct CommunicationSymbol: Identifiable, Equatable {
    let id = UUID()
    let emoji: String
    let label: String
    let category: CommunicationCategory

    var localizedLabel: String {
        AppLocalizer.text(label)
    }
}

enum CommunicationCategory: CaseIterable {
    case needs
    case feelings
    case people
    case actions

    var titleKey: String {
        switch self {
        case .needs:
            return "Needs"
        case .feelings:
            return "Feelings"
        case .people:
            return "People"
        case .actions:
            return "Actions"
        }
    }

    var title: String {
        AppLocalizer.text(titleKey)
    }
    
    var icon: String {
        switch self {
        case .needs: return "drop.fill"
        case .feelings: return "face.smiling.fill"
        case .people: return "person.2.fill"
        case .actions: return "figure.walk"
        }
    }
}

struct CommunicationSymbolLibrary {
    static let symbols: [CommunicationSymbol] = [
        // Needs
        CommunicationSymbol(emoji: "💧", label: "Water", category: .needs),
        CommunicationSymbol(emoji: "🍽️", label: "Food", category: .needs),
        CommunicationSymbol(emoji: "🚽", label: "Bathroom", category: .needs),
        CommunicationSymbol(emoji: "😴", label: "Sleep", category: .needs),
        CommunicationSymbol(emoji: "💊", label: "Medicine", category: .needs),
        // Feelings
        CommunicationSymbol(emoji: "😊", label: "Happy", category: .feelings),
        CommunicationSymbol(emoji: "😢", label: "Sad", category: .feelings),
        CommunicationSymbol(emoji: "😰", label: "Worried", category: .feelings),
        CommunicationSymbol(emoji: "😤", label: "Frustrated", category: .feelings),
        CommunicationSymbol(emoji: "😣", label: "Pain", category: .feelings),
        // People
        CommunicationSymbol(emoji: "👨‍⚕️", label: "Doctor", category: .people),
        CommunicationSymbol(emoji: "👨‍👩‍👧", label: "Family", category: .people),
        CommunicationSymbol(emoji: "👩", label: "Nurse", category: .people),
        CommunicationSymbol(emoji: "🙋", label: "Me", category: .people),
        CommunicationSymbol(emoji: "🤝", label: "Help", category: .people),
        // Actions
        CommunicationSymbol(emoji: "📞", label: "Call", category: .actions),
        CommunicationSymbol(emoji: "🚶", label: "Walk", category: .actions),
        CommunicationSymbol(emoji: "🛑", label: "Stop", category: .actions),
        CommunicationSymbol(emoji: "✅", label: "Yes", category: .actions),
        CommunicationSymbol(emoji: "❌", label: "No", category: .actions)
    ]
}
