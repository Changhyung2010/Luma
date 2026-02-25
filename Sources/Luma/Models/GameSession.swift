import Foundation

struct GameSession: Codable, Identifiable {
    var id = UUID()
    var startTime: Date
    var endTime: Date?
    var memoryScore: Double = 0
    var attentionScore: Double = 0
    var languageScore: Double = 0
    var completed: Bool = false
    
    
}
