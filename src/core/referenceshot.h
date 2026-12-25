#pragma once

#include "core/appsettings.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QString>

// The shot the user marked "Use as reference for this profile" (Decendant). LabPrefs.qml
// writes it as JSON under lab/referenceShots: {profile title: {shotId, resistance,
// durationSec, yieldG}}. The figures are copied from the shot's own
// detectorResults.pourMetrics when it is marked, so judging a shot reads no second shot.
struct ReferenceShot {
    qint64 shotId = 0;
    double resistance = 0.0;   // ShotAnalysis::PourMetrics::resistance
    double durationSec = 0.0;
    double yieldG = 0.0;
    bool isValid() const { return shotId > 0 && resistance > 0.0; }

    static ReferenceShot forProfile(const QString& profileTitle)
    {
        ReferenceShot ref;
        if (profileTitle.isEmpty()) return ref;
        const QByteArray raw = AppSettings().value(QStringLiteral("lab/referenceShots")).toString().toUtf8();
        const QJsonObject o = QJsonDocument::fromJson(raw).object().value(profileTitle).toObject();
        ref.shotId = o.value(QStringLiteral("shotId")).toInteger();
        ref.resistance = o.value(QStringLiteral("resistance")).toDouble();
        ref.durationSec = o.value(QStringLiteral("durationSec")).toDouble();
        ref.yieldG = o.value(QStringLiteral("yieldG")).toDouble();
        return ref;
    }
};
