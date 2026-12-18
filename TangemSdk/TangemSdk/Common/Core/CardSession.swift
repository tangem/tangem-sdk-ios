//
//  CardSession.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2020 Tangem AG. All rights reserved.
//

import Foundation
import Combine
import CommonCrypto

/// Allows interaction with Tangem cards. Should be open before sending commands
public class CardSession {
    /// Allows interaction with users and shows visual elements.
    public let viewDelegate: SessionViewDelegate

    var state: CardSessionState = .inactive

    /// Contains data relating to the current Tangem card. It is used in constructing all the commands,
    /// and commands can modify `SessionEnvironment`.
    var cardId: String? {
        switch filter {
        case .cardId(let cardId):
            return cardId
        default:
            return nil
        }
    }

    // initial environment to be able to reset a current one
    private var _environment: SessionEnvironment
    public internal(set) var environment: SessionEnvironment

    /// Allows card access tokens to be stored in a secure location
    var cardAccessTokensRepository: CardAccessTokensRepository?
    var secureChannelSession: SecureChannelSession?

    private static let maxSecureChannelRetries = 5
    private var secureChannelRetryCount = 0

    private let reader: CardReader
    private let viewDelegateFactory: ViewDelegateFactory
    private let jsonConverter: JSONRPCConverter?
    private let initialMessage: Message?
    private var sendSubscription: [AnyCancellable] = []
    private var nfcReaderSubscriptions: [AnyCancellable] = []

    private var preflightReadMode: PreflightReadMode = .fullCardRead(options: [])
    private var currentTag: NFCTagType = .none
    private var resetCodesController: ResetCodesController?
    /// Allows access codes to be stored in a secure location
    private var accessCodeRepository: AccessCodeRepository?
    private let filter: SessionFilter?
    private var readerTag: CurrentValueSubject<NFCTagType, TangemSdkError>

    private var defaultScanMessage: String {
        "view_delegate_scan_description_format".localized(environment.config.productType.localizedDescription)
    }

    private var shouldRequestBiometrics: Bool {
        let hasAccessCodes: Bool = {
            guard let accessCodeRepository = self.accessCodeRepository else {
                return false
            }

            if let cardId = self.cardId {
                return accessCodeRepository.contains(cardId)
            }

            return !accessCodeRepository.isEmpty
        }()

        let hasCardAccessTokens: Bool = {
            guard let cardAccessTokensRepository = self.cardAccessTokensRepository else {
                return false
            }

            if let cardId = self.cardId {
                return cardAccessTokensRepository.contains(cardId)
            }

            return !cardAccessTokensRepository.isEmpty
        }()

        return hasAccessCodes || hasCardAccessTokens
    }

    /// Main initializer
    /// - Parameters:
    ///   - environment: Contains data relating to a Tangem card
    ///   - filter: Filters card to be read. Optional.
    ///   - initialMessage: A custom description that shows at the beginning of the NFC session. If nil, default message will be used
    ///   - cardReader: NFC-reader implementation
    ///   - viewDelegate: viewDelegate implementation
    ///   - viewDelegateFactory: viewDelegateFactory implementation
    ///   - jsonConverter: optional JSONRPCConverter
    ///   - accessCodeRepository: Optional AccessCodeRepository that saves access codes to Apple Keychain
    ///   - cardAccessTokensRepository: Optional CardAccessTokensRepository that saves card access tokens to Apple Keychain
    init(
        environment: SessionEnvironment,
        filter: SessionFilter? = nil,
        initialMessage: Message? = nil,
        cardReader: CardReader,
        viewDelegate: SessionViewDelegate,
        viewDelegateFactory: ViewDelegateFactory,
        jsonConverter: JSONRPCConverter?,
        accessCodeRepository: AccessCodeRepository?,
        cardAccessTokensRepository: CardAccessTokensRepository?
    ) {
        reader = cardReader
        readerTag = cardReader.tag
        self.viewDelegate = viewDelegate
        self.viewDelegateFactory = viewDelegateFactory
        _environment = environment
        self.environment = environment
        self.initialMessage = initialMessage
        self.filter = filter
        self.jsonConverter = jsonConverter
        self.accessCodeRepository = accessCodeRepository
        self.cardAccessTokensRepository = cardAccessTokensRepository
    }

    deinit {
        Log.debug("Card session deinit")
    }

    // MARK: - Session start

