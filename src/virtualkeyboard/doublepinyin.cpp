#include "doublepinyin.h"
#include "localsettings/localsettings.h"

#include <QFile>
#include <QFileInfo>
#include <QStandardPaths>
#include <QtConcurrentRun>

namespace {
// Canonical spellings for double_pinyin_mspy. Never expand the user's input.
QByteArray encodeSyllable(const QByteArray &syllable) {
    static const QHash<QByteArray, char> finals = {
        {"iu",'q'}, {"ia",'w'}, {"ua",'w'}, {"er",'r'}, {"uan",'r'},
        {"van",'r'}, {"ue",'t'}, {"ve",'t'}, {"v",'y'}, {"uai",'y'},
        {"uo",'o'}, {"un",'p'}, {"vn",'p'}, {"iong",'s'}, {"ong",'s'},
        {"iang",'d'}, {"uang",'d'}, {"en",'f'}, {"eng",'g'}, {"ang",'h'},
        {"ian",'m'}, {"an",'j'}, {"iao",'c'}, {"ao",'k'}, {"ai",'l'},
        {"ei",'z'}, {"ie",'x'}, {"ui",'v'}, {"ou",'b'}, {"in",'n'}, {"ing",';'}
    };
    if (syllable.isEmpty()) return {};
    char initial = syllable.at(0);
    int offset = 1;
    if (QByteArray("aoe").contains(initial)) {
        initial = 'o';
        offset = 0;
    } else if (syllable.startsWith("sh")) {
        initial = 'u';
        offset = 2;
    } else if (syllable.startsWith("ch")) {
        initial = 'i';
        offset = 2;
    } else if (syllable.startsWith("zh")) {
        initial = 'v';
        offset = 2;
    }
    auto tail = syllable.mid(offset);
    char final = finals.value(tail);
    if (!final && tail.size() == 1 && QByteArray("aioue").contains(tail.at(0)))
        final = tail.at(0);
    if (!final || initial < 'a' || initial > 'z') return {};
    return QByteArray(1, initial).append(final);
}
}

DoublePinyin::DoublePinyin(LocalSettings &settings) : settings_(settings) {
    const auto root = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
                      + "/fcitx5/rime/";
    if (!QFileInfo::exists(root + "build/double_pinyin_mspy.schema.yaml")) return;
    path_ = root + "cn_dicts/base.dict.yaml";
    if (!QFileInfo(path_).isFile()) {
        path_.clear();
        return;
    }
    connect(&loader_, &QFutureWatcher<Words>::finished, this, [this] {
        words_ = loader_.result();
        if (words_.isEmpty()) {
            path_.clear();
            emit availableChanged();
        }
        emit readyChanged();
    });
    enabled_ = settings_.getValue("correction", "mspy", false).toBool();
    if (enabled_) startLoading();
}

void DoublePinyin::startLoading() {
    if (available() && !ready() && !loader_.isRunning())
        loader_.setFuture(QtConcurrent::run(&DoublePinyin::loadWords, path_));
}

void DoublePinyin::setEnabled(bool enabled) {
    if (enabled_ == enabled || !available()) return;
    enabled_ = enabled;
    settings_.setValue("correction", "mspy", enabled_);
    if (enabled_) startLoading();
    emit enabledChanged();
}

DoublePinyin::Words DoublePinyin::loadWords(const QString &path) {
    QFile file(path);
    Words words;
    if (!file.open(QIODevice::ReadOnly)) return words;
    // Only read the standard word / pronunciation / frequency rows. No YAML
    // includes, user dictionary, history or input samples.
    while (!file.atEnd()) {
        auto line = file.readLine();
        if (line.startsWith('#')) continue;
        int last = line.lastIndexOf('\t');
        if (last < 0) continue;
        int weight = line.mid(last + 1).toInt();
        if (weight < 50000) continue;
        auto fields = line.split('\t');
        if (fields.size() != 3) continue;
        auto syllables = fields.at(1).split(' ');
        if (syllables.size() < 2 || syllables.size() > 4) continue;
        QByteArray code;
        for (const auto &syllable : syllables) code += encodeSyllable(syllable);
        if (code.size() != syllables.size() * 2) continue;
        auto &entry = words[code];
        if (entry.weight < weight) {
            entry.weight = weight;
            entry.word = QString::fromUtf8(fields.first());
        }
    }
    return words;
}

QVariantMap DoublePinyin::suggest(const QString &code, bool split) const {
    if (!enabled_ || !ready() || code.size() < 4 || code.size() > 9) return {};
    const auto input = code.toLatin1();
    if (words_.contains(input)) return {};

    // One edit only. Probe the index, never scan the dictionary on a tap.
    // QWERTY order, with the two G/V keys and the left semicolon in Dock.
    static const QByteArray keys("qwertyuiopasdfghjkl;zxcvbnm");
    static const char *const classicNeighbors[] = {
        "wa", "qeas", "wrsd", "etdf", "ryfg", "tugh", "yihj", "uojk", "ipkl", "ol;",
        "qwsz", "weadzx", "ersfcx", "rtdgvc", "tyfhbv", "yugjnb", "uihkmn", "iojlm", "opk;", "lp",
        "asx", "zsdc", "xdfv", "cfgb", "vghn", "bhjm", "njk"
    };
    static const char *const splitNeighbors[] = {
        "w;a", "qeas", "wrsd", "etdf", "rfg", "ugh", "yighj", "uohjk", "ipjkl", "okl",
        "qw;sz", "weadzx", "ersfxc", "rtdgcv", "tfvyuhb", "yuigjvbn", "uiohkbnm", "iopjlnm", "opkm", "qa",
        "asx", "zsdc", "xdfv", "cfghb", "vnghj", "bmhjk", "njkl"
    };
    const auto neighbors = split ? splitNeighbors : classicNeighbors;
    for (char c : input)
        if (!keys.contains(c)) return {};
    auto best = words_.constEnd();
    auto consider = [&](const QByteArray &candidate) {
        auto it = words_.constFind(candidate);
        if (it != words_.constEnd() && (best == words_.constEnd() || it->weight > best->weight))
            best = it;
    };
    for (int i = 0; i < input.size(); ++i) {
        if (input.size() % 2) {
            if (i && input[i] == input[i - 1])
                consider(QByteArray(input).remove(i, 1));
            continue;
        }
        auto changed = input;
        if (i && input[i] != input[i - 1]) {
            changed[i - 1] = input[i];
            changed[i] = input[i - 1];
            consider(changed);
            changed[i - 1] = input[i - 1];
        }
        for (auto p = neighbors[keys.indexOf(input[i])]; *p; ++p) {
            changed[i] = *p;
            consider(changed);
        }
    }
    if (best == words_.constEnd()) return {};
    return {{"word", best->word}, {"code", QString::fromLatin1(best.key())}};
}
