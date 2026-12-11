import Foundation
import XCTest
@testable import UsersAu

final class UsersAuTests: XCTestCase {
    func testTenantEndpointsAndBothRedirectTypes() throws {
        for callback in ["au.example.app:/oauth/callback", "https://app.example.au/oauth/callback"] {
            let config = try configuration(redirect: callback)
            XCTAssertEqual(config.issuer.absoluteString, "https://tenant.example.au")
            XCTAssertEqual(config.authorizationURL.absoluteString, "https://tenant.example.au/oauth/authorize")
            XCTAssertEqual(config.tokenURL.absoluteString, "https://tenant.example.au/oauth/token")
            XCTAssertEqual(config.userInfoURL.absoluteString, "https://tenant.example.au/api/user")
            XCTAssertEqual(config.browserLogoutURL.absoluteString, "https://tenant.example.au/logout")
            XCTAssertEqual(config.redirectURL.absoluteString, callback)
            XCTAssertEqual(config.scopes, ["openid", "profile", "email"])
        }
    }

    func testRejectsInsecureIssuerAndAmbiguousRedirects() throws {
        for issuer in ["http://tenant.example.au", "https://tenant.example.au/auth", "https://user@tenant.example.au"] {
            XCTAssertThrowsError(try configuration(issuer: issuer))
        }
        for redirect in [
            "au.example.app://host/oauth/callback", "app:/oauth/callback",
            "au.example.app:/oauth/callback?code=other", "https://app.example.au/callback#fragment",
        ] {
            XCTAssertThrowsError(try configuration(redirect: redirect))
        }
        XCTAssertThrowsError(try configuration(scopes: ["profile"]))
    }

    func testDecodesScopedUserInfo() throws {
        let payload = Data(#"{"sub":"23","id":23,"email_verified":false,"preferred_username":"alex"}"#.utf8)
        let profile = try JSONDecoder().decode(UsersAuUser.self, from: payload)
        XCTAssertEqual(profile.sub, "23")
        XCTAssertEqual(profile.preferredUsername, "alex")
        XCTAssertEqual(profile.emailVerified, false)
        XCTAssertNil(profile.email)
    }

    func testTokenDescriptionsRedactCredentials() {
        let tokens = UsersAuTokens(accessToken: "access-marker", refreshToken: "refresh-marker", expiresAt: nil)
        XCTAssertEqual(String(describing: tokens), "UsersAuTokens(redacted)")
        XCTAssertEqual(String(reflecting: tokens), "UsersAuTokens(redacted)")
    }

    private func configuration(
        issuer: String = "https://tenant.example.au/",
        redirect: String = "au.example.app:/oauth/callback",
        scopes: [String] = ["openid", "profile", "email"]
    ) throws -> UsersAuConfiguration {
        try UsersAuConfiguration(issuer: XCTUnwrap(URL(string: issuer)), clientID: "app-id",
                                 redirectURL: XCTUnwrap(URL(string: redirect)), scopes: scopes)
    }
}
