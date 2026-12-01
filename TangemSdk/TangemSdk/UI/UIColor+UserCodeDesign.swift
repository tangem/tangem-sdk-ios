//
//  UIColor+UserCodeDesign.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import UIKit

extension UIColor {
    enum UserCodeDesign {
        static let bgPrimary = UIColor(light: 0xFFF4F4F4, dark: 0xFF0F0F0F)
        static let bgInverse = UIColor(light: 0xFF0F0F0F, dark: 0xFFF4F4F4)
        static let bgTransparentSecondary = UIColor(light: 0x1A0F0F0F, dark: 0x1AFFFFFF)
        static let textPrimary = UIColor(light: 0xFF0F0F0F, dark: 0xFFFFFFFF)
        static let textSecondary = UIColor(light: 0x990F0F0F, dark: 0x99FFFFFF)
        static let textTertiary = UIColor(light: 0x660F0F0F, dark: 0x4DFFFFFF)
        static let textInversePrimary = UIColor(light: 0xFFFFFFFF, dark: 0xFF0F0F0F)
    }

    private convenience init(light: UInt32, dark: UInt32) {
        self.init { $0.userInterfaceStyle == .dark ? UIColor(argb: dark) : UIColor(argb: light) }
    }

    private convenience init(argb: UInt32) {
        self.init(
            red: CGFloat((argb >> 16) & 0xFF) / 255,
            green: CGFloat((argb >> 8) & 0xFF) / 255,
            blue: CGFloat(argb & 0xFF) / 255,
            alpha: CGFloat((argb >> 24) & 0xFF) / 255
        )
    }
}