    /// This metod starts a card session, performs preflight `Read` command,  invokes the `run ` method of `CardSessionRunnable` and closes the session.
    /// - Parameters:
    ///   - runnable: The CardSessionRunnable implemetation
    ///   - completion: Completion handler. `(Swift.Result<CardSessionRunnable.Response, TangemSdkError>) -> Void`
    public func start<T>(with runnable: T, completion: @escaping CompletionResult<T.Response>) where T: CardSessionRunnable {
        guard NFCUtils.isNFCAvailable else {
            Log.error(TangemSdkError.unsupportedDevice)
            completion(.failure(.unsupportedDevice))
            return
        }

        guard state == .inactive /* && !reader.isSessionReady.value */ else {
            Log.error(TangemSdkError.busy)
            completion(.failure(.busy))
            return
        }

        // Occupy the session synchronously so a concurrent start is rejected as busy
        // during the whole prepare phase (biometrics, code entry)
        state = .active

        Log.session("Start card session with runnable")

        prepareSession(for: runnable) { [self] prepareResult in
            switch prepareResult {
            case .success:
                startInternal { [weak self] session, error in
                    guard let self = self else { return }

                    if let error = error {
                        Log.session("Prepare session error")
                        Log.error(error)
                        DispatchQueue.main.async {
                            completion(.failure(error))
                        }
                        return
                    }

                    Log.session("Start runnable")

                    runnable.run(in: self) { [weak self] result in
                        guard let self = self else { return }

                        Log.session("Runnable completed")
                        switch result {
                        case .success(let runnableResponse):
                            session.saveAccessCodeIfNeeded()
                            session.handleHealthIfNeeded {
                                session.stop(message: "nfc_alert_default_done".localized) {
                                    completion(.success(runnableResponse))
                                }
                            }

                        case .failure(let error):
                            Log.error(error)
                            stop(error: error) {
                                completion(.failure(error))
                            }
                        }
                    }
                }
            case .failure(let error):
                Log.error(error)
                stop(error: error) {
                    completion(.failure(error))
                }
            }
        }
    }

    // MARK: - Session subscriptions

    /// Starts a card session and performs preflight `Read` command.
    /// - Parameter onSessionStarted: Delegate with the card session. Can contain error
    public func start(_ onSessionStarted: @escaping (CardSession, TangemSdkError?) -> Void) {
        guard NFCUtils.isNFCAvailable else {
            onSessionStarted(self, .unsupportedDevice)
            return
        }

        guard state == .inactive /* && !reader.isSessionReady.value */ else {
            onSessionStarted(self, .busy)
            return
        }

        state = .active
        startInternal(onSessionStarted)
    }

    private func startInternal(_ onSessionStarted: @escaping (CardSession, TangemSdkError?) -> Void) {
        Log.session("Start card session with delegate")
        readerTag = reader.tag
        NotificationCenter.default.post(name: .cardSessionDidStart, object: self)

        reader.viewEventsPublisher // Subscription for reader's view events and invoke viewDelegate
            .dropFirst()
            .removeDuplicates()
            .sink(receiveValue: { [weak self] event in
                guard let self else { return }

                switch event {
                case .none:
                    break
                case .sessionStarted:
                    viewDelegate.sessionStarted()
                    viewDelegate.setState(.scan)
                case .sessionStopped:
                    viewDelegate.sessionStopped(completion: nil)
                case .tagConnected:
                    viewDelegate.tagConnected()
                    viewDelegate.setState(.default)
                case .tagLost:
                    viewDelegate.tagLost(message: defaultScanMessage)
                    viewDelegate.setState(.scan)
                }
            })
            .store(in: &nfcReaderSubscriptions)

        readerTag // Subscription for handle tag lost events
            .dropFirst()
            .filter { $0 == .none }
            .sink(
                receiveCompletion: { _ in },
                receiveValue: { [weak self] tag in
                    self?.resetSecureChannel()
                }
            )
            .store(in: &nfcReaderSubscriptions)

        readerTag // Subscription for session initialization and handling any error before session is activated
            .filter { $0 != .none }
            .first()
            .sink(receiveCompletion: { [weak self] readerCompletion in
                guard let self else { return }

                if case .failure(let error) = readerCompletion {
                    stop(error: error) {
                        onSessionStarted(self, error)
                    }
                }
            }, receiveValue: { [weak self] tag in
                guard let self else { return }

                if case .tag = tag, preflightReadMode != .none {
                    preflightCheck(onSessionStarted)
                } else {
                    onSessionStarted(self, nil)
                }
            })
            .store(in: &nfcReaderSubscriptions)

        reader.startSession(with: initialMessage?.alertMessage ?? defaultScanMessage)
    }

