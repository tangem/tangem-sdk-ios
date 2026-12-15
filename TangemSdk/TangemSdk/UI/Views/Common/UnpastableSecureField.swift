//
//  UnpastableSecureField.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI
import UIKit

final class UnpastableTextField: UITextField {
    private static let blockedActions: Set<Selector> = [
        #selector(UIResponderStandardEditActions.paste(_:)),
        #selector(UIResponderStandardEditActions.pasteAndMatchStyle(_:)),
        #selector(UIResponderStandardEditActions.pasteAndGo(_:)),
        #selector(UIResponderStandardEditActions.pasteAndSearch(_:)),
    ]

    override init(frame: CGRect) {
        super.init(frame: frame)
        isSecureTextEntry = true
        keyboardType = .default
        autocorrectionType = .no
        autocapitalizationType = .none
        spellCheckingType = .no
        smartDashesType = .no
        smartQuotesType = .no
        smartInsertDeleteType = .no

        if #available(iOS 18.0, *) {
            writingToolsBehavior = .none
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        guard !Self.blockedActions.contains(action) else {
            return false
        }

        return super.canPerformAction(action, withSender: sender)
    }
}

struct UnpastableSecureField: UIViewRepresentable {
    @Binding var text: String
    let focusRequest: Int
    let onCommit: () -> Void

    func makeUIView(context: Context) -> UnpastableTextField {
        let field = UnpastableTextField()
        field.font = .systemFont(ofSize: 17)
        field.delegate = context.coordinator
        field.textDropDelegate = context.coordinator
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        return field
    }

    func updateUIView(_ field: UnpastableTextField, context: Context) {
        context.coordinator.parent = self

        if field.text != text {
            field.text = text
        }

        if focusRequest != context.coordinator.handledFocusRequest {
            context.coordinator.handledFocusRequest = focusRequest
            Task { @MainActor in
                field.becomeFirstResponder()
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, UITextFieldDelegate, UITextDropDelegate {
        var parent: UnpastableSecureField
        var handledFocusRequest = 0

        init(parent: UnpastableSecureField) {
            self.parent = parent
        }

        @objc
        func editingChanged(_ field: UITextField) {
            parent.text = field.text ?? ""
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            parent.onCommit()
            return false
        }

        func textDroppableView(_ textDroppableView: UIView & UITextDroppable, proposalForDrop drop: UITextDropRequest) -> UITextDropProposal {
            UITextDropProposal(operation: .cancel)
        }
    }
}
