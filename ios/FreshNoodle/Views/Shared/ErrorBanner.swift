import SwiftUI

/// Inline error message shown at the top of a form or list. Returns an empty
/// view when there's nothing to show so call sites can embed it unconditionally.
struct ErrorBanner: View {
    let message: String?

    var body: some View {
        if let message {
            Text(message)
                .font(.footnote)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color.red.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}