    // MARK: - Session stop and pause

    /// Stops the current session with the text message. If nil, the default message will be shown
    /// - Parameter message: The message to show
    public func stop(message: String? = nil, completion: (() -> Void)? = nil) {
        Log.session("Stop session")
        if let message = message {
            viewDelegate.showAlertMessage(message)
        }

        reader.stopSession()
        sessionDidStop(completion: completion)
    }

    /// Stops the current session with the error message.  Error's `localizedDescription` will be used
    /// - Parameter error: The error to show
    public func stop(error: Error, completion: (() -> Void)?) {
        Log.session("Stop session")
        reader.stopSession(with: error)
        sessionDidStop(completion: completion)
    }

    public func pause(message: String) {
        viewDelegate.showAlertMessage(message)
        reader.pauseSession()
    }

    public func pause(error: TangemSdkError? = nil) {
        reader.pauseSession(with: error?.localizedDescription)
    }

    public func resume() {
        readerTag = reader.tag
        reader.resumeSession()
    }

    // MARK: - Restart polling

    /// Restarts the polling sequence so the reader session can discover new tags.
    /// - Parameter silent: If true, view delegate's tag lost/connected events will not be called
    public func restartPolling(silent: Bool = false) {
        Log.session("Restart polling")
        reader.restartPolling(silent: silent)
    }

    private func searchForAnotherCard() {
        guard state == .active else {
            Log.session("Skip searching for another card. The session is inactive")
            return
        }

        viewDelegate.setState(.scan)
        viewDelegate.showAlertMessage(defaultScanMessage)
        restartPolling()
    }

    // MARK: - APDU sending

    /// Sends `CommandApdu` to the current card
    /// - Parameters:
    ///   - apdu: The apdu to send
    ///   - completion: Completion handler. Invoked by nfc-reader
    public final func send(apdu: CommandApdu, completion: @escaping CompletionResult<ResponseApdu>) {
        Log.session("Send \(Instruction(rawValue: apdu.ins) ?? .unknown)")

        guard sendSubscription.isEmpty else {
            Log.error(TangemSdkError.busy)
            completion(.failure(.busy))
            return
        }

        guard state == .active else {
            Log.error(TangemSdkError.sessionInactive)
            completion(.failure(.sessionInactive))
            return
        }

        let retryOnFail: Bool
        if let fwVersion = environment.card?.firmwareVersion, fwVersion >= .v8 {
            retryOnFail = false
        } else {
            retryOnFail = true
        }

        let wasEncrypted = environment.encryptionKey != nil
        var isCompleted = false
        let stopObservingTag = PassthroughSubject<Void, Never>()

        let subscription = readerTag
            .prefix(untilOutputFrom: stopObservingTag)
            .filter { $0 != .none }
            .filter { [weak self] tag in
                guard let self else { return false }

                guard currentTag != .none else { return true }

                if tag != currentTag {
                    let formatter = CardIdFormatter(style: environment.config.cardIdDisplayFormat)
                    let cardId = environment.card?.cardId
                    let cardIdFormatted = cardId.flatMap {
                        formatter.string(from: $0)
                    }
                    viewDelegate.wrongCard(message: TangemSdkError.wrongCardNumber(expectedCardId: cardIdFormatted).localizedDescription)
                    DispatchQueue.global().asyncAfter(deadline: .now() + 2) { [weak self] in
                        self?.searchForAnotherCard()
                    }
                    return false
                } else {
                    return true
                }
            }
            .flatMap { _ -> AnyPublisher<CommandApdu, TangemSdkError> in
                let encryptionKey = self.environment.encryptionKey

                if wasEncrypted, encryptionKey == nil {
                    Log.session("The encryption key was lost with the tag, do not resend the command without it")
                    let isV8 = self.environment.card.map { $0.firmwareVersion >= .v8 } ?? false
                    let error: TangemSdkError = isV8 ? .retrySecureChannelNeeded : .needEncryption
                    return Fail(error: error).eraseToAnyPublisher()
                }

                return apdu.encryptPublisher(
                    encryptionMode: self.environment.encryptionMode,
                    encryptionKey: encryptionKey,
                    nonce: self.secureChannelSession?.makeCommandAPDUNonce()
                )
            }
            .flatMap { self.reader.sendPublisher(apdu: $0, retryOnFail: retryOnFail) }
            .flatMap { $0.decryptPublisher(
                encryptionMode: self.environment.encryptionMode,
                encryptionKey: self.environment.encryptionKey,
                nonce: self.secureChannelSession?.makeResponseAPDUNonce()
            ) }
            .sink(receiveCompletion: { [weak self] readerCompletion in
                isCompleted = true
                stopObservingTag.send()
                self?.sendSubscription = []
                if case .failure(let error) = readerCompletion {
                    completion(.failure(error))
                }
            }, receiveValue: { [weak self] responseApdu in
                stopObservingTag.send()
                self?.sendSubscription = []
                completion(.success(responseApdu))
            })

        if !isCompleted {
            subscription.store(in: &sendSubscription)
        }
    }

