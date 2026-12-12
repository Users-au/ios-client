# Users.au iOS Client

Add Users.au sign-in to an iOS app using Swift. The SDK opens the system authentication sheet and returns to your app after the tenant completes sign-in. It provides authorization code exchange with S256 PKCE, token refresh, and a typed Users.au user profile. Your tenant controls the sign-in methods and verification steps.

## Install

Requires iOS 15 or later and Xcode 15 or later. In Xcode, choose **File → Add Package Dependencies**, enter `https://github.com/Users-au/ios-client`, and add the **UsersAu** product. Select a [released version](https://github.com/Users-au/ios-client/releases) or the `main` branch to follow development.

## Register the app

Ask your tenant administrator for a **public authorization-code client ID** and register this app's exact callback URL. Use a separate client for each platform. The tenant's web application setup issues a confidential client by default. Users.au operators can provision the public client with the server's Laravel Passport tooling. Use the primary HTTPS URL shown in your tenant settings as the issuer.

Choose either redirect setup.

- **HTTPS (iOS 17.4+)**. Register an exact URL such as `https://app.example.au/oauth/callback`. Add `webcredentials:app.example.au` to the app's Associated Domains entitlement and list the app under `webcredentials.apps` in that domain's `apple-app-site-association` file. A Universal Links association by itself is insufficient for the system authentication session.
- **Custom scheme (iOS 15+)**. Register a reverse-domain scheme you control, such as `au.example.app` under your Xcode target's **Info → URL Types**. Register the full `au.example.app:/oauth/callback` URL in Users.au. The system authentication session receives the callback through AppAuth.

[Apple authentication sessions](https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession) · [AppAuth callback setup](https://github.com/openid/AppAuth-iOS#specification)

## Sign in

Retain the client in your application or sign-in coordinator. Call it on the main actor with the view controller currently presenting the sign-in screen.

```swift
import Foundation
import UIKit
import UsersAu

@MainActor
func makeAuthClient() throws -> UsersAuClient {
    UsersAuClient(configuration: try UsersAuConfiguration(
        issuer: URL(string: "https://tenant.example.au")!,
        clientID: "your-public-client-id",
        redirectURL: URL(string: "au.example.app:/oauth/callback")!
    ))
}

@MainActor
func signIn(from presenter: UIViewController, with client: UsersAuClient) async throws
    -> (UsersAuTokens, UsersAuUser) {
    let tokens = try await client.signIn(from: presenter)
    let user = try await client.userInfo(using: tokens)
    return (tokens, user)
}
```

Treat `UsersAuError.cancelled` as the user dismissing sign-in. Use the pair `(configuration.issuer, user.sub)` to identify an account. Optional profile fields depend on the scopes granted. The default scopes are `openid profile email`. Use the UserInfo result for account identity.

## Renew and sign out

Store tokens in Keychain if you need to keep the app signed in across launches. Call `try await client.refresh(tokens)` before expiry and replace the stored token set with the returned value. Refresh one request at a time per session because the server may rotate the refresh token. If the session can no longer be renewed, sign in again.

To sign out, clear the app's tokens and any app session, then open `client.configuration.browserLogoutURL` with `UIApplication.shared.open` to end the Users.au browser session. To offer an explicit account switch, pass `forceLogin: true` to `signIn`. To request a private system browser session, pass `prefersEphemeralSession: true`.

## Development

Run `swift test` for configuration and result-model checks. Use Xcode with an iOS simulator or device for the system authentication flow. With a sandbox tenant, verify sign-in, cancellation, loading UserInfo, refreshing tokens, and signing in as a different user after sign-out.

GitHub Actions builds and tests the package on an iPhone simulator for pull requests and pushes to `main`. To publish a Swift Package Manager version, push a stable tag such as `v0.1.0` on a commit already on `main`. The tag runs the same tests before Actions creates its GitHub Release.

[MIT license](LICENSE)
