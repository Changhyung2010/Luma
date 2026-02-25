import SwiftUI
import UIKit

class HapticsManager: ObservableObject {
    private let impactGenerator = UIImpactFeedbackGenerator(style: .light)
    private let notificationGenerator = UINotificationFeedbackGenerator()

    private var hapticsEnabled: Bool {
        if UserDefaults.standard.object(forKey: AppSettingsKeys.hapticsEnabled) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: AppSettingsKeys.hapticsEnabled)
    }
    
    func lightTap() {
        guard hapticsEnabled else { return }
        impactGenerator.impactOccurred()
    }
    
    func successTap() {
        guard hapticsEnabled else { return }
        notificationGenerator.notificationOccurred(.success)
    }
    
    func errorTap() {
        guard hapticsEnabled else { return }
        // .warning feels less harsh than .error for this app
        notificationGenerator.notificationOccurred(.warning)
    }
}
