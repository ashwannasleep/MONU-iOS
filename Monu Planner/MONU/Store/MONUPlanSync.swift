import Foundation
import Amplify
import WidgetKit

// MARK: - Plan sync
//
// The rhythm (monthly goals, weekly reviews, year reflections) and the
// vision statement live on-device as JSON. To follow the user to a new
// phone, the whole bundle is mirrored into one record of the existing
// YearlyGoal table (no schema change), marked by its title. The newer side
// wins, compared by when the bundle was last edited. Account deletion
// already wipes YearlyGoal, so this record goes with it.

/// Lists every record of a type the user owns. AppSync scans the shared
/// table and filters by owner per page, so a single page can miss records
/// (or hold none of them) once the table grows: follow every page.
enum MONUAPI {
    static func listAll<M: Model>(_ type: M.Type) async throws -> [M] {
        var page = try await Amplify.API.query(request: .list(type)).get()
        var items = Array(page)
        var pages = 1
        while page.hasNextPage(), pages < 200 {
            page = try await page.getNextPage()
            items.append(contentsOf: page)
            pages += 1
        }
        return items
    }
}

struct MONUCloudPlan: Codable {
    var rhythm: MONURhythmState
    var vision: String
    var updatedAt: Date
}

extension MONUStore {
    static let planMarker = "monu.plan.v1"
    private static let planUpdatedKey = "monu_plan_updated_at"
    private static let planOwnerKey = "monu_plan_owner"

    /// When this device's plan was last edited (distantPast if never).
    var localPlanUpdatedAt: Date {
        get {
            let t = UserDefaults.standard.double(forKey: Self.planUpdatedKey)
            return t > 0 ? Date(timeIntervalSince1970: t) : .distantPast
        }
        set { UserDefaults.standard.set(newValue.timeIntervalSince1970, forKey: Self.planUpdatedKey) }
    }

    private var hasLocalPlan: Bool {
        rhythm != MONURhythmState() || !visionStatement.isBlank
    }

    /// Called from the rhythm / vision didSet: stamp the edit and upload it
    /// shortly after typing stops.
    func planDidChange() {
        guard !isPreviewData, !isApplyingRemotePlan else { return }
        localPlanUpdatedAt = Date()
        planPushTask?.cancel()
        planPushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let self else { return }
            if self.planPulled {
                await self.pushPlan()
            } else {
                // Never reached the server yet: compare first, so a stale
                // device can't create a second record.
                await self.syncPlan()
            }
        }
    }

    /// Pull the cloud copy and reconcile. Safe to call on every foreground.
    func syncPlan() async {
        guard !isPreviewData, !isSyncingPlan else { return }
        isSyncingPlan = true
        defer { isSyncingPlan = false }

        guard await localPlanBelongsToCurrentUser() else { return }
        // Offline or the request failed: keep working locally, retry later.
        guard let records = try? await MONUAPI.listAll(YearlyGoal.self) else { return }

        let decoder = JSONDecoder()
        let candidates: [(record: YearlyGoal, plan: MONUCloudPlan)] = records
            .filter { $0.title == Self.planMarker }
            .compactMap { record in
                guard let data = record.details?.data(using: .utf8),
                      let plan = try? decoder.decode(MONUCloudPlan.self, from: data) else { return nil }
                return (record, plan)
            }
            .sorted { $0.plan.updatedAt > $1.plan.updatedAt }
        planPulled = true

        // Two devices created a record at the same moment: keep the newest.
        for extra in candidates.dropFirst() {
            _ = try? await Amplify.API.mutate(request: .delete(extra.record))
        }

        guard let newest = candidates.first else {
            planRecord = nil
            if hasLocalPlan { await pushPlan() }
            return
        }
        planRecord = newest.record

        let local = localPlanUpdatedAt
        if newest.plan.updatedAt > local {
            isApplyingRemotePlan = true
            rhythm = newest.plan.rhythm
            visionStatement = newest.plan.vision
            isApplyingRemotePlan = false
            localPlanUpdatedAt = newest.plan.updatedAt
        } else if local > newest.plan.updatedAt {
            await pushPlan()
        }
    }

    private func pushPlan() async {
        // One upload at a time, so a quick second edit can't create a
        // second record while the first create is still in flight.
        guard !isPushingPlan else { planPushPending = true; return }
        isPushingPlan = true
        defer {
            isPushingPlan = false
            if planPushPending {
                planPushPending = false
                Task { await pushPlan() }
            }
        }
        if localPlanUpdatedAt == .distantPast { localPlanUpdatedAt = Date() }
        let plan = MONUCloudPlan(rhythm: rhythm, vision: visionStatement, updatedAt: localPlanUpdatedAt)
        guard let data = try? JSONEncoder().encode(plan),
              let json = String(data: data, encoding: .utf8) else { return }
        do {
            let saved: YearlyGoal
            if var record = planRecord {
                // Edit the fetched record so its owner field is kept.
                record.details = json
                saved = try await Amplify.API.mutate(request: .update(record)).get()
            } else {
                let record = YearlyGoal(year: 0, title: Self.planMarker, details: json)
                saved = try await Amplify.API.mutate(request: .create(record)).get()
            }
            planRecord = saved
        } catch {
            // Stays on-device; the next edit or launch tries again.
            print("⚠️ MONUStore plan sync failed: \(error)")
        }
    }

    /// If a different account last used this device, its plan must not be
    /// shown to, or uploaded into, the account signed in now.
    private func localPlanBelongsToCurrentUser() async -> Bool {
        guard let user = try? await Amplify.Auth.getCurrentUser() else { return false }
        let defaults = UserDefaults.standard
        if let previous = defaults.string(forKey: Self.planOwnerKey), previous != user.userId {
            isApplyingRemotePlan = true
            rhythm = MONURhythmState()
            visionStatement = ""
            isApplyingRemotePlan = false
            defaults.removeObject(forKey: Self.planUpdatedKey)
            planRecord = nil
            planPulled = false
        }
        defaults.set(user.userId, forKey: Self.planOwnerKey)
        return true
    }

    /// Everything on this device that belongs to the signed-in account.
    /// Called on sign-out and account deletion, so the next person to sign
    /// in on this phone starts clean.
    static func clearLocalAccountData() {
        let defaults = UserDefaults.standard
        for key in ["monu_name", "user_email", "monu_vision_statement",
                    "monu_rhythm_v1", planUpdatedKey, planOwnerKey] {
            defaults.removeObject(forKey: key)
        }
        UserDefaults(suiteName: "group.com.ashleychang.monuplanner")?.removeObject(forKey: "monu_widget_snapshot")
        WidgetCenter.shared.reloadAllTimelines()
    }
}
