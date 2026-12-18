
//
//  CARD.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2019 Tangem AG. All rights reserved.
//

import Foundation
import CoreNFC

protocol ApduSerializable {
    /// Simple interface for responses received after sending commands to Tangem cards.
    associatedtype CommandResponse

    /// Serializes data into an array of `Tlv`, then creates `CommandApdu` with this data.
    /// - Parameter environment: `SessionEnvironment` of the current card
    /// - Returns: Command data that can be converted to `NFCISO7816APDU` with appropriate initializer
    func serialize(with environment: SessionEnvironment) throws -> CommandApdu

    /// Deserializes data, received from a card and stored in `ResponseApdu`  into an array of `Tlv`. Then this method maps it into a `CommandResponse`.
    /// - Parameters:
    ///   - environment: `SessionEnvironment` of the current card
    ///   - apdu: Received data
    /// - Returns: Card response, converted to a `CommandResponse` of a type `T`.
    func deserialize(with environment: SessionEnvironment, from apdu: ResponseApdu) throws -> CommandResponse
}

extension ApduSerializable {
    /// Fix nfc issues with long-running commands and security delay for iPhone 7/7+. Card firmware 2.39
    /// 4 - Timeout setting for ping nfc-module
    func createTlvBuilder(legacyMode: Bool) -> TlvBuilder {
        let builder = TlvBuilder()
        if legacyMode {
            try! builder.append(.legacyMode, value: 4)
        }
        return builder
    }

    func shouldAddPin(_ value: UserCode, firmwareVersion: FirmwareVersion) -> Bool {
        if firmwareVersion >= .v8 {
            return false
        }

        if firmwareVersion >= .isDefaultPinsOptional, value.isDefault {
            return false
        }

        return true
    }

    func createTlvDecoder(environment: SessionEnvironment, apdu: ResponseApdu) throws -> TlvDecoder {
        guard var tlv = apdu.getTlvData() else {
            throw TangemSdkError.deserializeApduFailed
        }

        // V8 protocol requires no cardId in response for all commands. So we need to add it manually for compatibility
        if let card = environment.card,
           card.firmwareVersion >= .v8 {
            let cardIdTag = Tlv(.cardId, value: Data(hexString: card.cardId))
            tlv.append(cardIdTag)
        }

        let decoder = TlvDecoder(tlv: tlv)
        return decoder
    }
}

/// The basic protocol for card commands
protocol Command: AnyObject, ApduSerializable, CardSessionRunnable {
    /// If set to `true` and ` SessionEnvironment.passcode` is nil, pin2 will be requested automatically before transceive the apdu. Default is `false`. COS < v8
    var requiresPasscode: Bool { get }

    /// Mode for encryption that should be used for this command. Default is `secureChannel`, which means that the command will be encrypted if secure channel is established.
    var cardSessionEncryption: CardSessionEncryption { get }

    /// True for the commands that establish or elevate the secure channel. On `TangemSdkError.retrySecureChannelNeeded`
    /// they must fail so the whole establish flow restarts, while regular commands re-establish the channel and retry themselves.
    /// The APDU instruction can't tell them apart: application-level commands, e.g. the reset PIN token family,
    /// share `Instruction.authorize` with the handshake.
    var isSecureChannelHandshakeCommand: Bool { get }

    func performPreCheck(_ card: Card) -> TangemSdkError?
    func mapError(_ card: Card?, _ error: TangemSdkError) -> TangemSdkError
}

extension Command {
    var requiresPasscode: Bool { false }

    var cardSessionEncryption: CardSessionEncryption { .secureChannel }

    var isSecureChannelHandshakeCommand: Bool { false }

    public func run(in session: CardSession, completion: @escaping CompletionResult<CommandResponse>) {
        transceive(in: session, completion: completion)
    }

    func performPreCheck(_ card: Card) -> TangemSdkError? {
        return nil
    }

    func mapError(_ card: Card?, _ error: TangemSdkError) -> TangemSdkError {
        return error
    }

    func transceive(in session: CardSession, completion: @escaping CompletionResult<CommandResponse>) {
        Log.sendCommand(self)

        if preflightReadMode != .none, session.environment.card == nil {
            completion(.failure(.missingPreflightRead))
            return
        }

        if session.environment.config.handleErrors, let card = session.environment.card {
            if let error = performPreCheck(card) {
                completion(.failure(error))
                return
            }
        }

        if session.environment.passcode.value == nil, requiresPasscode {
            requestPin(.passcode, session, completion: completion)
        } else {
            transceiveInternal(in: session, completion: completion)
        }
    }

