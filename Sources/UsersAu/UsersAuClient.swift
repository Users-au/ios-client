#if os(iOS)
import AppAuth
import Foundation
import UIKit

/// Retain one client per app registration. Call it from the main actor.
@MainActor
public final class UsersAuClient {
    public let configuration: UsersAuConfiguration

    private let service: OIDServiceConfiguration
    private let userInfoSession: URLSession
    private var authorization: (id: UUID, flow: OIDExternalUserAgentSession?)?

    public init(configuration: UsersAuConfiguration) {
        self.configuration = configuration
        self.service = OIDServiceConfiguration(
            authorizationEndpoint: configuration.authorizationURL,
            tokenEndpoint: configuration.tokenURL,
            issuer: configuration.issuer,
            registrationEndpoint: nil,
            endSessionEndpoint: nil
        )
        self.userInfoSession = URLSession(
            configuration: .ephemeral, delegate: NoRedirects(), delegateQueue: nil
        )
    }

    /// Present the tenant's hosted login in the system authentication session.
    /// Set forceLogin when offering an explicit account switch.
    public func signIn(
        from presenter: UIViewController,
        forceLogin: Bool = false,
        prefersEphemeralSession: Bool = false
    ) async throws -> UsersAuTokens {
        try Task.checkCancellation()
        guard authorization == nil else { throw UsersAuError.signInInProgress }
        if configuration.redirectURL.scheme == "https" {
            guard #available(iOS 17.4, *) else { throw UsersAuError.unsupportedRedirect }
        }

        let request = OIDAuthorizationRequest(
            configuration: service,
            clientId: configuration.clientID,
            clientSecret: nil,
            scopes: configuration.scopes,
            redirectURL: configuration.redirectURL,
            responseType: OIDResponseTypeCode,
            additionalParameters: forceLogin ? ["prompt": "login"] : nil
        )
        guard request.codeVerifier != nil, request.codeChallenge != nil,
              request.codeChallengeMethod == "S256" else { throw UsersAuError.authorizationFailed }

        let attempt = UUID()
        authorization = (attempt, nil)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                authorization?.flow = OIDAuthState.authState(
                    byPresenting: request,
                    presenting: presenter,
                    prefersEphemeralSession: prefersEphemeralSession
                ) { state, error in
                    let result = Result {
                        guard let response = state?.lastTokenResponse else {
                            let failure = error as NSError?
                            let cancellationCodes = [
                                OIDErrorCode.userCanceledAuthorizationFlow.rawValue,
                                OIDErrorCode.programCanceledAuthorizationFlow.rawValue,
                            ]
                            if failure?.domain == OIDGeneralErrorDomain,
                               let code = failure?.code, cancellationCodes.contains(code) {
                                throw UsersAuError.cancelled
                            }
                            throw UsersAuError.authorizationFailed
                        }
                        return try Self.tokens(from: response)
                    }
                    Task { @MainActor in
                        self.authorization = nil
                        continuation.resume(with: result)
                    }
                }
            }
        } onCancel: {
            Task { @MainActor in
                if self.authorization?.id == attempt { self.authorization?.flow?.cancel() }
            }
        }
    }

    /// Replace the stored token set with the result. Serialize refreshes for a session.
    public func refresh(_ tokens: UsersAuTokens) async throws -> UsersAuTokens {
        guard let refreshToken = tokens.refreshToken else { throw UsersAuError.missingRefreshToken }
        let request = OIDTokenRequest(
            configuration: service,
            grantType: OIDGrantTypeRefreshToken,
            authorizationCode: nil,
            redirectURL: nil,
            clientID: configuration.clientID,
            clientSecret: nil,
            scopes: nil,
            refreshToken: refreshToken,
            codeVerifier: nil,
            additionalParameters: nil
        )
        return try await withCheckedThrowingContinuation { continuation in
            OIDAuthorizationService.perform(request) { response, _ in
                continuation.resume(with: Result {
                    guard let response else { throw UsersAuError.tokenRequestFailed }
                    return try Self.tokens(from: response, previousRefreshToken: refreshToken)
                })
            }
        }
    }

    public func userInfo(using tokens: UsersAuTokens) async throws -> UsersAuUser {
        var request = URLRequest(url: configuration.userInfoURL)
        request.setValue("Bearer \(tokens.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await userInfoSession.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw UsersAuError.invalidResponse }
        guard response.statusCode == 200 else {
            throw UsersAuError.userInfoRequestFailed(status: response.statusCode)
        }
        guard let profile = try? JSONDecoder().decode(UsersAuUser.self, from: data), !profile.sub.isEmpty else {
            throw UsersAuError.invalidResponse
        }
        return profile
    }

    private nonisolated static func tokens(
        from response: OIDTokenResponse, previousRefreshToken: String? = nil
    ) throws -> UsersAuTokens {
        guard let accessToken = response.accessToken, !accessToken.isEmpty,
              response.tokenType?.caseInsensitiveCompare("Bearer") == .orderedSame else {
            throw UsersAuError.invalidResponse
        }
        return UsersAuTokens(
            accessToken: accessToken,
            refreshToken: response.refreshToken ?? previousRefreshToken,
            expiresAt: response.accessTokenExpirationDate
        )
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}
#endif
