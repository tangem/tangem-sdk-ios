//
//  EnterUserCodeView.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2021 Tangem AG. All rights reserved.
//

import SwiftUI

struct EnterUserCodeView: View {
    let title: String
    let subtitle: String
    let placeholder: String
    let forgotCodeAvailability: ForgotCodeAvailability
    let completion: (Result<String, TangemSdkError>, TangemSdkIdentifier.InputMethod) -> Void

    @EnvironmentObject var style: TangemSdkStyle
    @Environment(\.userCodeFlow) private var userCodeFlow

    @State private var isLoading: Bool = false
    @State private var code: String = ""
    @State private var inputMethod: TangemSdkIdentifier.InputMethod = .typed
    @State private var isResetAlertPresented: Bool = false

    private var isContinueDisabled: Bool {
        code.trim().isEmpty
    }

    private var showsForgotButton: Bool {
        forgotCodeAvailability != .notOffered
    }

    private var resetUnavailabilityReason: UserCodeResetUnavailabilityReason? {
        guard case .blocked(let reason) = forgotCodeAvailability else {
            return nil
        }

        return reason
    }

    private var usesNewDesign: Bool {
        userCodeFlow?.usesNewEnterCodeScreen == true
    }

    private var buttonColors: TangemSdkStyle.ButtonColors {
        usesNewDesign ? style.withUserCodeDesign().colors.buttonColors : style.colors.buttonColors
    }

    var body: some View {
        Group {
            if usesNewDesign {
                content
            } else {
                legacyBody
            }
        }
        .onChange(of: code) { [oldCode = code] newCode in
            inputMethod = UserCodeInputMethodDetector.inputMethod(from: oldCode, to: newCode)
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            FillingScrollView { _ in
                VStack(alignment: .leading, spacing: 24) {
                    header

                    VStack(alignment: .leading, spacing: 0) {
                        codeField

                        if showsForgotButton {
                            forgotLink
                        }
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 24)
            }

            VStack(spacing: 12) {
                warningNotice

                continueButton
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .foregroundColor(Color(UIColor.UserCodeDesign.textPrimary))
        .background(Color(UIColor.UserCodeDesign.bgPrimary).ignoresSafeArea())
        .onAppear(perform: onAppear)
        .userCodeToolbar(onClose: onCancel)
        .alert(
            resetUnavailabilityReason?.title ?? "",
            isPresented: $isResetAlertPresented,
            presenting: resetUnavailabilityReason,
            actions: { reason in Button(reason.buttonTitle) {} },
            message: { reason in Text(reason.message) }
        )
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)

            Text(subtitle)
                .font(.callout)
                .foregroundColor(Color(UIColor.UserCodeDesign.textSecondary))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var codeField: some View {
        FocusableTextField(
            shouldBecomeFirstResponder: true,
            text: $code,
            onCommit: onDone,
            prompt: Text(placeholder).foregroundColor(Color(UIColor.UserCodeDesign.textTertiary)),
            allowsAutofill: userCodeFlow?.usesPasswordManager ?? true
        )
        .font(.subheadline)
        .tint(Color(UIColor.UserCodeDesign.textStatusInfo))
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) {
            Color(UIColor.UserCodeDesign.borderTertiary)
                .frame(height: 1)
        }
    }

    private var forgotLink: some View {
        Button(action: forgot) {
            Text("reset_codes_btn_forgot_your_code".localized)
                .font(.subheadline.weight(.medium))
                .foregroundColor(Color(UIColor.UserCodeDesign.textStatusInfo))
                .padding(.vertical, 12)
        }
        .disabled(isLoading)
    }

    private var warningNotice: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.callout)
                .foregroundColor(Color(UIColor.UserCodeDesign.iconStatusWarning))
                .frame(minWidth: 20, minHeight: 20)

            Text("user_code_request_warning".localized)
                .font(.subheadline.weight(.medium))
                .foregroundColor(Color(UIColor.UserCodeDesign.textSecondary))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.UserCodeDesign.bgStatusWarningSubtle))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color(UIColor.UserCodeDesign.borderStatusWarningSubtle), lineWidth: 1)
        )
    }

    private var legacyBody: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    UserCodeHeaderView(title: title, cardId: subtitle, onCancel: onCancel)
                        .padding(.top, 8)

                    codeInput
                        .padding(.top, 16)

                    SecurityNoticeView()
                        .padding(.top, 8)

                    footer
                }
                .padding([.horizontal, .bottom])
                .onAppear(perform: onAppear)
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .userCodeToolbar(onClose: onCancel)
    }

    private var codeInput: some View {
        FloatingTextField(
            title: placeholder,
            text: $code,
            onCommit: onDone,
            shouldBecomeFirstResponder: true
        )
    }

    private var footer: some View {
        VStack(spacing: 16) {
            Spacer()

            if showsForgotButton {
                SdkButton(
                    title: "reset_codes_btn_forgot_your_code".localized,
                    colors: style.colors.secondaryButtonColors,
                    isDisabled: isLoading,
                    action: forgot
                )
            }

            continueButton
        }
    }

    private var continueButton: some View {
        SdkButton(
            title: "common_continue".localized,
            colors: buttonColors,
            isDisabled: isContinueDisabled,
            isLoading: isLoading,
            action: onDone,
            trailing: {
                if usesNewDesign {
                    Image("tangem_icon", bundle: .sdkBundle)
                }
            }
        )
    }

    private func onAppear() {
        if isLoading {
            isLoading = false
        }
    }

    private func onCancel() {
        completion(.failure(.userCancelled), inputMethod)
    }

    func forgot() {
        switch forgotCodeAvailability {
        case .notOffered:
            break
        case .available:
            completion(.failure(.userForgotTheCode), inputMethod)
        case .blocked(let reason):
            userCodeFlow?.analytics.deliver(.buttonTapped(.forgotCode, screen: .enterUserCode))
            userCodeFlow?.analytics.deliver(.resetCodesUnavailable(reason: reason.analyticsReason))
            isResetAlertPresented = true
        }
    }

    private func onDone() {
        if isContinueDisabled {
            return
        }

        UIApplication.shared.endEditing()
        isLoading = true

        let userCode = code.trim()
        completion(.success(userCode), inputMethod)
    }
}