    /// Update session environment config with the new one
    public func updateConfig(with newConfig: Config) {
        environment.config = newConfig
    }

    /// We need to remember the tag for the duration of the command to be able to compare this tag with new one on tag from connected/lost events
    func rememberTag() {
        guard case .tag = readerTag.value else { return }

        currentTag = readerTag.value
    }

    /// The command has been completed. We don't need this tag anymore
    func releaseTag() {
        currentTag = .none
    }

    private func sessionDidStop(completion: (() -> Void)?) {
        accessCodeRepository?.lock()
        cardAccessTokensRepository?.lock()
        nfcReaderSubscriptions = []
        resetSensitiveData()
        preflightReadMode = .fullCardRead(options: [])
        sendSubscription = []
        // Reset before delivering the completion so the caller can start a new session right away
        state = .inactive
        viewDelegate.sessionStopped(completion: completion)
        NotificationCenter.default.post(name: .cardSessionDidFinish, object: self)
    }

    // MARK: - Preparing session

    private func prepareSession<T: CardSessionRunnable>(for runnable: T, completion: @escaping CompletionResult<Void>) {
        Log.session("Prepare card session")
        preflightReadMode = runnable.preflightReadMode
        environment.encryptionMode = runnable.encryptionMode

        Log.session("Access code policy is \(environment.config.accessCodeRequestPolicy)")
        Log.session("Encryption mode is \(environment.encryptionMode)")

        guard runnable.shouldAskForAccessCode else {
            Log.session("Skip an access codes request")
            runnable.prepare(self, completion: completion)
            return
        }

        let requestAccessCodeAction = { [self] in
            Log.session("Request for an access code")
            environment.accessCode = UserCode(.accessCode, value: nil)
            requestUserCode(.accessCode, showWelcomeBackWarning: false) { [weak self] result in
                guard let self else {
                    completion(.failure(.sessionInactive))
                    return
                }

                switch result {
                case .success:
                    Log.session("Continue the runnable")
                    runnable.prepare(self, completion: completion)
                case .failure(let error):
                    completion(.failure(error))
                }
            }
        }

        switch environment.config.accessCodeRequestPolicy {
        case .alwaysWithBiometrics:
            if shouldRequestBiometrics {
                Log.session("Request the biometric auth")
                let reason = environment.config.biometricsLocalizedReason
                BiometricsUtil.requestAccess(localizedReason: reason) { [weak self] result in
                    guard let self else {
                        completion(.failure(.sessionInactive))
                        return
                    }

                    switch result {
                    case .success(let context):
                        Log.session("Biometric auth completed successfully")

                        do {
                            try cardAccessTokensRepository?.unlock(context: context)
                        } catch {
                            Log.error(error)
                        }

                        do {
                            try accessCodeRepository?.unlock(context: context)
                            runnable.prepare(self, completion: completion)
                        } catch {
                            Log.error(error)
                            requestAccessCodeAction()
                        }
                    case .failure:
                        requestAccessCodeAction()
                    }
                }
            } else {
                requestAccessCodeAction()
            }
        case .always:
            requestAccessCodeAction()
        case .default:
            runnable.prepare(self, completion: completion)
        }
    }

    // MARK: - Preflight check

