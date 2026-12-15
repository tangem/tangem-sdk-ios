//
//  ChangeUserCodeView.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2021 Tangem AG. All rights reserved.
//

import SwiftUI

struct ChangeUserCodeView: View {
    let type: UserCodeType
    let title: String
    let cardId: String
    let placeholder: String
    let confirmationPlaceholder: String
    let completion: CompletionResult<String>

    @State private var code: String = ""
    @State private var confirmation: String = ""
    @State private var error: String = ""
    @State private var edgeSpacesWarnedCode: String?
    @State private var isContinueDisabled: Bool = true
    @State private var validationTimer: Timer? = nil

    @EnvironmentObject var style: TangemSdkStyle
    @Environment(\.userCodeFlow) private var userCodeFlow

    private var keepsAccessCodeEdgeSpaces: Bool {
        userCodeFlow?.keepsAccessCodeEdgeSpaces ?? false
    }

    private var allowsPaste: Bool {
        !(type == .accessCode && keepsAccessCodeEdgeSpaces)
    }

    private var showsEdgeSpacesWarning: Bool {
        edgeSpacesWarnedCode == code
    }

    private var validator: ChangeUserCodeValidator {
        ChangeUserCodeValidator(
            type: type,
            normalizer: UserCodeNormalizer(keepsAccessCodeEdgeSpaces: keepsAccessCodeEdgeSpaces)
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            UserCodeHeaderView(
                title: title,
                cardId: cardId,
                onCancel: onCancel
            )
            .padding(.top, 8)

            FloatingTextField(
                title: placeholder,
                text: $code.onUpdate(scheduleValidation),
                onCommit: onDone,
                shouldBecomeFirstResponder: true,
                allowsPaste: allowsPaste
            )
            .padding(.top, 16)

            FloatingTextField(
                title: confirmationPlaceholder,
                text: $confirmation.onUpdate(scheduleValidation),
                onCommit: onDone,
                allowsPaste: allowsPaste
            )
            .padding(.top, 8)

            Text(error)
                .font(.system(size: 13))
                .foregroundColor(style.colors.errorTint)

            if showsEdgeSpacesWarning {
                UserCodeEdgeSpacesHint(text: "user_code_edge_spaces_warning".localized)
            }

            VStack(spacing: 0) {
                Spacer()

                SdkButton(
                    title: "common_continue".localized,
                    colors: style.colors.buttonColors,
                    isDisabled: isContinueDisabled,
                    action: onDone
                )
            }
        }
        .padding([.horizontal, .bottom])
        .userCodeToolbar(onClose: onCancel)
    }

    private func onCancel() {
        completion(.failure(.userCancelled))
    }

    private func onDone() {
        guard !isContinueDisabled else {
            return
        }

        switch validator.submit(code: code, confirmation: confirmation, warnedCode: edgeSpacesWarnedCode) {
        case .blocked:
            break
        case .showEdgeSpacesWarning:
            edgeSpacesWarnedCode = code
        case .proceed(let validCode):
            UIApplication.shared.endEditing()
            completion(.success(validCode))
        }
    }

    private func scheduleValidation() {
        validationTimer?.invalidate()
        validationTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: false, block: validateInput)
    }

    private func validateInput(_ timer: Timer? = nil) {
        error = ""
        isContinueDisabled = true

        switch validator.validate(code: code, confirmation: confirmation) {
        case .empty:
            break
        case .mismatch:
            error = "pin_confirm_error_format".localized
        case .tooShort:
            error = type.shortLengthErrorMessage
        case .valid:
            isContinueDisabled = false
        }
    }
}

// MARK: - Previews

#Preview {
    Group {
        ChangeUserCodeView(
            type: .accessCode,
            title: "Title",
            cardId: "0000 1111 2222 3333 444",
            placeholder: "Enter code",
            confirmationPlaceholder: "Confirm",
            completion: { _ in }
        )
        ChangeUserCodeView(
            type: .accessCode,
            title: "Title",
            cardId: "0000 1111 2222 3333 444",
            placeholder: "Enter code",
            confirmationPlaceholder: "Confirm",
            completion: { _ in }
        )
        .preferredColorScheme(.dark)
    }
    .environmentObject(TangemSdkStyle())
}
