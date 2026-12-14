#include "localsettings/localsettings.h"
#include "virtualkeyboard/doublepinyin.h"

#include <QQmlContext>
#include <QQmlEngine>
#include <QtQuickTest/quicktest.h>

class Setup : public QObject, public LocalSettings {
    Q_OBJECT
    QVariant getValue(const QString &, const QString &, const QVariant &fallback) override {
        return fallback;
    }
    void setValue(const QString &, const QString &, const QVariant &) override {}

public slots:
    void qmlEngineAvailable(QQmlEngine *engine) {
        auto correction = new DoublePinyin(*this);
        correction->setParent(engine);
        engine->rootContext()->setContextProperty("engineUnderTest", correction);
        engine->rootContext()->setContextProperty("QT_VERSION_MAJOR", 6);
    }
};

QUICK_TEST_MAIN_WITH_SETUP(correction, Setup)
#include "runner.moc"