    private func transceiveInternal(in session: CardSession, completion: @escaping CompletionResult<CommandResponse>) {
        do {
            Log.apdu("C-APDU serialization start".titleFormatted)
            let commandApdu = try serialize(with: session.environment)
            Log.apdu("C-APDU serialization finish".titleFormatted)

            session.rememberTag()

            transceive(apdu: commandApdu, in: session) { result in
                switch result {
                case .success(let responseApdu):
                    do {
                        session.releaseTag()

                        if let card = session.environment.card, card.firmwareVersion < .v8 {
                            session.environment.userCodeFlow.analytics.logAcceptedAccessCode()
                        }

                        if let packetCounter = session.secureChannelSession?.packetCounter {
                            Log.session("Current packet counter is \(packetCounter)")
                        }

                        Log.apdu("R-APDU deserialization start".titleFormatted)
                        let responseData = try self.deserialize(with: session.environment, from: responseApdu)
                        Log.apdu("R-APDU deserialization finish".titleFormatted)

                        completion(.success(responseData))
                    } catch {
                        completion(.failure(error.toTangemSdkError()))
                    }
                case .failure(let error):
                    // pin handled by secure channel flow by card session
                    if let firmwareVersion = session.environment.card?.firmwareVersion, firmwareVersion >= .v8 {
                        switch error {
                        case .retrySecureChannelNeeded:
                            // We have to restart secure channel flow for COS V8+
                            session.resetSecureChannel()
                            if self.isSecureChannelHandshakeCommand {
                                Log.session("Fail secure channel command to restart the full flow")
                                completion(.failure(error))
                            } else {
                                Log.session("Retry command with new secure channel session")
                                self.transceiveInternal(in: session, completion: completion)
                            }
                        default:
                            session.releaseTag()
                            completion(.failure(error))
                        }
                    } else {
                        let error = session.environment.config.handleErrors ? self.mapError(session.environment.card, error) : error

                        switch error {
                        case .accessCodeRequired:
                            self.requestPin(.accessCode, session, completion: completion) // only read command
                        case .passcodeRequired:
                            self.requestPin(.passcode, session, completion: completion)
                        case .invalidParams:
                            if self.requiresPasscode {
                                // Addition check for COS v4 and newer to prevent false-positive pin2 request
                                if session.environment.card?.isPasscodeSet == false,
                                   session.environment.passcode.isDefault {
                                    fallthrough
                                }

                                self.requestPin(.passcode, session, completion: completion)
                            } else { fallthrough }
                        default:
                            session.releaseTag()
                            completion(.failure(error))
                        }
                    }
                }
            }
        } catch {
            session.releaseTag()
            completion(.failure(error.toTangemSdkError()))
        }
    }

    private func requiredLegacyEncryptionMode(in environment: SessionEnvironment) -> EncryptionMode {
        guard !isSecureChannelHandshakeCommand,
              isLegacyEncryptionLost(in: environment),
              environment.encryptionMode.isStronger(than: encryptionMode) else {
            return encryptionMode
        }

        return environment.encryptionMode
    }

    private func isMissingLegacyEncryption(_ encryptionMode: EncryptionMode, in environment: SessionEnvironment) -> Bool {
        guard encryptionMode != .none,
              let card = environment.card,
              card.firmwareVersion < .v8 else {
            return false
        }

        return environment.encryptionKey == nil
            || encryptionMode.isStronger(than: environment.encryptionMode)
    }

    private func isLegacyEncryptionLost(in environment: SessionEnvironment) -> Bool {
        guard let card = environment.card, card.firmwareVersion < .v8 else {
            return false
        }

        return environment.encryptionKey == nil
            && environment.encryptionMode.isStronger(than: .none)
    }

