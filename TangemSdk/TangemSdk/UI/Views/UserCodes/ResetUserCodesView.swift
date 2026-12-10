//
//  ResetUserCodesView.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2021 Tangem AG. All rights reserved.
//

import Foundation
import SwiftUI

struct ResetUserCodesView: View {
    let title: String
    let cardId: String
    let card: CardType
    let backupCardName: String
    let messageTitle: String
    let messageBody: String
    let completion: CompletionResult<Bool>

    @EnvironmentObject var style: TangemSdkStyle
    @Environment(\.userCodeFlow) private var userCodeFlow

    var body: some View {
        if userCodeFlow?.usesNewFlow == true {
            newDesignBody
        } else {
            legacyBody
        }
    }

    private var newDesignBody: some View {
        VStack(spacing: 0) {
            FillingScrollView { size in
                VStack(spacing: 0) {
                    Spacer()

                    cardsStack(size)

                    Spacer()
                        .frame(minHeight: 32, maxHeight: 96)

                    UserCodeHeadline(title: messageTitle, message: messageBody)

                    Spacer()
                }
            }

            SdkButton(
                title: "common_continue".localized,
                colors: style.colors.buttonColors,
                action: onContinue
            )
        }
        .padding([.horizontal, .bottom])
        .userCodeToolbar(onClose: onCancel)
    }

    private var legacyBody: some View {
        GeometryReader { geo in
            VStack(alignment: .center, spacing: 0) {
                UserCodeHeaderView(
                    title: title,
                    cardId: cardId,
                    onCancel: onCancel
                )
                .padding(.top, 8)
                .padding(.bottom, 50)

                cardsStack(geo.size)

                Spacer()

                Text(messageTitle)
                    .font(Font.system(size: 28).bold())
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 16)

                Text(messageBody)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 16))

                Spacer()

                SdkButton(
                    title: "common_continue".localized,
                    colors: style.colors.buttonColors,
                    action: onContinue
                )
            }
        }
        .padding([.horizontal, .bottom])
        .userCodeToolbar(onClose: onCancel)
    }

    @ViewBuilder
    private func cardsStack(_ size: CGSize) -> some View {
        let topCardWidth = 0.8 * size.width
        let topCardHeight = 0.6 * topCardWidth

        let bottomCardWidth = 0.88 * topCardWidth
        let bottomCardHeight = 0.88 * topCardHeight

        let cards: [BadgedCardView] = [
            .init(
                cardColor: Color(UIColor.systemGray5),
                starsColor: .gray,
                name: backupCardName,
                badgeBackground: .gray.opacity(0.25),
                badgeForeground: .gray
            ),

            .init(
                cardColor: style.colors.tint,
                starsColor: .white,
                name: "reset_codes_current_card".localized,
                badgeBackground: .white.opacity(0.25),
                badgeForeground: .white
            ),
        ]
        ZStack {
            cards[card.topIndex]
                .frame(width: bottomCardWidth, height: bottomCardHeight)
                .offset(y: 0.16 * bottomCardHeight)

            cards[card.bottomIndex]
                .frame(width: topCardWidth, height: topCardHeight)
        }
    }

    private func onCancel() {
        completion(.failure(.userCancelled))
    }

    private func onContinue() {
        completion(.success(true))
    }
}

// MARK: - Previews

#Preview {
    Group {
        ResetUserCodesView(
            title: "Reset access code",
            cardId: "Card 0000 1111 2222 3333 444",
            card: .origin,
            backupCardName: "Linked card",
            messageTitle: "Tap the card you want to restore",
            messageBody: "First, prepare the card for restore process.",
            completion: { _ in }
        )

        ResetUserCodesView(
            title: "Reset access code",
            cardId: "Card 0000 1111 2222 3333 444",
            card: .backup,
            backupCardName: "Linked card",
            messageTitle: "Tap the card you want to restore",
            messageBody: "First, prepare the card for restore process.",
            completion: { _ in }
        )
        .preferredColorScheme(.dark)
    }
    .environmentObject(TangemSdkStyle())
}
