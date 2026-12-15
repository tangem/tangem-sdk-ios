//
//  FocusableTextField.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2022 Tangem AG. All rights reserved.
//

import Foundation
import SwiftUI
import Combine

struct FocusableTextField: View {
    let shouldBecomeFirstResponder: Bool
    let text: Binding<String>
    var onCommit: () -> Void = {}
    var allowsAutofill: Bool = true
    var allowsPaste: Bool = true

    @FocusState private var focusedField: Field?
    @State private var focusRequest: Int = 0
    @StateObject private var model: FocusableTextFieldModel = .init()

    var body: some View {
        if allowsPaste {
            secureField
        } else {
            unpastableField
        }
    }

    private var unpastableField: some View {
        UnpastableSecureField(text: text, focusRequest: focusRequest, onCommit: onCommit)
            .onAppear(perform: model.onAppear)
            .onReceive(model.focusPublisher) { _ in
                if shouldBecomeFirstResponder {
                    focusRequest += 1
                }
            }
    }

    private var secureField: some View {
        SecureField("", text: text)
            .onSubmit(onCommit)
            .focused($focusedField, equals: .secure)
            .keyboardType(.default)
            .textContentType(allowsAutofill ? nil : .oneTimeCode)
            .writingToolsBehaviorDisabled()
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .onAppear(perform: model.onAppear)
            .onReceive(model.focusPublisher) { _ in
                if shouldBecomeFirstResponder {
                    focusedField = .secure
                }
            }
    }

    init(
        shouldBecomeFirstResponder: Bool,
        text: Binding<String>,
        onCommit: @escaping () -> Void = {},
        allowsAutofill: Bool = true,
        allowsPaste: Bool = true
    ) {
        self.shouldBecomeFirstResponder = shouldBecomeFirstResponder
        self.text = text
        self.onCommit = onCommit
        self.allowsAutofill = allowsAutofill
        self.allowsPaste = allowsPaste
    }
}

private extension FocusableTextField {
    enum Field: Hashable {
        case secure
    }
}

private class FocusableTextFieldModel: ObservableObject {
    var focusPublisher: PassthroughSubject<Void, Never> = .init()

    private var appearPublisher: CurrentValueSubject<Bool, Never> = .init(false)
    private var activePublisher: CurrentValueSubject<Bool, Never> = .init(UIApplication.shared.isActive)
    private var bag: Set<AnyCancellable> = .init()

    private var becomeActivePublisher: AnyPublisher<Void, Never> {
        NotificationCenter.default
            .publisher(for: UIApplication.didBecomeActiveNotification)
            .map { _ in () }
            .eraseToAnyPublisher()
    }

    init() {
        bind()
    }

    func onAppear() {
        appearPublisher.send(true)
    }

    private func bind() {
        becomeActivePublisher
            .sink { [weak self] _ in
                self?.activePublisher.send(true)
            }
            .store(in: &bag)

        appearPublisher
            .filter { $0 }
            .combineLatest(activePublisher.filter { $0 })
            .sink { [weak self] _ in
                self?.focusPublisher.send(())
            }
            .store(in: &bag)
    }
}

private extension UIApplication {
    var isActive: Bool {
        applicationState == .active
    }
}

private extension View {
    @ViewBuilder
    func writingToolsBehaviorDisabled() -> some View {
        if #available(iOS 18.0, *) {
            self.writingToolsBehavior(.disabled)
        } else {
            self
        }
    }
}
