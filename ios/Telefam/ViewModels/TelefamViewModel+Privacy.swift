import Foundation

@MainActor
extension TelefamViewModel {
    private static let privacyVaultKey = "privacy_settings_json"

    func restorePrivacySettingsCache() {
        if let raw = core.vaultGet(key: Self.privacyVaultKey),
           let decoded = try? JSONDecoder().decode(PrivacySettingsPayload.self, from: raw) {
            self.privacySettings = decoded
        }
    }

    func persistPrivacySettingsCache(_ payload: PrivacySettingsPayload) {
        if let data = try? JSONEncoder().encode(payload) {
            core.vaultPut(key: Self.privacyVaultKey, data: data)
        }
    }

    func clearPrivacySettingsLocalCache() {
        core.vaultDelete(key: Self.privacyVaultKey)
        privacySettings = .defaultValue
        isPrivacySettingsOpen = false
        isThemeSelectorOpen = false
        privacyToastMessage = nil
    }

    func openPrivacySettings() {
        isPrivacySettingsOpen = true
        isThemeSelectorOpen = false
        Task { await refreshPrivacySettings() }
    }

    func closePrivacySettings() {
        isPrivacySettingsOpen = false
        isThemeSelectorOpen = false
    }

    func openThemeSelector() {
        isThemeSelectorOpen = true
    }

    func closeThemeSelector() {
        isThemeSelectorOpen = false
    }

    func refreshPrivacySettings() async {
        guard session != nil else { return }
        if let res = try? await withAuthedRetry({ tok in
            try await self.api.fetchPrivacySettings(token: tok)
        }) {
            self.privacySettings = res
            persistPrivacySettingsCache(res)
        }
    }

    func updatePrivacySetting(_ payload: UpdatePrivacySettingsPayload, toast: String = "Privacy setting updated") async {
        let previous = privacySettings
        var optimistic = previous
        if let v = payload.who_can_screenshot { optimistic.who_can_screenshot = v }
        if let v = payload.online_indicators { optimistic.online_indicators = v }
        if let v = payload.typing_indicators { optimistic.typing_indicators = v }
        if let v = payload.read_receipts { optimistic.read_receipts = v }
        if let v = payload.forward_message { optimistic.forward_message = v }
        if let v = payload.copy_messages { optimistic.copy_messages = v }
        if let v = payload.save_media { optimistic.save_media = v }
        if let v = payload.message_request { optimistic.message_request = v }
        if let v = payload.call_permission { optimistic.call_permission = v }
        if let v = payload.change_theme_permission { optimistic.change_theme_permission = v }
        if let v = payload.selected_theme_id { optimistic.selected_theme_id = v }

        self.privacySettings = optimistic
        persistPrivacySettingsCache(optimistic)

        do {
            let updated = try await withAuthedRetry { tok in
                try await self.api.updatePrivacySettings(token: tok, payload: payload)
            }
            self.privacySettings = updated
            persistPrivacySettingsCache(updated)
            self.privacyToastMessage = toast
        } catch {
            self.privacySettings = previous
            persistPrivacySettingsCache(previous)
            self.privacyToastMessage = TelefamCoreBridge.sanitizeError(httpStatus: 0)
        }
    }

    func selectChatTheme(_ themeId: String) async {
        var req = UpdatePrivacySettingsPayload()
        req.selected_theme_id = themeId
        await updatePrivacySetting(req, toast: "Theme updated")
    }
}
