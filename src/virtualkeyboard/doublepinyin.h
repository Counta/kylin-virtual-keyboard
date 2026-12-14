#pragma once

#include <QFutureWatcher>
#include <QHash>
#include <QVariantMap>

class LocalSettings;

// Optional Microsoft double-pinyin suggestions from Rime Ice's static word list.
class DoublePinyin final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)

public:
    explicit DoublePinyin(LocalSettings &settings);
    bool available() const { return !path_.isEmpty(); }
    bool enabled() const { return enabled_; }
    bool ready() const { return !words_.isEmpty(); }
    void setEnabled(bool enabled);
    Q_INVOKABLE QVariantMap suggest(const QString &code, bool split = false) const;

signals:
    void availableChanged();
    void enabledChanged();
    void readyChanged();

private:
    struct Entry {
        QString word;
        int weight = 0;
    };
    using Words = QHash<QByteArray, Entry>;
    static Words loadWords(const QString &path);
    void startLoading();

    LocalSettings &settings_;
    QString path_;
    bool enabled_ = false;
    QFutureWatcher<Words> loader_;
    Words words_;
};
