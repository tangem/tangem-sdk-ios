//
//  SetUserCodeCommand.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2020 Tangem AG. All rights reserved.
//

import Foundation

public class SetUserCodeCommand: Command {
    var requiresPasscode: Bool = true
    var shouldRestrictDefaultCodes = true
    var cardSessionEncryption: CardSessionEncryption { .secureChannelWithPIN }

    private var codes: [UserCodeType: UserCodeAction] = [:]
    private var showsSuccess = false

    /// Change access code only. Passcode will be remain the same
    /// - Parameters:
    ///   - accessCode: If nil, user will be prompted to enter the code
    ///   - showsSuccess: If true, the new user code flow shows the success screen after the code is set
    public init(accessCode: String?, showsSuccess: Bool = false) {
        codes[.accessCode] = accessCode.map { .stringValue($0.trim()) } ?? .request
        codes[.passcode] = .notChange
        self.showsSuccess = showsSuccess
    }

    /// Change  passcode only. Access code will be remain the same
    /// - Parameters:
    ///   - passcode: If nil, user will be prompted to enter the code
    public init(passcode: String?) {
        codes[.accessCode] = .notChange
        codes[.passcode] = passcode.map { .stringValue($0.trim()) } ?? .request
    }

    /// Change  access code and passcode.
    /// - Parameters:
    ///   - accessCode: If nil, user will be prompted to enter the code
    ///   - passcode: If nil, user will be prompted to enter the code
    public init(accessCode: String?, passcode: String?) {
        codes[.accessCode] = accessCode.map { .stringValue($0.trim()) } ?? .request
        codes[.passcode] = passcode.map { .stringValue($0.trim()) } ?? .request
    }

    /// Change  access code and passcode. Useful for checkpin, because with take codes from environment as Data
    /// - Parameters:
    ///   - accessCode: If nil, user will be prompted to enter the code
    ///   - passcode: If nil, user will be prompted to enter the code
    init(accessCode: Data?, passcode: Data?) {
        codes[.accessCode] = accessCode.map { .value($0) } ?? .request
        codes[.passcode] = passcode.map { .value($0) } ?? .request
    }

    deinit {
        Log.debug("SetPinCommand deinit")
    }

