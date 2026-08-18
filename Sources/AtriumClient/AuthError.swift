//
//  AuthError.swift
//  AtriumClient
//
//  Created by Morten Bek Ditlevsen on 18/08/2026.
//

import Foundation

public enum AuthError: LocalizedError {
    case missingCode
    case tokenExchangeFailed
    case sessionInitFailed
    case stateMismatch

    public var errorDescription: String? {
        switch self {
        case .missingCode: return "MitID login finished but no authorization code was returned."
        case .tokenExchangeFailed: return "Could not exchange the authorization code for a token."
        case .sessionInitFailed: return "Could not establish an Aula session after login."
        case .stateMismatch: return "OAuth state parameter did not match — possible tampering, aborting."
        }
    }
}
