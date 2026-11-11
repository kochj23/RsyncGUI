//
//  AppAI.swift
//  RsyncGUI
//
//  The app's one AI object (NovaAIKit 1.0.0). Settings persist in UserDefaults (no secrets); API keys live only
//  in the Keychain under com.jkoch.rsyncgui.<backend>. Backends: Auto, Ollama, MLX, TinyLLM, TinyChat, OpenWebUI,
//  Nova Gateway, OpenRouter, OpenAI. When AI is off or unreachable every feature uses its built-in behaviour.
//
//  Author: Jordan Koch
//

import Foundation
import NovaAIKit

@MainActor
enum AppAI {
    nonisolated static let appID = "rsyncgui"
    nonisolated static let appName = "RsyncGUI"

    static let shared: NovaAI = {
        let ai = NovaAI(configuration: NovaAIConfiguration(appID: appID, appName: appName))
        AppAI.migrateLegacy(ai)
        return ai
    }()
}

// MARK: - One-time migration of the pre-NovaAIKit settings and keys

extension AppAI {
    /// Old Keychain service of the removed backend manager (accounts were the `AIBackend_*` names).
    static let legacyBackendService = "com.digitalnoise.RsyncGUI"
    /// Old Keychain service of the removed OpenRouter load balancer.
    static let legacyOpenRouterService = "com.jordankoch.rsyncgui.openrouter"
    /// Keychain accounts of the removed Google/Azure/AWS/IBM backends (no successor; deleted, never read out).
    static let legacyObsoleteAccounts = ["AIBackend_GoogleCloud_Key", "AIBackend_Azure_Key", "AIBackend_Azure_Endpoint",
                                         "AIBackend_AWS_AccessKey", "AIBackend_AWS_SecretKey",
                                         "AIBackend_IBM_Key", "AIBackend_IBM_URL"]
    /// UserDefaults of the removed load balancer (`LLMBalancer_*`).
    static let legacyBalancerURLKeys: [String: NovaAIBackend] = ["LLMBalancer_ollamaURL": .ollama,
                                                                  "LLMBalancer_novaGatewayURL": .novaGateway]
    static let legacyObsoleteDefaults = ["LLMBalancer_useAllLocalModels", "LLMBalancer_enableAllFrontierModels",
                                         "LLMBalancer_useNovaGateway", "LLMBalancer_ollamaURL",
                                         "LLMBalancer_novaGatewayURL"]
    static let balancerMigratedMarker = "RsyncGUI.legacyBalancerMigrated"

    static func migrateLegacy(_ ai: NovaAI, defaults: UserDefaults = .standard, legacyKeys: (any NovaAIKeyStore)? = nil) {
        // 3a. Old backend-manager UserDefaults (backend, Ollama model, on/off); plaintext OpenAI key → Keychain;
        //     obsolete Google/Azure/AWS/IBM secrets and guardian logs deleted.
        ai.migrateFromLegacyAIBackendManager(defaults: defaults)

        // 3b. Old Keychain items → com.jkoch.rsyncgui.<backend>. Both were this app's alone.
        ai.migrateLegacyKey(service: legacyBackendService, account: "AIBackend_OpenAI_Key", to: .openAI,
                            deleteLegacy: true, legacyStore: legacyKeys)
        ai.migrateLegacyKey(service: legacyOpenRouterService, account: "apiKey", to: .openRouter,
                            deleteLegacy: true, legacyStore: legacyKeys)

        // 3c. Removed backends' secrets: delete only.
        ai.keys.deleteObsoleteLegacyItems(service: legacyBackendService, accounts: legacyObsoleteAccounts,
                                          legacyStore: legacyKeys)
        ai.keys.deleteObsoleteLegacyItems(service: legacyBackendService, legacyStore: legacyKeys)

        // 3d. The removed load balancer's endpoint URLs (once); its on/off toggles have no successor.
        guard !defaults.bool(forKey: balancerMigratedMarker) else { return }
        for (key, backend) in legacyBalancerURLKeys {
            if let url = defaults.string(forKey: key), !url.isEmpty, url != backend.defaultURL {
                ai.settings.setURL(url, for: backend)
            }
        }
        legacyObsoleteDefaults.forEach { defaults.removeObject(forKey: $0) }
        defaults.set(true, forKey: balancerMigratedMarker)
    }
}
