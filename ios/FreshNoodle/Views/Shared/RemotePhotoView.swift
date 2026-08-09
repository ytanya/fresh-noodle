import SwiftUI

/// Loads a delivery photo served from the backend's `/uploads` static route.
/// `photoUrl` is a server-relative path (e.g. "/uploads/abc.jpg"); resolve it
/// against `AppConfig.baseURL` since the API returns relative URLs.
struct RemotePhotoView: View {
    let photoUrl: String
    var cornerRadius: CGFloat = 8

    private var resolvedURL: URL? {
        URL(string: photoUrl, relativeTo: AppConfig.baseURL)
    }

    var body: some View {
        AsyncImage(url: resolvedURL) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            case .failure:
                placeholder(systemImage: "photo.badge.exclamationmark")
            case .empty:
                placeholder(systemImage: "photo")
                    .overlay(ProgressView())
            @unknown default:
                placeholder(systemImage: "photo")
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }

    private func placeholder(systemImage: String) -> some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.15))
            .overlay(Image(systemName: systemImage).foregroundStyle(.secondary))
    }
}
