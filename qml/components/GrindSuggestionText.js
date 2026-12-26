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

// The Next Grind popup's account of a calculated number: { title, body }. `s` is the
// suggestion as GrindSuggestionRequest.computed.
function basis(s, targetTitle, when, translate) {
    var profile = String(s.startProfileName || "")
    var setting = String(s.startShotSetting || "")
    var sameProfile = profile === targetTitle
    var shot = sameProfile
        ? translate("nextGrind.basis.same", "Same bean and profile, ground at %1.").arg(setting)
        : translate("nextGrind.basis.other", "Same bean on %1, ground at %2.").arg(profile).arg(setting)
    var title = translate("nextGrind.basis.title", "Based on your shot of %1").arg(when)
    var source = String(s.source || "")
    if (source === "tooFine" || source === "tooCoarse")
        return { title: title, body: shot + " " + faultText(s, translate) + " "
            + (source === "tooFine"
               ? translate("nextGrind.basis.coarser", "So go coarser, to %1.")
               : translate("nextGrind.basis.finer", "So go finer, to %1.")).arg(s.setting) }
    if (source === "reference")
        return { title: title, body: shot + " " + translate("nextGrind.basis.reference",
                 "It is your reference shot for this profile.") }
    if (source === "rated" || source === "sameUgs")
        return { title: title, body: shot + " " + translate("nextGrind.basis.rated",
                 "You rated it %1, your best with this bean.").arg(s.startRating) }
    if (source === "history")
        return { title: title, body: shot + " " + translate("nextGrind.basis.history",
                 "It is your cleanest recent shot, so keep that grind.") }
    return { title: title, body: shot + " " + translate("nextGrind.basis.estimate",
             "%1 is adjusted for the difference between the two profiles.").arg(s.setting) }
}

// Why the shot was judged too fine or too coarse (ShotAnalysis grindCallBasis).
function faultText(s, translate) {
    var fine = s.source === "tooFine"
    switch (String(s.startBasis || "")) {
    case "pressureRescue":
        return translate("nextGrind.fault.rescue",
            "It was too fine: the pressure was raised by hand at %1 s to keep it flowing.").arg(s.startRescueSec)
    case "choked":
        return translate("nextGrind.fault.choked", "It was much too fine: the puck choked.")
    case "overshoot":
        return translate("nextGrind.fault.overshoot", "It was much too coarse: it gushed past its target.")
    case "reference":
        return fine ? translate("nextGrind.fault.slower", "It was too fine: it ran slower than your reference shot.")
                    : translate("nextGrind.fault.faster", "It was too coarse: it ran faster than your reference shot.")
    case "yield":
        return fine ? translate("nextGrind.fault.cut", "It was too fine: it ran slowly and was stopped before its target.")
                    : translate("nextGrind.fault.extended", "It was too coarse: it was run on past its target.")
    default:
        return fine ? translate("nextGrind.fault.below", "It was too fine: the flow stayed below the profile's target.")
                    : translate("nextGrind.fault.above", "It was too coarse: the flow ran above the profile's target.")
    }
}
