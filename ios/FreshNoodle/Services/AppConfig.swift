import Foundation

/// Points the app at the Fresh Noodle backend.
///
/// v1 runs the backend locally (see `/backend/README.md`) rather than against
/// a deployed cloud instance — there's no hosting/credentials story in this
/// MVP's scope. iOS Simulator can reach a Mac's `localhost` directly; a
/// physical device needs the Mac's LAN IP (e.g. "http://192.168.1.20:4000")
/// with both devices on the same network. Update `baseURL` accordingly, or
/// wire this to a build setting/scheme environment variable in Xcode.
enum AppConfig {
    static let baseURL = URL(string: "http://localhost:4000")!
}
