//
//  loik_mon_ocrApp.swift
//  loik mon ocr
//
//  Created by Saik Chan on 30/12/2026.
//

import MonCore
import SwiftUI

@main
struct loik_mon_ocrApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var model = AppModel()

    var body: some Scene {
        Window("Loik Mon OCR", id: "main") {
            RootView()
                .environment(model)
                .appLanguage(model.language)
                .appTheme(model.theme)
                .frame(minWidth: 900, minHeight: 560)
                .task(model.start)
                .task(model.fonts.watch)
                .onAppear { delegate.model = model }
        }
        .defaultSize(width: 1320, height: 860)
        .commands { AppCommands(model: model) }

        Settings {
            SettingsView()
                .environment(model)
                .appLanguage(model.language)
                .appTheme(model.theme)
        }
    }
}
