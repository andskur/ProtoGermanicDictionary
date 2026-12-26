import SwiftUI
import UIKit

/// Central helper for dismissing the active software keyboard from any SwiftUI or UIKit screen.
@MainActor
public enum KeyboardDismissal {
    public static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

private struct BackgroundTapKeyboardDismissModifier: ViewModifier {
    func body(content: Content) -> some View {
        content.background(BackgroundTapInstaller())
    }
}

private struct BackgroundTapInstaller: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> HostProbeView {
        let view = HostProbeView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.onAttach = { [weak coordinator = context.coordinator] attachedView in
            coordinator?.attachIfNeeded(from: attachedView)
        }
        return view
    }

    func updateUIView(_ uiView: HostProbeView, context: Context) {
        context.coordinator.attachIfNeeded(from: uiView)
    }

    static func dismantleUIView(_ uiView: HostProbeView, coordinator: Coordinator) {
        coordinator.detach()
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private weak var targetView: UIView?
        private var tapRecognizer: UITapGestureRecognizer?

        func attachIfNeeded(from probe: UIView) {
            guard let host = findHostView(from: probe) else { return }
            if targetView === host, tapRecognizer != nil {
                return
            }
            detach()

            let recognizer = UITapGestureRecognizer(target: self, action: #selector(handleTap))
            recognizer.cancelsTouchesInView = false
            recognizer.delaysTouchesBegan = false
            recognizer.delaysTouchesEnded = false
            recognizer.delegate = self
            host.addGestureRecognizer(recognizer)
            targetView = host
            tapRecognizer = recognizer
        }

        func detach() {
            if let tapRecognizer, let targetView {
                targetView.removeGestureRecognizer(tapRecognizer)
            }
            tapRecognizer = nil
            targetView = nil
        }

        @objc private func handleTap() {
            KeyboardDismissal.dismiss()
        }

        private func findHostView(from probe: UIView) -> UIView? {
            var responder: UIResponder? = probe
            while let current = responder {
                if let vc = current as? UIViewController {
                    return vc.view
                }
                responder = current.next
            }
            return probe.window
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            // Only act when an input is currently first responder; avoid interfering when no keyboard is up.
            guard let window = touch.view?.window, window.findFirstResponder() != nil else {
                return false
            }
            // Do not dismiss when tapping inside a text input itself.
            var view: UIView? = touch.view
            while let current = view {
                if current is UITextField || current is UITextView || current is UISearchBar || current is UITextInput {
                    return false
                }
                // Respect SwiftUI/UIKit clear buttons or controls inside a search box header area.
                if let label = current.accessibilityLabel, label == "Clear search" {
                    return false
                }
                view = current.superview
            }
            return true
        }
    }

    final class HostProbeView: UIView {
        var onAttach: ((UIView) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil {
                onAttach?(self)
            }
        }
    }
}

private extension UIView {
    func findFirstResponder() -> UIView? {
        if isFirstResponder {
            return self
        }
        for subview in subviews {
            if let found = subview.findFirstResponder() {
                return found
            }
        }
        return nil
    }
}

public extension View {
    /// Dismisses the software keyboard when tapping outside any text input while keeping
    /// first-tap activation on buttons, links, list rows, and controls.
    func dismissKeyboardOnBackgroundTap() -> some View {
        modifier(BackgroundTapKeyboardDismissModifier())
    }
}
