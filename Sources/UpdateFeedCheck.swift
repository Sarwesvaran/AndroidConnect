import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// This is a reachability check only. Sparkle remains responsible for authenticating
// and installing updates; no archive is installed by this code.
final class FeedXMLCheck: NSObject, XMLParserDelegate {
    private(set) var hasRSS = false
    private(set) var hasItem = false
    private(set) var hasArchive = false
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String]) {
        if elementName == "rss" { hasRSS = true }
        if elementName == "item" { hasItem = true }
        if elementName == "enclosure", let url = attributeDict["url"], URL(string: url)?.scheme == "https", let signature = attributeDict["sparkle:edSignature"], Data(base64Encoded: signature)?.count == 64 { hasArchive = true }
    }
}

enum UpdateFeedCheck {
    static func inspect(_ url: URL) async -> (Bool, String) {
        do {
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
            request.setValue("application/rss+xml, application/xml, text/xml, */*", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return (false, "No HTTP response from GitHub.") }
            guard http.statusCode == 200 else {
                if http.statusCode == 404 { return (false, "HTTP 404: No public appcast.xml at this URL. Publish a non-draft release as Latest and attach appcast.xml.") }
                return (false, "GitHub returned HTTP \(http.statusCode). Check repository access and network connectivity.")
            }
            guard data.count <= 2_000_000 else { return (false, "Update feed is unexpectedly large.") }
            let check = FeedXMLCheck()
            let parser = XMLParser(data: data)
            parser.shouldResolveExternalEntities = false
            parser.delegate = check
            guard parser.parse(), check.hasRSS, check.hasItem, check.hasArchive else { return (false, "The URL returned data, but it is not an RSS appcast with a signed HTTPS archive.") }
            return (true, "Public update feed reachable. Sparkle will verify the update when checking/installing.")
        } catch { return (false, "Feed request failed: \(error.localizedDescription)") }
    }
}