    public func prepare(_ session: CardSession, completion: @escaping CompletionResult<Void>) {
        requestIfNeeded(.accessCode, in: session) { result in
            switch result {
            case .success:
                self.requestIfNeeded(.passcode, in: session) { result in
                    switch result {
                    case .success:
                        completion(.success(()))
                    case .failure(let error):
                        completion(.failure(error))
                    }
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    public func run(in session: CardSession, completion: @escaping CompletionResult<SuccessResponse>) {
        if codes.values.contains(.request) { // If prepare not called e.g. chaining
            if let error = getPauseError(environment: session.environment) {
                session.pause(error: error)
            } else {
                session.pause()
            }
            prepare(session) { result in
                switch result {
                case .success:
                    session.resume()
                    self.runCommand(in: session, completion: completion)
                case .failure(let error):
                    completion(.failure(error))
                }
            }
        } else {
            runCommand(in: session, completion: completion)
        }
    }

    private func runCommand(in session: CardSession, completion: @escaping CompletionResult<SuccessResponse>) {
        // Restrict default codes except reset command
        if shouldRestrictDefaultCodes {
            if !isCodeAllowed(.accessCode) {
                completion(.failure(TangemSdkError.accessCodeCannotBeDefault))
                return
            }

            if !isCodeAllowed(.passcode) {
                completion(.failure(TangemSdkError.passcodeCannotBeDefault))
                return
            }
        }

        if !isCodeLengthValid(.accessCode) {
            completion(.failure(TangemSdkError.accessCodeTooShort))
            return
        }

        if !isCodeLengthValid(.passcode) {
            completion(.failure(TangemSdkError.passcodeTooShort))
            return
        }

        transceive(in: session) { result in
            switch result {
            case .success(let response):

                if let accessCodeValue = self.codes[.accessCode]?.value {
                    session.environment.accessCode = UserCode(.accessCode, value: accessCodeValue)
                }

                if let passcodeValue = self.codes[.passcode]?.value {
                    session.environment.passcode = UserCode(.passcode, value: passcodeValue)
                }

                if self.shouldShowSuccess(in: session.environment.userCodeFlow) {
                    self.showSuccess(in: session) { completion(.success(response)) }
                } else {
                    completion(.success(response))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    private func showSuccess(in session: CardSession, onFinish: @escaping () -> Void) {
        let request = ResetCodesSuccessRequest(
            cardId: formattedCardId(in: session),
            userCodeFlow: session.environment.userCodeFlow,
            completion: onFinish
        )

        session.saveAccessCodeIfNeeded()
        session.pause(message: "nfc_alert_default_done".localized)
        session.viewDelegate.setState(.changeUserCodeSuccess(request))
    }

    private func formattedCardId(in session: CardSession) -> String? {
        session.cardId.flatMap { CardIdFormatter(style: session.environment.config.cardIdDisplayFormat).string(from: $0) }
    }

    private func isCodeAllowed(_ type: UserCodeType) -> Bool {
        if let code = codes[type]?.value,
           CryptoUtils.secureCompare(code, type.defaultValue.getSHA256()) {
            return false
        }

        return true
    }

    private func isCodeLengthValid(_ type: UserCodeType) -> Bool {
        if let stringValue = codes[type]?.stringValue,
           stringValue != type.defaultValue,
           stringValue.count < UserCodeType.minLength {
            return false
        }

        if let dataValue = codes[type]?.value, dataValue.isEmpty {
            return false
        }

        return true
    }

    func shouldShowSuccess(in userCodeFlow: UserCodeFlow) -> Bool {
        showsSuccess && userCodeFlow.usesNewFlow
    }

    func serialize(with environment: SessionEnvironment) throws -> CommandApdu {
        guard let card = environment.card else {
            throw TangemSdkError.missingPreflightRead
        }

        guard let accessCodeValue = codes[.accessCode]?.value ?? environment.accessCode.value else {
            throw TangemSdkError.serializeCommandError
        }

        let tlvBuilder = createTlvBuilder(legacyMode: environment.legacyMode)

        if card.firmwareVersion >= .v8 {
            try tlvBuilder
                .append(.newPin, value: accessCodeValue)
                .append(.hash, value: accessCodeValue.getSHA256())
        } else if card.firmwareVersion >= .backupAvailable {
            guard let passcodeValue = codes[.passcode]?.value ?? environment.passcode.value else {
                throw TangemSdkError.serializeCommandError
            }

            try tlvBuilder
                .append(.cardId, value: environment.card?.cardId)
                .append(.newPin, value: accessCodeValue)
                .append(.newPin2, value: passcodeValue)
                .append(.hash, value: (accessCodeValue + passcodeValue).getSHA256())
        } else {
            guard let passcodeValue = codes[.passcode]?.value ?? environment.passcode.value else {
                throw TangemSdkError.serializeCommandError
            }

            try tlvBuilder
                .append(.cardId, value: environment.card?.cardId)
                .append(.newPin, value: accessCodeValue)
                .append(.newPin2, value: passcodeValue)
        }

        if shouldAddPin(environment.accessCode, firmwareVersion: card.firmwareVersion) {
            try tlvBuilder.append(.pin, value: environment.accessCode.value)
        }

        if shouldAddPin(environment.passcode, firmwareVersion: card.firmwareVersion) {
            try tlvBuilder.append(.pin2, value: environment.passcode.value)
        }

        return CommandApdu(.setPin, tlv: tlvBuilder.serialize())
    }

    func deserialize(with environment: SessionEnvironment, from apdu: ResponseApdu) throws -> SuccessResponse {
        let decoder = try createTlvDecoder(environment: environment, apdu: apdu)
        return SuccessResponse(cardId: try decoder.decode(.cardId))
    }

    private func getPauseError(environment: SessionEnvironment) -> TangemSdkError? {
        let filtered = codes.filter { $0.value == .request }

        guard filtered.count == 1, let type = filtered.first?.key else {
            return nil
        }

        return TangemSdkError.from(userCodeType: type, environment: environment)
    }

    private func requestIfNeeded(_ type: UserCodeType, in session: CardSession, completion: @escaping CompletionResult<Void>) {
        guard codes[type] == .request else {
            completion(.success(()))
            return
        }

        let request = UserCodeRequest(type: type, cardId: formattedCardId(in: session), userCodeFlow: session.environment.userCodeFlow) { result in
            switch result {
            case .success(let code):
                self.codes[type] = .stringValue(code)
                completion(.success(()))
            case .failure(let error):
                session.viewDelegate.sessionStopped(completion: nil)
                completion(.failure(error))
            }
        }

        session.viewDelegate.setState(.requestCodeChange(request))
    }
}

// MARK: - Reset codes

public extension SetUserCodeCommand {
    static var resetAccessCodeCommand: SetUserCodeCommand {
        let command = SetUserCodeCommand(accessCode: UserCodeType.accessCode.defaultValue)
        command.shouldRestrictDefaultCodes = false
        return command
    }

    static var resetPasscodeCommand: SetUserCodeCommand {
        let command = SetUserCodeCommand(passcode: UserCodeType.passcode.defaultValue)
        command.shouldRestrictDefaultCodes = false
        return command
    }

    static var resetUserCodes: SetUserCodeCommand {
        let command = SetUserCodeCommand(
            accessCode: UserCodeType.accessCode.defaultValue,
            passcode: UserCodeType.passcode.defaultValue
        )
        command.shouldRestrictDefaultCodes = false
        return command
    }
}

extension SetUserCodeCommand {
    enum UserCodeAction: Equatable {
        case request
        case stringValue(String)
        case value(Data)
        case notChange

        var value: Data? {
            switch self {
            case .stringValue(let code):
                return code.getSHA256()
            case .value(let code):
                return code
            default:
                return nil
            }
        }

        var stringValue: String? {
            switch self {
            case .stringValue(let code):
                return code
            default:
                return nil
            }
        }
    }
}
