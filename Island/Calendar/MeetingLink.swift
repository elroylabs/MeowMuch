import Foundation

/// Finds the video call link in an event.
enum MeetingLink {
    /// Looks through the pieces of text in order and returns the first call link.
    static func find(in texts: [String?]) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        else { return nil }
        for text in texts.compactMap({ $0 }) {
            let range = NSRange(text.startIndex..., in: text)
            for match in detector.matches(in: text, range: range) {
                guard let url = match.url.map(unwrapped) else { continue }
                if service(for: url) != nil { return url }
            }
        }
        return nil
    }

    /// Nil unless it's a secure link to a call on a service we know.
    static func service(for url: URL) -> String? {
        guard url.scheme?.lowercased() == "https", let host = url.host()?.lowercased() else { return nil }
        // Match whole domains, so "zoom.us.example.com" doesn't count.
        func isOn(_ domain: String) -> Bool { host == domain || host.hasSuffix("." + domain) }
        let path = url.path().lowercased()

        if isOn("zoom.us") || isOn("zoomgov.com") {
            // Skip Zoom's help pages and phone number lists.
            return ["/j/", "/my/", "/s/", "/w/"].contains(where: path.contains) ? "Zoom" : nil
        }
        if host == "meet.google.com" { return path.count > 1 ? "Meet" : nil }
        if isOn("teams.microsoft.com") || isOn("teams.live.com") {
            return path.contains("/meet") ? "Teams" : nil
        }
        if isOn("webex.com") {
            return ["/meet/", "/join/", "j.php"].contains(where: path.contains) ? "Webex" : nil
        }
        return nil
    }

    /// Outlook hides links behind its own address. Get the real one.
    private static func unwrapped(_ url: URL) -> URL {
        guard url.host()?.hasSuffix(".safelinks.protection.outlook.com") == true,
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let inner = items.first(where: { $0.name == "url" })?.value.flatMap(URL.init(string:))
        else { return url }
        return inner
    }
}
