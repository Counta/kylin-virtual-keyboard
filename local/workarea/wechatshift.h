#pragma once

#include <QDBusConnectionInterface>
#include <QDBusVirtualObject>
#include <QTemporaryFile>
#include <functional>

// KWin owns the Wayland window coordinates. Keep the original frame inside
// the script, so unmapping the keyboard restores it even if our helper exits.
class WeChatShift : public QDBusVirtualObject {
    QTemporaryFile script;
    QString owner;
    std::function<void(bool)> changed;

    QString introspect(const QString &) const override { return {}; }
    bool handleMessage(const QDBusMessage &msg, const QDBusConnection &bus) override {
        if (msg.service()!=owner || msg.interface()!="local.kylin.Workarea" ||
            msg.member()!="Shifted" || msg.signature()!="b") return false;
        if (script.isOpen()) script.remove(); // KWin has read the script.
        changed(msg.arguments().first().toBool());
        bus.send(msg.createReply());
        return true;
    }
public:
    void start(unsigned pid, std::function<void(bool)> callback) {
        auto bus=QDBusConnection::sessionBus();
        owner=bus.interface()->serviceOwner("org.kde.KWin").value();
        if (owner.isEmpty() || !script.open() || !bus.registerVirtualObject("/Workarea",this)) return;
        changed=std::move(callback);
        // Match the exact keyboard process. Use KWin logical coordinates on
        // both windows, including fractional scaling and the Plasma panel.
        const auto source=QString::fromUtf8(R"JS(
let keyboard = null;
let moved = null;
let saved = null;
let destination = 0;
let shifted = null;
function report(value) {
    if (value === shifted) return;
    shifted = value;
    callDBus("%1", "/Workarea", "local.kylin.Workarea", "Shifted", value);
}
function restore() {
    const w = moved;
    moved = null;
    if (w && Math.abs(w.y - destination) < 1 && w.x === saved.x &&
        w.width === saved.width && w.height === saved.height)
        w.frameGeometry = saved;
}
function update() {
    const w = workspace.activeWindow;
    const k = keyboard;
    const screen = k && k.output.geometry;
    const dock = k && Math.abs(k.width - screen.width) < 3 &&
        Math.abs(k.y + k.height - screen.y - screen.height) < 3;
    if (!dock || !w || w.resourceClass !== "wechat" || !w.normalWindow ||
        w.fullScreen || w.output !== k.output || workspace.screens.length !== 1) {
        restore();
        report(false);
        return;
    }
    if (moved !== w) {
        restore();
        saved = {x:w.x, y:w.y, width:w.width, height:w.height};
    }
    destination = Math.min(saved.y, k.y - saved.height);
    moved = w;
    w.frameGeometry = {x:saved.x, y:destination, width:saved.width, height:saved.height};
    report(Math.abs(w.y - destination) < 1);
}
function watch(w) {
    if (w.pid !== %2 || w.resourceClass !== "kylin-virtual-keyboard" || w.width < 300 || w.height < 60) return;
    keyboard = w;
    w.frameGeometryChanged.connect(update);
    update();
}
workspace.windowAdded.connect(watch);
workspace.windowRemoved.connect(function(w) {
    if (w === moved) moved = null;
    if (w === keyboard) {
        keyboard = null;
        update();
    }
});
workspace.windowActivated.connect(update);
workspace.windowList().forEach(watch);
update();
)JS").arg(bus.baseService()).arg(pid).toUtf8();
        if (script.write(source)!=source.size() || !script.flush()) return;
        auto call=[&](QString path, QString iface, QString method, QVariantList args) {
            auto msg=QDBusMessage::createMethodCall("org.kde.KWin",path,iface,method);
            msg.setArguments(args);
            return bus.call(msg,QDBus::Block,1500);
        };
        const QString name="local-kylin-wechat-shift";
        call("/Scripting","org.kde.kwin.Scripting","unloadScript",{name});
        QDBusReply<int> id=call("/Scripting","org.kde.kwin.Scripting","loadScript",
                                {script.fileName(),name});
        if (!id.isValid() || id.value()<0) return;
        call("/Scripting/Script"+QString::number(id.value()),"org.kde.kwin.Script","run",{});
    }
};
