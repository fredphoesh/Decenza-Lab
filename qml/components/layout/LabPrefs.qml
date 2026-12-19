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
