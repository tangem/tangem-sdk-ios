//
//  TangemSdkStyle.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2021 Tangem AG. All rights reserved.
//

import Foundation
import SwiftUI

public class TangemSdkStyle: ObservableObject {
    public var colors: Colors = .default
    public var textSizes: TextSizes = .default
    public var indicatorWidth: Float = 12
    public var scanTagImage: ScanTagImage = .genericCard

    public static var `default`: TangemSdkStyle = .init()
}

public extension TangemSdkStyle {
    struct Colors {
        /// Tint color of the interface. Note that due to the inability to convert SwiftUI.Color to UIKit.UIColor you have to set the two separately
        public var tint: Color = .blue
        public var tintUIColor: UIColor = .blue

        public var errorTint: Color = .red

        /// Primary button style matching the main app's MainButton(.primary)
        public var buttonColors: ButtonColors = .init(
            foregroundColor: .adaptiveColor(
                dark: UIColor(red: 30 / 255, green: 30 / 255, blue: 30 / 255, alpha: 1),
                light: .white
            ),
            backgroundColor: .adaptiveColor(
                dark: UIColor(red: 201 / 255, green: 201 / 255, blue: 201 / 255, alpha: 1),
                light: UIColor(red: 30 / 255, green: 30 / 255, blue: 30 / 255, alpha: 1)
            ),
            disabledForegroundColor: .adaptiveColor(
                dark: UIColor(red: 73 / 255, green: 73 / 255, blue: 73 / 255, alpha: 1),
                light: UIColor(red: 201 / 255, green: 201 / 255, blue: 201 / 255, alpha: 1)
            ),
            disabledBackgroundColor: .adaptiveColor(
                dark: UIColor(red: 48 / 255, green: 48 / 255, blue: 48 / 255, alpha: 1),
                light: UIColor(red: 235 / 255, green: 235 / 255, blue: 235 / 255, alpha: 1)
            )
        )

        /// Secondary button style matching the main app's MainButton(.secondary)
        public var secondaryButtonColors: ButtonColors = .init(
            foregroundColor: .adaptiveColor(
                dark: .white,
                light: UIColor(red: 30 / 255, green: 30 / 255, blue: 30 / 255, alpha: 1)
            ),
            backgroundColor: .adaptiveColor(
                dark: UIColor(red: 59 / 255, green: 59 / 255, blue: 59 / 255, alpha: 1),
                light: UIColor(red: 235 / 255, green: 235 / 255, blue: 235 / 255, alpha: 1)
            ),
            disabledForegroundColor: .adaptiveColor(
                dark: UIColor(red: 73 / 255, green: 73 / 255, blue: 73 / 255, alpha: 1),
                light: UIColor(red: 201 / 255, green: 201 / 255, blue: 201 / 255, alpha: 1)
            ),
            disabledBackgroundColor: .adaptiveColor(
                dark: UIColor(red: 48 / 255, green: 48 / 255, blue: 48 / 255, alpha: 1),
                light: UIColor(red: 235 / 255, green: 235 / 255, blue: 235 / 255, alpha: 1)
            )
        )

        /// Secondary text color matching the main app's Text.secondary
        public var secondaryText: Color = .adaptiveColor(
            dark: UIColor(red: 176 / 255, green: 176 / 255, blue: 176 / 255, alpha: 1),
            light: UIColor(red: 101 / 255, green: 101 / 255, blue: 101 / 255, alpha: 1)
        )

        public var indicatorBackground: Color = .adaptiveColor(dark: .darkGray, light: UIColor.LightPalette.indicatorBackground)

        public var phoneBackground: Color = .adaptiveColor(dark: .black, light: .white)

        public var phoneStroke: Color = .adaptiveColor(dark: .white, light: .black)

        public var cardColor: Color = .adaptiveColor(dark: UIColor.DarkPalette.cardColor, light: UIColor.LightPalette.cardColor)

        public var starsColor: Color = .init(UIColor.systemGray5) // Card's stars

        public static var `default`: Colors = .init()
    }

    struct ButtonColors {
        public var foregroundColor: Color = .white

        public var backgroundColor: Color = .blue

        public var disabledForegroundColor: Color = .gray

        public var disabledBackgroundColor: Color = .init(UIColor.systemGray5)
    }
}

public extension TangemSdkStyle {
    struct TextSizes {
        public var indicatorLabel: CGFloat = 50

        public static var `default`: TextSizes = .init()
    }
}

public extension TangemSdkStyle {
    /// Options for displaying different tags on the scanning screen
    enum ScanTagImage {
        /// Generic card provided by the SDK
        case genericCard

        /// Generic ring provided by the SDK
        case genericRing

        /// A custom tag made out of a UIImage instance.
        /// The image can be shifted vertically from the standard position by specifying `verticalOffset`.
        /// Note that the width of the image will be limited to a certain size, while the height will be determined by the aspect ratio of the image.
        /// The value of the width can be found in ReadView.swift and is 210 points at the time of the writing.
        case image(uiImage: UIImage, verticalOffset: Double)
    }
}

extension TangemSdkStyle {
    func withUserCodeDesign() -> TangemSdkStyle {
        let style = TangemSdkStyle()
        style.textSizes = textSizes
        style.indicatorWidth = indicatorWidth
        style.scanTagImage = scanTagImage
        style.colors = colors
        style.colors.secondaryText = Color(UIColor.UserCodeDesign.textSecondary)
        style.colors.buttonColors = ButtonColors(
            foregroundColor: Color(UIColor.UserCodeDesign.textInversePrimary),
            backgroundColor: Color(UIColor.UserCodeDesign.bgInverse),
            disabledForegroundColor: Color(UIColor.UserCodeDesign.textTertiary),
            disabledBackgroundColor: Color(UIColor.UserCodeDesign.bgTransparentSecondary)
        )
        return style
    }
}
