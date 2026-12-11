import Foundation

public struct UsersAuConfiguration: Sendable {
    public let issuer: URL
    public let clientID: String
    public let redirectURL: URL
    public let scopes: [String]

    /// Use the tenant's primary HTTPS origin and the exact redirect URL registered for this app.
    public init(
        issuer: URL,
        clientID: String,
        redirectURL: URL,
        scopes: [String] = ["openid", "profile", "email"]
    ) throws {
        guard let origin = URLComponents(url: issuer, resolvingAgainstBaseURL: false),
              origin.scheme == "https", let host = origin.host, !host.isEmpty,
              origin.user == nil, origin.password == nil, origin.query == nil, origin.fragment == nil,
              origin.path.isEmpty || origin.path == "/",
              !clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw UsersAuError.invalidConfiguration
        }
        guard let redirect = URLComponents(url: redirectURL, resolvingAgainstBaseURL: false),
              let scheme = redirect.scheme, redirect.user == nil, redirect.password == nil,
              redirect.query == nil, redirect.fragment == nil,
              redirect.percentEncodedPath.hasPrefix("/"), redirect.percentEncodedPath.count > 1,
              redirect.percentEncodedPath == redirect.path, !redirect.path.contains(" "),
              redirect.path.components(separatedBy: "/").allSatisfy({ $0 != "." && $0 != ".." }),
              Self.validRedirect(redirect, scheme: scheme) else {
            throw UsersAuError.invalidConfiguration
        }
        var normalizedOrigin = origin
        normalizedOrigin.path = ""
        guard let issuer = normalizedOrigin.url else { throw UsersAuError.invalidConfiguration }
        guard scopes.contains("openid"),
              scopes.allSatisfy({ !$0.isEmpty && $0.rangeOfCharacter(from: .whitespacesAndNewlines) == nil }) else {
            throw UsersAuError.invalidConfiguration
        }
        self.issuer = issuer
        self.clientID = clientID
        self.redirectURL = redirectURL
        self.scopes = scopes
    }

    var authorizationURL: URL { issuer.appendingPathComponent("oauth/authorize") }
    var tokenURL: URL { issuer.appendingPathComponent("oauth/token") }
    var userInfoURL: URL { issuer.appendingPathComponent("api/user") }

    /// Open in the system browser to end the Users.au browser session.
    /// The app should remove its own stored tokens separately.
    public var browserLogoutURL: URL { issuer.appendingPathComponent("logout") }

    private static func validRedirect(_ redirect: URLComponents, scheme: String) -> Bool {
        if scheme == "https" {
            return redirect.host?.isEmpty == false && redirect.port == nil
        }
        // RFC 8252 private-use schemes use a reversed domain. iOS uses the hostless form.
        let labels = scheme.split(separator: ".", omittingEmptySubsequences: false)
        return labels.count >= 3 && labels.allSatisfy { !$0.isEmpty }
            && redirect.host == nil && redirect.port == nil
            && redirect.string?.hasPrefix("\(scheme):/") == true
            && redirect.string?.hasPrefix("\(scheme)://") == false
    }
}
