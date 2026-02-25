import SwiftUI
import UIKit

/// A SwiftUI text editor that explicitly registers Apple Pencil Scribble support
/// via `UIScribbleInteraction` and `UIScribbleInteractionDelegate`.
///
/// Drop-in replacement for `TextEditor` on the reflection inputs. All SwiftUI
/// layout modifiers (`.frame`, `.padding`, `.background`, `.font`, …) applied
/// outside this view continue to work normally.
struct ScribbleTextEditor: UIViewRepresentable {

    @Binding var text: String

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextView {
        let textView = UITextView()
        textView.delegate = context.coordinator

        // Clear background so SwiftUI's .background() modifier controls the fill.
        textView.backgroundColor = .clear

        // Match SwiftUI TextEditor defaults.
        textView.font = UIFont.preferredFont(forTextStyle: .body)
        textView.adjustsFontForContentSizeCategory = true
        textView.isScrollEnabled = false

        // Register an explicit UIScribbleInteraction so Scribble is active and
        // configurable even when the system would otherwise suppress it.
        let scribble = UIScribbleInteraction(delegate: context.coordinator)
        textView.addInteraction(scribble)

        return textView
    }

    func updateUIView(_ textView: UITextView, context: Context) {
        // Avoid resetting the cursor position on every SwiftUI re-render.
        if textView.text != text {
            textView.text = text
        }

        // Propagate font changes (e.g. from Dynamic Type updates).
        textView.font = UIFont.preferredFont(forTextStyle: .body)
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, UITextViewDelegate, UIScribbleInteractionDelegate {

        private let parent: ScribbleTextEditor

        init(_ parent: ScribbleTextEditor) {
            self.parent = parent
        }

        // MARK: UITextViewDelegate

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
        }

        // MARK: UIScribbleInteractionDelegate

        /// Allow Scribble at any location inside the text view.
        func scribbleInteractionShouldBeginAtLocation(
            _ interaction: UIScribbleInteraction,
            location: CGPoint
        ) -> Bool {
            return true
        }

        /// Become first responder so the text insertion point is ready as soon
        /// as the user begins writing with Apple Pencil.
        func scribbleInteractionWillBeginWriting(_ interaction: UIScribbleInteraction) {
            interaction.view?.becomeFirstResponder()
        }

        func scribbleInteractionDidFinishWriting(_ interaction: UIScribbleInteraction) {
            // No extra teardown needed; text is already synced via textViewDidChange.
        }
    }
}
