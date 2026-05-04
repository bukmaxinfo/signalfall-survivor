import Foundation

#if canImport(FirebaseCore)
import FirebaseCore
#endif

#if canImport(FirebaseAuth)
import FirebaseAuth
#endif

#if canImport(FirebaseFirestore)
import FirebaseFirestore
#endif

#if canImport(FirebaseAnalytics)
import FirebaseAnalytics
#endif

enum FirebaseFoundation {
    static func configure() {
        #if canImport(FirebaseCore)
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        signInAnonymouslyIfNeeded()
        #endif
    }

    static func signInAnonymouslyIfNeeded() {
        #if canImport(FirebaseAuth)
        guard Auth.auth().currentUser == nil else { return }
        Auth.auth().signInAnonymously { _, error in
            if let error {
                NSLog("Anonymous auth failed: %@", String(describing: error))
            }
        }
        #endif
    }

    static var currentUserID: String? {
        #if canImport(FirebaseAuth)
        return Auth.auth().currentUser?.uid
        #else
        return nil
        #endif
    }

    static func logEvent(_ name: String, parameters: [String: Any] = [:]) {
        #if canImport(FirebaseAnalytics)
        Analytics.logEvent(name, parameters: parameters)
        #endif
    }

    static func syncRelaySave(_ save: RelaySave) {
        #if canImport(FirebaseFirestore) && canImport(FirebaseAuth)
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let payload: [String: Any] = [
            "highestUnlockedChapter": save.highestUnlockedChapter,
            "scrap": save.scrap,
            "wallTier": save.wallTier,
            "operatorRank": save.operatorRank,
            "chipSlots": save.chipSlots,
            "bestScore": save.bestScore,
            "shopSupplyDropDay": save.shopSupplyDropDay,
            "updatedAt": FieldValue.serverTimestamp()
        ]
        Firestore.firestore()
            .collection("relaySaves")
            .document(uid)
            .setData(payload, merge: true)
        #endif
    }
}

enum AnalyticsEvent {
    static func runStart(chapter: Int) {
        FirebaseFoundation.logEvent("run_start", parameters: ["chapter": chapter])
    }

    static func runComplete(chapter: Int, victory: Bool, duration: TimeInterval, score: Int) {
        FirebaseFoundation.logEvent("run_complete", parameters: [
            "chapter": chapter,
            "victory": victory,
            "duration_sec": Int(duration.rounded()),
            "score": score
        ])
    }

    static func levelUp(level: Int, upgrade: String) {
        FirebaseFoundation.logEvent("level_up", parameters: [
            "level": level,
            "upgrade": upgrade
        ])
    }

    static func metaUpgrade(type: String, tier: Int) {
        FirebaseFoundation.logEvent("meta_upgrade", parameters: [
            "type": type,
            "tier": tier
        ])
    }
}
