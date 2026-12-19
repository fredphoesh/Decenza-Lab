#include "labshare.h"

#include <QDesktopServices>
#include <QUrl>
#include <QUrlQuery>

#ifdef Q_OS_ANDROID
#include <QJniObject>

static QJniObject labContext()
{
    return QJniObject::callStaticObjectMethod("org/qtproject/qt/android/QtNative", "getContext",
                                              "()Landroid/content/Context;");
}
static constexpr const char* kLabShareClass = "io/github/kulitorum/decenza_de1/LabShare";
#endif

LabShare::LabShare(QObject* parent) : QObject(parent)
{
    refresh();
}

QString LabShare::lastTargetLabel() const
{
    return m_lastLabel.isEmpty() ? QStringLiteral("Gmail") : m_lastLabel;
}

void LabShare::refresh()
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = labContext();
    if (!ctx.isValid()) return;
    const QString label = QJniObject::callStaticObjectMethod(
        kLabShareClass, "lastLabel", "(Landroid/content/Context;)Ljava/lang/String;",
        ctx.object()).toString();
    if (label != m_lastLabel) {
        m_lastLabel = label;
        emit lastTargetChanged();
    }
#endif
}

static void openMailto(const QString& subject, const QString& text)
{
    QUrl url(QStringLiteral("mailto:"));
    QUrlQuery q;
    q.addQueryItem(QStringLiteral("subject"), subject);
    q.addQueryItem(QStringLiteral("body"), text);
    url.setQuery(q);
    QDesktopServices::openUrl(url);
}

void LabShare::share(const QString& subject, const QString& text)
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = labContext();
    if (ctx.isValid()) {
        QJniObject::callStaticMethod<void>(
            kLabShareClass, "share", "(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;)V",
            ctx.object(), QJniObject::fromString(subject).object<jstring>(),
            QJniObject::fromString(text).object<jstring>());
        return;
    }
#endif
    openMailto(subject, text);
}

void LabShare::shareToLast(const QString& subject, const QString& text)
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = labContext();
    if (ctx.isValid()) {
        QJniObject::callStaticMethod<void>(
            kLabShareClass, "shareToLast", "(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;)V",
            ctx.object(), QJniObject::fromString(subject).object<jstring>(),
            QJniObject::fromString(text).object<jstring>());
        return;
    }
#endif
    openMailto(subject, text);
}
