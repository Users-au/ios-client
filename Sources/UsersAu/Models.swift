import Foundation

public enum UsersAuError: Error, Equatable, LocalizedError {
    case invalidConfiguration
    case unsupportedRedirect
    case signInInProgress
    case cancelled
    case authorizationFailed
    case tokenRequestFailed
    case missingRefreshToken
    case invalidResponse
    case userInfoRequestFailed(status: Int)

    public var errorDescription: String? {
        switch self {
        case .invalidConfiguration: return "Check the tenant, client ID, redirect URL, and scopes."
        case .unsupportedRedirect: return "HTTPS authentication callbacks require iOS 17.4 or later."
        case .signInInProgress: return "Sign-in is already in progress."
        case .cancelled: return "Sign-in was cancelled."
        case .authorizationFailed: return "Users.au could not complete sign-in."
        case .tokenRequestFailed: return "Users.au could not renew the session."
        case .missingRefreshToken: return "The session cannot be renewed. Sign in again."
        case .invalidResponse: return "Users.au returned an invalid response."
        case .userInfoRequestFailed(let status): return "Users.au could not load the user profile (HTTP \(status))."
        }
    }
}

/// Store this in Keychain if the session must survive an app restart.
public struct UsersAuTokens: Codable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    public let accessToken: String
    public let refreshToken: String?
    public let expiresAt: Date?

    public var description: String { "UsersAuTokens(redacted)" }
    public var debugDescription: String { description }
}

/// Only `sub` is used as the account identifier. Scope-dependent fields may be absent.
public struct UsersAuUser: Decodable, Equatable, Sendable {
    public let sub: String
    public let name: String?
    public let preferredUsername: String?
    public let email: String?
    public let emailVerified: Bool?
    public let picture: URL?

    private enum CodingKeys: String, CodingKey {
        case sub, name, email, picture
        case preferredUsername = "preferred_username"
        case emailVerified = "email_verified"
    }
}
