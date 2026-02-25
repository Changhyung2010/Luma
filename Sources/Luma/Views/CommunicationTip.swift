import SwiftUI
#if canImport(TipKit)
import TipKit

@available(iOS 17.0, *)
struct CommunicationTip: Tip {
    var title: Text {
        Text("Build Sentences")
    }

    var message: Text? {
        Text("Tap symbols to add them to your sentence. Tap the Speak button when you are ready.")
    }

    var image: Image? {
        Image(systemName: "hand.wave.fill")
    }
}
#endif