    private func transceive(apdu: CommandApdu, in session: CardSession, completion: @escaping CompletionResult<ResponseApdu>) {
        let encryptionMode = requiredLegacyEncryptionMode(in: session.environment)

        session.establishEncryptionIfNeeded(
            cardSessionEncryption: cardSessionEncryption,
            encryptionMode: encryptionMode,
            shouldAskForAccessCode: shouldAskForAccessCode
        ) { encryptionResult in
            switch encryptionResult {
            case .success:
                Log.session("Encryption established successfully")

                if self.isMissingLegacyEncryption(encryptionMode, in: session.environment) {
                    Log.session("The encryption was lost with the tag, re-establish it before sending the command")
                    self.transceive(apdu: apdu, in: session, completion: completion)
                    return
                }

                session.send(apdu: apdu) { result in
                    switch result {
                    case .success(let responseApdu):
                        switch responseApdu.statusWord {
                        case .processCompleted, .pin1Changed, .pin2Changed, .pin3Changed,
                             .pins12Changed, .pins13Changed, .pins23Changed, .pins123Changed:
                            session.secureChannelSession?.incrementPacketCounter()

                            if session.environment.currentSecurityDelay != nil {
                                session.environment.currentSecurityDelay = nil
                                session.viewDelegate.setState(.default)
                            }

                            completion(.success(responseApdu))
                        case .needPause:
                            if let securityDelayResponse = self.deserializeSecurityDelay(with: session.environment, from: responseApdu) {
                                if session.environment.currentSecurityDelay == nil {
                                    let fw = session.environment.card?.firmwareVersion
                                    let isInstantSecurityDelay = fw.map { $0 >= .backupAvailable } ?? false // false for old cards, because new read works without pin. It's okay for most cases
                                    session.environment.currentSecurityDelay = isInstantSecurityDelay ?
                                        securityDelayResponse.remainingSeconds : securityDelayResponse.remainingSeconds + 1
                                }

                                let totalSd = session.environment.currentSecurityDelay!
                                if totalSd > 0 {
                                    session.viewDelegate.setState(.delay(remaining: securityDelayResponse.remainingSeconds, total: totalSd))
                                    session.viewDelegate.showAlertMessage("view_delegate_security_delay_description_format".localized(session.environment.config.productType.localizedDescription))
                                }

                                if securityDelayResponse.saveToFlash, session.environment.encryptionMode == .none {
                                    session.restartPolling(silent: true)
                                }
                                self.transceive(apdu: apdu, in: session, completion: completion)
                            } else {
                                completion(.failure(TangemSdkError.deserializeApduFailed))
                            }
                        case .needEncryption:
                            if !self.isSecureChannelHandshakeCommand, self.isLegacyEncryptionLost(in: session.environment) {
                                Log.session("Re-establish the encryption lost with the tag and resend the command")
                                self.transceive(apdu: apdu, in: session, completion: completion)
                                return
                            }

                            switch session.environment.encryptionMode {
                            case .none:
                                session.elevateLegacyEncryption(to: .fast)
                            case .fast:
                                session.elevateLegacyEncryption(to: .strong)
                            case .strong:
                                Log.session("The card rejected strong encryption")
                                completion(.failure(TangemSdkError.needEncryption))
                                return
                            case .ccmWithSecurityDelay, .ccmWithAccessToken, .ccmWithAsymmetricKeys:
                                // Should not happen
                                completion(.failure(TangemSdkError.needEncryption))
                                return
                            }

                            self.transceive(apdu: apdu, in: session, completion: completion)
                        case .unknown:
                            completion(.failure(.unknownStatus(responseApdu.sw.hexString)))
                        case .accessDenied:
                            completion(.failure(TangemSdkError.accessDenied))
                        default:
                            session.secureChannelSession?.incrementPacketCounter()
                            completion(.failure(responseApdu.statusWord.toTangemSdkError() ?? .unknownError))
                        }
                    // Not a card response: send() refused to resend the command without the key lost with the tag
                    case .failure(.needEncryption) where self.isLegacyEncryptionLost(in: session.environment):
                        Log.session("Re-establish the encryption lost with the tag and resend the command")
                        self.transceive(apdu: apdu, in: session, completion: completion)
                    case .failure(let error):
                        completion(.failure(error))
                    }
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    /// Helper method to parse security delay information received from a card.
    /// - Returns: Remaining security delay in milliseconds.
    private func deserializeSecurityDelay(with environment: SessionEnvironment, from responseApdu: ResponseApdu) -> (remainingSeconds: Float, saveToFlash: Bool)? {
        guard let tlv = responseApdu.getTlvData(),
              let remainingCs = tlv.value(for: .pause)?.toInt() else {
            return nil
        }

        let seconds = Float(remainingCs) / 100.0

        let saveToFlash = tlv.contains(tag: .flash)
        return (seconds, saveToFlash)
    }

    private func requestPin(_ type: UserCodeType, _ session: CardSession, completion: @escaping CompletionResult<CommandResponse>) {
        session.handleWrongUserCode(type) { pinResult in
            switch pinResult {
            case .success:
                self.transceiveInternal(in: session, completion: completion)
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
}
