//
//  EnvironmentValues+UserCodeFlow.swift
//  TangemSdk
//
//  Created by [REDACTED_AUTHOR]
//  Copyright © 2026 Tangem AG. All rights reserved.
//

import SwiftUI

extension EnvironmentValues {
    @Entry var userCodeFlow: UserCodeFlow? = nil
    @Entry var userCodeScreen: TangemSdkIdentifier.Screen? = nil
    @Entry var hostsUserCodeToolbar: Bool = false
}
