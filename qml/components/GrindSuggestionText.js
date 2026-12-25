.pragma library

// The sentence naming the shot a grind suggestion rests on
// (DialingBlocks::grindSuggestionFor), shared by the Genius Grind popup and the recipe
// wizard. `when` is the shot's local date and time; `translate` is
// TranslationManager.translate, named so the string scan finds the calls.
function sourceLine(s, targetTitle, when, translate) {
    var profile = String(s.startProfileName || "")
    var setting = String(s.startShotSetting || "")
    var rating = Number(s.startRating || 0)
    switch (String(s.source || "")) {
    case "you":
        return translate("nextGrind.source.you", "Set by you. It stays until you next pull this bean with this profile.")
    case "claude":
        return translate("nextGrind.source.claude", "Suggested by Claude after your last shot.")
    case "reference":
        return translate("nextGrind.source.reference", "Your reference shot for %1, %2, at %3.")
                   .arg(profile).arg(when).arg(setting)
    case "tooFine":
        return translate("nextGrind.source.tooFine", "Your %1 shot of %2 at %3 was too fine, so go coarser.")
                   .arg(profile).arg(when).arg(setting)
    case "tooCoarse":
        return translate("nextGrind.source.tooCoarse", "Your %1 shot of %2 at %3 was too coarse, so go finer.")
                   .arg(profile).arg(when).arg(setting)
    case "rated":
        return translate("geniusGrind.source.rated", "Your %1 shot of %2, rated %3, at %4.")
                   .arg(profile).arg(when).arg(rating).arg(setting)
    case "history":
        return translate("geniusGrind.source.history", "Your latest %1 shot of this coffee, %2, at %3.")
                   .arg(profile).arg(when).arg(setting)
    case "sameUgs":
        return translate("geniusGrind.source.sameUgs",
                  "Your %1 shot of %2, rated %3, at %4. It sits at the same UGS as %5.")
                   .arg(profile).arg(when).arg(rating).arg(setting).arg(targetTitle)
    default:
        return rating > 0
            ? translate("geniusGrind.source.derivedRated",
                 "Estimated from your %1 shot of %2, rated %3, at %4, using your grinder calibration.")
                  .arg(profile).arg(when).arg(rating).arg(setting)
            : translate("geniusGrind.source.derived",
                 "Estimated from your %1 shot of %2, at %3, using your grinder calibration.")
                  .arg(profile).arg(when).arg(setting)
    }
}