    private func preflightCheck(_ onSessionStarted: @escaping (CardSession, TangemSdkError?) -> Void) {
        Log.session("Start preflight check")
        let preflightTask = PreflightReadTask(readMode: preflightReadMode, filter: filter?.preflightReadFilter)
        preflightTask.run(in: self) { [weak self] readResult in
            guard let self else { return }

            switch readResult {
            case .success(let card):
                Log.session("Card scanned: \(card.cardId), firmware \(card.firmwareVersion.stringValue)")
                onSessionStarted(self, nil)
            case .failure(let error):
                switch error {
                case .preflightFiltered:
                    viewDelegate.wrongCard(message: error.localizedDescription)
                    // We have to return environment to initial state to reset all the changes
                    resetSensitiveData()
                    DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                        guard self.reader.isReady else {
                            onSessionStarted(self, .userCancelled)
                            self.stop(completion: nil)
                            return
                        }

                        self.searchForAnotherCard()
                        self.preflightCheck(onSessionStarted)
                    }
                default:
                    onSessionStarted(self, error)
                    stop(error: error, completion: nil)
                }
            }
        }
    }

    // MARK: - Encryption

    func resetSecureChannel() {
        environment.encryptionKey?.zeroOut()
        environment.encryptionKey = nil
        secureChannelSession?.reset()
    }

    func elevateLegacyEncryption(to encryptionMode: EncryptionMode) {
        guard encryptionMode.isStronger(than: environment.encryptionMode) else {
            return
        }

        Log.session("Elevate encryption from \(environment.encryptionMode) to \(encryptionMode)")
        environment.encryptionMode = encryptionMode
        environment.encryptionKey?.zeroOut()
        environment.encryptionKey = nil
    }

    func establishEncryptionIfNeeded(
        cardSessionEncryption: CardSessionEncryption,
        encryptionMode: EncryptionMode,
        shouldAskForAccessCode: Bool,
        completion: @escaping CompletionResult<Void>
    ) {
        if let card = environment.card, card.firmwareVersion < .v8 {
            establishLegacyEncryptionIfNeeded(encryptionMode: encryptionMode, completion: completion)
            return
        }

        Log.session("Try establish encryption for type: \(cardSessionEncryption)")

        if cardSessionEncryption == .none, encryptionMode == .none {
            Log.session("Encryption is not needed for this command")
            completion(.success(()))
            return
        }

        if let secureChannelSession = secureChannelSession,
           !secureChannelSession.isElevationRequired(for: cardSessionEncryption) {
            Log.session("Encryption elevation is not needed")
            completion(.success(()))
            return
        }

        guard environment.card != nil else {
            Log.session("Encryption can not be established because card is not read")
            completion(.failure(.missingPreflightRead))
            return
        }

        let needsAuthorizationWithAccessCode = checkIfAuthorizationWithAccessCodeIsNeeded(
            cardSessionEncryption: cardSessionEncryption,
            shouldAskForAccessCode: shouldAskForAccessCode
        )
        // Request Access Code as early as possible
        if needsAuthorizationWithAccessCode, environment.accessCode.isDefault {
            Log.session("Access code is needed, request early")
            environment.accessCode = UserCode(.accessCode, value: nil)
            pause()
            DispatchQueue.main.async { [self] in
                requestUserCode(.accessCode, showWelcomeBackWarning: false) { [weak self] result in
                    guard let self else {
                        completion(.failure(.sessionInactive))
                        return
                    }

                    switch result {
                    case .success:
                        resume()
                        establishEncryptionIfNeeded(
                            cardSessionEncryption: cardSessionEncryption,
                            encryptionMode: encryptionMode,
                            shouldAskForAccessCode: shouldAskForAccessCode,
                            completion: completion
                        )
                    case .failure(let error):
                        completion(.failure(error))
                    }
                }
            }

            return
        }

        establishSecureChannel { [weak self] result in
            guard let self else {
                completion(.failure(.sessionInactive))
                return
            }

            switch result {
            case .success:
                guard let secureChannelSession = secureChannelSession else {
                    Log.session("Secure channel session not found")
                    completion(.failure(.needEncryption))
                    return
                }

                Log.session("SecureChannel established successfully. Current access level is \(secureChannelSession.accessLevel)")

                guard needsAuthorizationWithAccessCode || secureChannelSession.isElevationRequired(for: cardSessionEncryption) else {
                    Log.session("Authorization with PIN is not needed")
                    completion(.success(()))
                    return
                }

                Log.session("Authorization with PIN is needed")
                AuthorizeWithPINTask().run(in: self) { [self] authorizeResult in
                    switch authorizeResult {
                    case .success:
                        // swiftformat:disable:next redundantSelf
                        self.environment.userCodeFlow.analytics.logAcceptedAccessCode()
                        // swiftformat:disable:next redundantSelf
                        self.requestCardAccessTokensIfNeeded(completion: completion)
                    case .failure(let error):
                        switch error {
                        case .accessCodeRequired:
                            Log.session("Authorization was failed. Wrong pin. retrying.")
                            // swiftformat:disable:next redundantSelf
                            self.handleWrongUserCode(.accessCode) { [weak self] pinResult in
                                guard let self else {
                                    completion(.failure(.sessionInactive))
                                    return
                                }

                                switch pinResult {
                                case .success:
                                    establishEncryptionIfNeeded(
                                        cardSessionEncryption: cardSessionEncryption,
                                        encryptionMode: encryptionMode,
                                        shouldAskForAccessCode: shouldAskForAccessCode,
                                        completion: completion
                                    )
                                case .failure(let error):
                                    completion(.failure(error))
                                }
                            }
                        default:
                            Log.session("Authorization was failed with error: \(error)")
                            completion(.failure(error))
                        }
                    }
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    private func establishLegacyEncryptionIfNeeded(encryptionMode: EncryptionMode, completion: @escaping CompletionResult<Void>) {
        Log.session("Try establish legacy encryption, session mode: \(environment.encryptionMode), command mode: \(encryptionMode)")

        guard encryptionMode != .none else {
            Log.session("Encryption is not needed for this command")
            completion(.success(()))
            return
        }

        elevateLegacyEncryption(to: encryptionMode)
        establishLegacyEncryption(completion)
    }

    private func establishLegacyEncryption(_ completion: @escaping CompletionResult<Void>) {
        if environment.encryptionMode == .none || environment.encryptionKey != nil {
            Log.session("Encryption is not needed or already established")
            completion(.success(()))
            return
        }

        Log.session("Try establish encryption")

        do {
            let encryptionHelper = try EncryptionHelperFactory.make(for: environment.encryptionMode)
            let openSessionCommand = OpenSessionCommand(sessionKeyA: encryptionHelper.keyA)
            openSessionCommand.run(in: self) { [weak self] result in
                guard let self else {
                    completion(.failure(.sessionInactive))
                    return
                }

                switch result {
                case .success(let response):

                    do {
                        var uid: Data
                        if let uidFromResponse = response.uid {
                            uid = uidFromResponse
                        } else {
                            if case .tag(let tagUid) = readerTag.value {
                                uid = tagUid
                            } else {
                                throw TangemSdkError.failedToEstablishEncryption
                            }
                        }

                        guard let accessCode = environment.accessCode.value else {
                            throw TangemSdkError.accessCodeRequired
                        }

                        var protocolKey = try accessCode.pbkdf2sha256(salt: uid, rounds: 50)
                        defer { protocolKey.zeroOut() }

                        var secret = try encryptionHelper.generateSecret(keyB: response.sessionKeyB)
                        defer { secret.zeroOut() }

                        let sessionKey = (secret + protocolKey).getSHA256()
                        environment.encryptionKey = sessionKey
                        Log.session("The encryption established")
                        completion(.success(()))
                    } catch {
                        completion(.failure(error.toTangemSdkError()))
                    }
                case .failure(let error):
                    completion(.failure(error))
                }
            }
        } catch {
            completion(.failure(error.toTangemSdkError()))
        }
    }

    // MARK: - Request User code

    func handleWrongUserCode(_ type: UserCodeType, completion: @escaping CompletionResult<Void>) {
        environment.userCodeFlow.analytics.logRejectedCode(of: type)

        let sdkError = TangemSdkError.from(userCodeType: type, environment: environment)

        switch sdkError {
        case .accessCodeRequired, .passcodeRequired:
            pause(message: sdkError.localizedDescription)
        default:
            pause(error: sdkError)
        }

        switch type {
        case .accessCode:
            environment.accessCode = UserCode(.accessCode, value: nil)
        case .passcode:
            environment.passcode = UserCode(.passcode, value: nil)
        }

        DispatchQueue.main.async { [self] in
            requestUserCode(type, showWelcomeBackWarning: false) { [weak self] result in
                guard let self else {
                    completion(.failure(.sessionInactive))
                    return
                }

                switch result {
                case .success:
                    resume()
                    completion(.success(()))
                case .failure(let error):
                    releaseTag()
                    completion(.failure(error))
                }
            }
        }
    }

    func requestUserCode(_ type: UserCodeType, showWelcomeBackWarning: Bool, _ completion: @escaping CompletionResult<Void>) {
        Log.session("Request user code of type: \(type)")
        let cardId = environment.card?.cardId ?? cardId
        let forgotCodeAvailability = environment.userCodeFlow.forgotCodePolicy.availability(for: environment.card, codeType: type)
        let cardIdFormatter = CardIdFormatter(style: environment.config.cardIdDisplayFormat)
        let formattedCardId = cardId.flatMap { cardIdFormatter.string(from: $0) }

        let request = UserCodeRequest(
            type: type,
            cardId: formattedCardId,
            forgotCodeAvailability: forgotCodeAvailability,
            showWelcomeBackWarning: showWelcomeBackWarning,
            userCodeFlow: environment.userCodeFlow
        ) { [weak self] result in
            guard let self = self else { return }

            func continueRunnable(code: String) {
                self.updateEnvironment(with: type, code: code)
                self.viewDelegate.setState(.default)
                self.viewDelegate.showAlertMessage(defaultScanMessage)
                completion(.success(()))
            }

            switch result {
            case .success(let code):
                continueRunnable(code: code)
            case .failure(let error):
                if case .userForgotTheCode = error {
                    viewDelegate.sessionStopped {
                        self.restoreUserCode(type, cardId: cardId) { result in
                            self.resetCodesController = nil
                            switch result {
                            case .success(let newCode):
                                continueRunnable(code: newCode)
                            case .failure(let error):
                                completion(.failure(error))
                            }
                        }
                    }
                } else {
                    completion(.failure(error))
                }
            }
        }

        viewDelegate.setState(.requestCode(request))
    }

    func fetchAccessCodeIfNeeded() {
        Log.session("Try fetch an access code")
        guard let card = environment.card, card.isAccessCodeSet,
              let accessCodeValue = accessCodeRepository?.fetch(for: card.cardId) else {
            return
        }

        Log.session("The access code fetched successfully")
        environment.accessCode = UserCode(.accessCode, value: accessCodeValue)
    }

    func saveAccessCodeIfNeeded() {
        guard let card = environment.card,
              let code = environment.accessCode.value,
              card.firmwareVersion < .v8 else {
            return
        }

        Log.session("Try save an access code")

        do {
            try accessCodeRepository?.save(code, for: card.cardId, firmwareVersion: card.firmwareVersion)
            accessCodeRepository?.lock()
            Log.session("The access code saved successfully")
        } catch {
            Log.error(error)
        }
    }

    func handleHealthIfNeeded(_ completion: @escaping () -> Void) {
        guard Config.handleHealth, environment.card?.hasHealthReport == true else {
            completion()
            return
        }

        Log.session("Show health alert")
        pause()
        viewDelegate.showHealthAlert(onContinue: completion)
    }

    private func updateEnvironment(with type: UserCodeType, code: String) {
        switch type {
        case .accessCode:
            environment.accessCode = UserCode(.accessCode, stringValue: code)
        case .passcode:
            environment.passcode = UserCode(.passcode, stringValue: code)
        }
    }

    private func restoreUserCode(_ type: UserCodeType, cardId: String?, _ completion: @escaping CompletionResult<String>) {
        var config = environment.config
        config.accessCodeRequestPolicy = .default
        let resetService = ResetPinService(config: config, viewDelegateFactory: viewDelegateFactory)
        let viewDelegate = viewDelegateFactory.makeResetCodesViewDelegate()
        resetCodesController = ResetCodesController(
            resetService: resetService,
            viewDelegate: viewDelegate,
            userCodeFlow: environment.userCodeFlow,
            accessCodeSaver: AccessCodeSystemPasswordSaver(config: config, reason: .reset)
        )
        resetCodesController!.cardIdDisplayFormat = config.cardIdDisplayFormat
        resetCodesController!.start(codeType: type, cardId: cardId, completion: completion)
    }

    private func resetSensitiveData() {
        resetSecureChannel()
        // Reset the working copy to wipe the live secrets; the template is reset separately
        // because it may hold an access code preset at session start.
        environment.reset()
        _environment.reset()
        environment = _environment
        environment.userCodeFlow.analytics.discardSubmittedCode()
    }
}

// MARK: - Secure Channel

private extension CardSession {
    func establishSecureChannel(completion: @escaping CompletionResult<Void>) {
        Log.session("Establish secure channel")

        guard let card = environment.card else {
            Log.session("Encryption can not be established because card is not read")
            completion(.failure(.missingPreflightRead))
            return
        }

        secureChannelSession = SecureChannelSession(cardId: card.cardId)
        environment.encryptionMode = .none
        environment.encryptionKey?.zeroOut()
        environment.encryptionKey = nil

        if environment.cardAccessTokens == nil {
            EstablishSecureChannelWithSecurityDelayTask()
                .run(in: self) { result in
                    switch result {
                    case .success:
                        self.secureChannelRetryCount = 0
                        completion(.success(()))
                    case .failure(let error):
                        completion(.failure(error))
                    }
                }
        } else {
            EstablishSecureChannelWithAccessTokenTask().run(in: self) { result in
                switch result {
                case .success:
                    self.secureChannelRetryCount = 0
                    completion(.success(()))
                case .failure(let error):
                    if case .invalidAccessTokens = error, self.secureChannelRetryCount < Self.maxSecureChannelRetries {
                        self.secureChannelRetryCount += 1
                        self.establishSecureChannel(completion: completion)
                    } else {
                        completion(.failure(error))
                    }
                }
            }
        }
    }

    func checkIfAuthorizationWithAccessCodeIsNeeded(cardSessionEncryption: CardSessionEncryption, shouldAskForAccessCode: Bool) -> Bool {
        // Some commands handle pin by themselves
        if !shouldAskForAccessCode {
            return false
        }

        // Access code is set
        if let card = environment.card, card.isAccessCodeSet {
            // Authorization is mandatory by command
            if cardSessionEncryption == .secureChannelWithPIN {
                return true
            }

            // Authorization is mandatory by user
            if card.userSettings.isPINRequired {
                return true
            }

            // No access tokens, pin must be entered
            if environment.cardAccessTokens == nil {
                return true
            }
        }

        return false
    }

    func requestCardAccessTokensIfNeeded(completion: @escaping CompletionResult<Void>) {
        guard cardAccessTokensRepository != nil else {
            completion(.success(()))
            return
        }

        guard environment.cardAccessTokens == nil else {
            completion(.success(()))
            return
        }

        if let card = environment.card,
           card.settings.isBackupRequired,
           card.backupStatus?.isActive == false {
            completion(.success(()))
            return
        }

        ManageAccessTokensTask()
            .run(in: self, completion: completion)
    }
}

// MARK: - Access Tokens

extension CardSession {
    func resetAccessTokens() {
        environment.cardAccessTokens = nil
        if let cardId = environment.card?.cardId {
            try? cardAccessTokensRepository?.deleteTokens(for: [cardId])
        }
    }

    func fetchAccessTokensIfNeeded() {
        Log.session("Try fetch access tokens")
        guard let card = environment.card,
              let tokens = cardAccessTokensRepository?.fetch(for: card.cardId) else {
            return
        }

        environment.cardAccessTokens = tokens
        Log.session("Access tokens fetched successfully")
    }

    func saveAccessTokensIfNeeded() {
        Log.session("Try save access tokens")
        guard let card = environment.card,
              let tokens = environment.cardAccessTokens else {
            return
        }

        do {
            try cardAccessTokensRepository?.save(tokens, for: card.cardId)
            Log.session("Access tokens saved successfully")
        } catch {
            Log.error(error)
        }
    }
}

// MARK: - JSON RPC

extension CardSession {
    /// Convenience method for jsonrpc requests running
    /// - Parameters:
    ///   - jsonRequest: request to run
    ///   - completion: CardSessionRunnable response converted to json string
    func run(jsonRequest: String, completion: @escaping (String) -> Void) {
        guard let jsonConverter else {
            completion(TangemSdkError.jsonConverterNotSet.toJsonResponse().json)
            return
        }

        do {
            let request = try JSONRPCRequest(jsonString: jsonRequest)
            let runnable = try jsonConverter.convert(request: request)
            runnable.run(in: self) {
                completion($0.toJsonResponse(id: request.id).json)
                self.resetSensitiveData()
            }
        } catch {
            completion(error.toJsonResponse().json)
        }
    }
}

// MARK: - CardSessionState

public extension CardSession {
    enum CardSessionState {
        case inactive
        case active
    }
}