// MARK: - Previews

#Preview {
    Group {
        EnterUserCodeView(
            title: "Title",
            subtitle: "0000 1111 2222 3333 444",
            placeholder: "Enter code",
            forgotCodeAvailability: .available,
            completion: { _, _ in }
        )
        EnterUserCodeView(
            title: "Title",
            subtitle: "0000 1111 2222 3333 444",
            placeholder: "Enter code",
            forgotCodeAvailability: .available,
            completion: { _, _ in }
        )
        .preferredColorScheme(.dark)
    }
    .environmentObject(TangemSdkStyle())
}

#Preview("New design") {
    EnterUserCodeView(
        title: "Enter access code",
        subtitle: "The code you created during wallet setup\nfor your device ••0000",
        placeholder: "Access Code",
        forgotCodeAvailability: .available,
        completion: { _, _ in }
    )
    .environment(\.userCodeFlow, UserCodeFlow(
        usesNewFlow: false,
        showsResetCodesIntro: false,
        usesNewEnterCodeScreen: true,
        supportHandler: nil,
        analyticsHandler: nil
    ))
    .environment(\.userCodeScreen, .enterUserCode)
    .environmentObject(TangemSdkStyle().withUserCodeDesign())
}

#Preview("New design, code cannot be reset") {
    EnterUserCodeView(
        title: "Enter access code",
        subtitle: "The code you created during wallet setup\nfor your device ••0000",
        placeholder: "Access Code",
        forgotCodeAvailability: .blocked(.recoveryDisabled),
        completion: { _, _ in }
    )
    .environment(\.userCodeFlow, UserCodeFlow(
        usesNewFlow: false,
        showsResetCodesIntro: false,
        usesNewEnterCodeScreen: true,
        supportHandler: nil,
        analyticsHandler: nil
    ))
    .environment(\.userCodeScreen, .enterUserCode)
    .environmentObject(TangemSdkStyle().withUserCodeDesign())
}
