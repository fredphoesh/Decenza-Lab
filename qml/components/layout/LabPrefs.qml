pragma Singleton
import QtQuick
import QtCore as QC

// Decenza-Lab: which home screen is shown, kept in one place so every page follows it.
QC.Settings {
    category: "lab"
    property bool newHome: true
    // Shot shown greyed under the next live shot for comparison (0 = none).
    property int lockedShotId: 0
    // Live graph zooms to full screen when a shot starts.
    property bool fullScreenDuringShots: false
    // The home screen's own line choice, separate from Shot Review's (JSON of show* keys).
    property string homeCurves: '{"showPressure":true,"showFlow":true,"showTemperature":true,"showWeight":true}'

    function curveOn(key: string): bool {
        if (key === "advancedMode") return false
        try { return JSON.parse(homeCurves)[key] === true } catch (e) { return false }
    }
    function setCurve(key: string, on: bool): void {
        let map = {}
        try { map = JSON.parse(homeCurves) } catch (e) {}
        map[key] = on
        homeCurves = JSON.stringify(map)
    }
    // NEXT GRIND choices, one per bean and profile, dropped once that pair is pulled again.
    // JSON: {key: {by, ts, pkg, claude: {setting, reason, shotTs}, you: {setting}}}.
    // `by` is the one in use: "claude", "you" or "calculated". Each keeps its own number, so
    // the user can compare them and switch.
    property string nextGrinds: "{}"
    // The shot each profile is judged against. JSON, read by src/core/referenceshot.h:
    // {profile title: {shotId, resistance, durationSec, yieldG}}.
    property string referenceShots: "{}"

    function _map(json: string): var {
        try { return JSON.parse(json) || {} } catch (e) { return {} }
    }
    function grindKey(roaster: string, coffee: string, profile: string): string {
        return JSON.stringify([roaster.trim().toLowerCase(), coffee.trim().toLowerCase(), profile])
    }
    function plannedGrind(key: string, packageId: real): var {
        const plan = _map(nextGrinds)[key]
        if (!plan || Number(plan.pkg) !== packageId) return null
        return plan.claude || plan.you ? plan : null
    }
    function _savePlan(key: string, plan: var): void {
        const map = _map(nextGrinds)
        plan.ts = Math.floor(Date.now() / 1000)
        map[key] = plan
        nextGrinds = JSON.stringify(map)
        sync()
    }
    // `entry` = {setting, ...} for `by` ("you" or "claude"), which comes into use.
    function planGrind(key: string, packageId: real, by: string, entry: var): void {
        const plan = plannedGrind(key, packageId) || {}
        plan[by] = entry
        plan.by = by
        plan.pkg = packageId
        _savePlan(key, plan)
    }
    function useGrind(key: string, packageId: real, by: string): void {
        const plan = plannedGrind(key, packageId)
        if (!plan) return
        plan.by = by
        _savePlan(key, plan)
    }
    function dropPlannedGrind(key: string): void {
        const map = _map(nextGrinds)
        if (map[key] === undefined) return
        delete map[key]
        nextGrinds = JSON.stringify(map)
        sync()
    }
    // `latest` maps a key to the time of its newest shot: a plan older than that is used up.
    function dropUsedPlans(latest: var): void {
        const map = _map(nextGrinds)
        let changed = false
        for (const key of Object.keys(map)) {
            if (Number(latest[key] || 0) > Number(map[key].ts || 0)) { delete map[key]; changed = true }
        }
        if (!changed) return
        nextGrinds = JSON.stringify(map)
        sync()
    }

    function referenceShotId(profile: string): real {
        const ref = _map(referenceShots)[profile]
        return ref ? Number(ref.shotId) : 0
    }
    function setReferenceShot(profile: string, shot: var): void {
        const map = _map(referenceShots)
        map[profile] = { shotId: Number(shot.id), resistance: Number(shot.detectorResults.pourMetrics.resistance),
                         durationSec: Number(shot.durationSec || 0), yieldG: Number(shot.finalWeightG || 0) }
        referenceShots = JSON.stringify(map)
        sync()
    }
    function clearReferenceShot(profile: string): void {
        const map = _map(referenceShots)
        delete map[profile]
        referenceShots = JSON.stringify(map)
        sync()
    }

    // Recipe ids the AI must not learn from or compare with, comma-separated
    // (read as lab/aiExcludedRecipes by the AI's history blocks).
    property string aiExcludedRecipes: ""

    function aiExcluded(recipeId: int): bool {
        return aiExcludedRecipes.split(",").indexOf(String(recipeId)) >= 0
    }
    function setAiExcluded(recipeId: int, excluded: bool): void {
        let ids = aiExcludedRecipes.split(",").filter(x => x !== "" && x !== String(recipeId))
        if (excluded) ids.push(String(recipeId))
        aiExcludedRecipes = ids.join(",")
        sync()
    }
}
