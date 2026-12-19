#pragma once

#include <QObject>
#include <QtQmlIntegration/qqmlintegration.h>

// Decenza-Lab: Android share sheet, plus "send to the app used last time".
// Elsewhere share falls back to an email link.
class LabShare : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // Name of the app the user last shared to ("Gmail" until they share).
    Q_PROPERTY(QString lastTargetLabel READ lastTargetLabel NOTIFY lastTargetChanged)

public:
    explicit LabShare(QObject* parent = nullptr);

    QString lastTargetLabel() const;
    Q_INVOKABLE void share(const QString& subject, const QString& text);
    Q_INVOKABLE void shareToLast(const QString& subject, const QString& text);
    // The chooser reports the pick asynchronously; call when the app comes back.
    Q_INVOKABLE void refresh();

signals:
    void lastTargetChanged();

private:
    QString m_lastLabel;
};
