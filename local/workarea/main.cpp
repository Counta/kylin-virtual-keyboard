#include <QApplication>
#include <QDBusConnectionInterface>
#include <QDBusServiceWatcher>
#include <QElapsedTimer>
#include <QFileInfo>
#include <QDir>
#include <QProcess>
#include <QScreen>
#include <QSocketNotifier>
#include <QTimer>
#include <QWidget>
#include <LayerShellQt/Window>
#include <xcb/xcb.h>
#include <xcb/shape.h>
#include <cmath>
#include <memory>

using Layer = LayerShellQt::Window;
constexpr auto service = "org.fcitx.Fcitx5.VirtualKeyboard";

// The session listener has no display connection or periodic timer.
static int listenForKeyboard(int argc, char **argv) {
    QCoreApplication app(argc,argv);
    const auto bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) return 1;
    QDBusServiceWatcher watch(service,bus,QDBusServiceWatcher::WatchForOwnerChange);
    QProcess child;
    child.setProcessChannelMode(QProcess::ForwardedChannels);
    unsigned owner = 0;
    auto reconcile = [&] {
        unsigned pid = bus.interface()->servicePid(service).value();
        const auto exe=QFileInfo(QString("/proc/%1/exe").arg(pid)).symLinkTarget();
        if (exe != "/usr/bin/kylin-virtual-keyboard" &&
            exe != QDir::homePath() + "/.local/libexec/kylin-compact/kylin-virtual-keyboard")
            pid = 0;
        if (pid == owner) return;
        owner = 0;
        if (child.state() != QProcess::NotRunning) {
            child.terminate();
            if (!child.waitForFinished(800)) { child.kill(); child.waitForFinished(800); }
        }
        if (pid) {
            owner = pid;
            child.start(app.applicationFilePath(), {QString::number(pid)});
        }
    };
    QObject::connect(&watch,&QDBusServiceWatcher::serviceOwnerChanged,&app,reconcile);
    QObject::connect(&child,&QProcess::finished,&app,[&] {
        if (owner) app.exit(1); // systemd restarts and rechecks the current owner
    });
    QObject::connect(&child,&QProcess::errorOccurred,&app,[](auto err) {
        if (err == QProcess::FailedToStart) QCoreApplication::exit(1);
    });
    QTimer::singleShot(0,&app,reconcile);
    return app.exec();
}

template<class T> auto reply(T *p) { return std::unique_ptr<T,decltype(&free)>(p,free); }

class Dock {
    xcb_connection_t *x;
    xcb_window_t root, view = XCB_NONE;
    xcb_atom_t pidAtom, work, clients, strut, opacity, title, types, dockType;
    unsigned pid;
    QTimer settle, spacerCheck;
    QSocketNotifier events;
    std::unique_ptr<QWidget> surface;
    QSize lastSize;
    int reserved = 0;
    bool reset = false;

    // A resize can cause an input client to request hide on shrink, then
    // show on restore. Count only short pairs of both transitions. The
    // keyboard already merges requests for 300 ms, and sync settles for 75.
    static constexpr int feedbackMs = 950;
    QElapsedTimer zoneAge, releasedAge;
    int shortCycles = 0;
    bool overlay = false;

    void leaveDock(bool unmapped) {
        if (unmapped && reserved > 0 && zoneAge.isValid() &&
            zoneAge.elapsed() <= feedbackMs) {
            releasedAge.start();
        } else {
            releasedAge.invalidate();
            shortCycles = 0;
        }
        overlay = false;
        clear();
    }
    void enterDock() {
        if (releasedAge.isValid() && releasedAge.elapsed() <= feedbackMs)
            ++shortCycles;
        else
            shortCycles = 0;
        releasedAge.invalidate();
        // Break the feedback path for this presentation only. Never ignore
        // a real hide request or keep a zone after the keyboard disappears.
        overlay = shortCycles >= 2;
    }

    xcb_atom_t atom(const QByteArray &name) {
        auto a = reply(xcb_intern_atom_reply(x,xcb_intern_atom(x,0,name.size(),name.data()),nullptr));
        return a ? a->atom : 0;
    }
    auto cardinals(xcb_window_t id, xcb_atom_t key, int count) {
        return reply(xcb_get_property_reply(x,xcb_get_property(x,0,id,key,XCB_ATOM_CARDINAL,0,count),nullptr));
    }
    bool ours(xcb_window_t id) {
        auto p = cardinals(id,pidAtom,1);
        return p && p->format == 32 && p->value_len == 1 &&
               *static_cast<uint32_t*>(xcb_get_property_value(p.get())) == pid;
    }
    // The stock Qt spacer is created with an opaque visual. KWin can move it
    // over the editor. Never change the override-redirect input surface.
    bool initialSpacer(xcb_window_t id) {
        // Before the first show there is no strut yet. Match the empty legacy
        // title and the initial Dock type, not menus or dialogs.
        auto get=[&](xcb_atom_t key) {
            return reply(xcb_get_property_reply(x,xcb_get_property(
                x,0,id,key,XCB_GET_PROPERTY_TYPE_ANY,0,64),nullptr));
        };
        auto name=get(title), legacy=get(XCB_ATOM_WM_NAME), type=get(types);
        if (!name || name->format!=8 || !legacy || legacy->format!=8 ||
            legacy->value_len || !type || type->format!=32 || type->value_len!=1)
            return false;
        auto values=static_cast<xcb_atom_t*>(xcb_get_property_value(type.get()));
        return values[0]==dockType && QByteArrayView(
            static_cast<const char*>(xcb_get_property_value(name.get())),name->value_len)
            == "kylin-virtual-keyboard";
    }
    void hideSpacer(xcb_window_t id, bool beforeMap=false) {
        if (id==view || !ours(id)) return;
        auto a=reply(xcb_get_window_attributes_reply(x,xcb_get_window_attributes(x,id),nullptr));
        if (!a || a->override_redirect || a->_class!=XCB_WINDOW_CLASS_INPUT_OUTPUT) return;
        auto p=cardinals(id,strut,12);
        bool hasStrut=p && p->format==32 && p->value_len==12;
        if (!hasStrut && !(beforeMap && a->map_state==XCB_MAP_STATE_UNMAPPED &&
                          initialSpacer(id))) return;
        // Opacity also suppresses compositing effects on an empty bounding shape.
        const uint32_t zero=0;
        auto alpha=cardinals(id,opacity,1);
        if (!alpha || alpha->format!=32 || alpha->value_len!=1 ||
            *static_cast<uint32_t*>(xcb_get_property_value(alpha.get()))!=0)
            xcb_change_property(x,XCB_PROP_MODE_REPLACE,id,opacity,XCB_ATOM_CARDINAL,32,1,&zero);
        for (auto kind : {XCB_SHAPE_SK_INPUT,XCB_SHAPE_SK_BOUNDING}) {
            auto r=reply(xcb_shape_get_rectangles_reply(x,
                xcb_shape_get_rectangles(x,id,kind),nullptr));
            if (r && r->rectangles_len)
                xcb_shape_rectangles(x,XCB_SHAPE_SO_SET,kind,
                    XCB_CLIP_ORDERING_UNSORTED,id,0,0,0,nullptr);
        }
        xcb_flush(x);
    }
    void hideMappedSpacers() {
        auto list = reply(xcb_get_property_reply(x,xcb_get_property(
            x,0,root,clients,XCB_ATOM_WINDOW,0,4096),nullptr));
        if (!list || list->format!=32) return;
        auto ids=static_cast<xcb_window_t*>(xcb_get_property_value(list.get()));
        for (unsigned i=0;i<list->value_len;++i) hideSpacer(ids[i]);
    }
    void clear() {
        surface.reset();
        reserved = 0;
        zoneAge.invalidate();
    }
    void scheduleReset() {
        view = XCB_NONE;
        releasedAge.invalidate();
        shortCycles = 0;
        overlay = false;
        clear();
        reset = true;
        settle.start(260); // let KWin publish the new unreserved desktop after rotation
    }
    void sync() {
        reset = false;
        const auto screens = QGuiApplication::screens();
        if (screens.size()!=1) { clear(); return; }
        auto screen = screens.first();
        auto g = reply(xcb_get_geometry_reply(x,xcb_get_geometry(x,root),nullptr));
        if (!g) { clear(); return; }
        QSize size(g->width,g->height);
        if (lastSize.isValid() && lastSize!=size) {
            lastSize=size; scheduleReset(); return;
        }
        lastSize=size;
        // QScreen::devicePixelRatio() rounds 1.90 to 2 on this compositor.
        // XWayland coordinates are physical, layer-shell zones are logical.
        const double scale=double(size.height())/screen->size().height();
        if (std::abs(screen->size().width()*scale-size.width())>5) {
            clear(); return;
        }
        auto tree=reply(xcb_query_tree_reply(x,xcb_query_tree(x,root),nullptr));
        auto previous=view;
        view=XCB_NONE;
        bool previousMapped=false;
        int top=0;
        if (tree) {
            auto ids=xcb_query_tree_children(tree.get());
            for (int i=xcb_query_tree_children_length(tree.get())-1;i>=0;--i) {
                auto id=ids[i];
                if (!ours(id)) continue;
                auto a=reply(xcb_get_window_attributes_reply(x,xcb_get_window_attributes(x,id),nullptr));
                if (a && !a->override_redirect) { hideSpacer(id,true); continue; }
                if (!a || a->map_state!=XCB_MAP_STATE_VIEWABLE) continue;
                if (id==previous) previousMapped=true;
                auto r=reply(xcb_get_geometry_reply(x,xcb_get_geometry(x,id),nullptr));
                if (!r || std::abs(r->x)>4 || std::abs(r->width-size.width())>4 ||
                    std::abs(r->y+r->height-size.height())>4 || r->height<80 || r->y<80) continue;
                view=id; top=r->y;
            }
        }
        if (!view) {
            // Switching to floating mode keeps the view mapped.
            if (previous) leaveDock(tree && !previousMapped);
            return;
        }
        if (!previous) enterDock();
        if (previous!=view) spacerCheck.start(420); // Kylin maps its spacer after 200 ms
        hideMappedSpacers();
        if (overlay) return;
        auto p=cardinals(root,work,4);
        if (!p || p->format!=32 || p->value_len!=4) { clear(); return; }
        auto data=static_cast<uint32_t*>(xcb_get_property_value(p.get()));
        int bottom=int(data[1])+int(data[3]);
        if (bottom<=0 || bottom>size.height()+4) { clear(); return; }
        // Work area already excludes Plasma's panel and our existing layer.
        int delta=bottom-top;
        if (surface && std::abs(delta)<=2) return;
        int zone=std::min(int(std::ceil((size.height()-top)/scale)),
                          reserved+int(std::ceil(delta/scale)));
        if (zone==reserved) return;
        if (zone<=0 || zone>=screen->size().height()) { clear(); return; }
        if (!surface) {
            surface=std::make_unique<QWidget>(nullptr,Qt::FramelessWindowHint |
                Qt::WindowDoesNotAcceptFocus | Qt::WindowTransparentForInput);
            surface->setAttribute(Qt::WA_TranslucentBackground);
            surface->resize(8,2);
            surface->winId();
            auto l=Layer::get(surface->windowHandle());
            l->setScope("kylin-workarea");
            l->setAnchors(Layer::Anchors(Layer::AnchorBottom)|Layer::AnchorLeft|Layer::AnchorRight);
            l->setLayer(Layer::LayerTop);
            l->setKeyboardInteractivity(Layer::KeyboardInteractivityNone);
        }
        if (!reserved) zoneAge.start();
        reserved=zone;
        Layer::get(surface->windowHandle())->setExclusiveZone(zone);
        surface->show();
        surface->update();
    }
    void drain() {
        while (auto e=xcb_poll_for_event(x)) {
            bool update=false;
            switch (e->response_type & 127) {
            case XCB_MAP_NOTIFY: {
                auto m=reinterpret_cast<xcb_map_notify_event_t*>(e);
                update=m->override_redirect && ours(m->window);
                break;
            }
            case XCB_CONFIGURE_NOTIFY: {
                auto c=reinterpret_cast<xcb_configure_notify_event_t*>(e);
                if (c->window==root) scheduleReset();
                else update=c->window==view || (c->override_redirect && ours(c->window));
                break;
            }
            case XCB_UNMAP_NOTIFY:
                update=reinterpret_cast<xcb_unmap_notify_event_t*>(e)->window==view;
                break;
            case XCB_DESTROY_NOTIFY:
                update=reinterpret_cast<xcb_destroy_notify_event_t*>(e)->window==view;
                break;
            case XCB_PROPERTY_NOTIFY:
                if (surface) {
                    auto key=reinterpret_cast<xcb_property_notify_event_t*>(e)->atom;
                    if (key==clients) hideMappedSpacers();
                    update=key==work || key==clients;
                }
                break;
            }
            free(e);
            if (update && !reset) settle.start(75);
        }
        if (xcb_connection_has_error(x)) QCoreApplication::exit(1);
    }
public:
    Dock(xcb_connection_t *conn, unsigned keyboard):
        x(conn),root(xcb_setup_roots_iterator(xcb_get_setup(x)).data->root),
        pidAtom(atom("_NET_WM_PID")),work(atom("_NET_WORKAREA")),
        clients(atom("_NET_CLIENT_LIST")),strut(atom("_NET_WM_STRUT_PARTIAL")),
        opacity(atom("_NET_WM_WINDOW_OPACITY")),title(atom("_NET_WM_NAME")),
        types(atom("_NET_WM_WINDOW_TYPE")),dockType(atom("_NET_WM_WINDOW_TYPE_DOCK")),
        pid(keyboard),
        events(xcb_get_file_descriptor(x),QSocketNotifier::Read) {
        uint32_t mask=XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY|XCB_EVENT_MASK_STRUCTURE_NOTIFY|XCB_EVENT_MASK_PROPERTY_CHANGE;
        xcb_change_window_attributes(x,root,XCB_CW_EVENT_MASK,&mask);
        xcb_flush(x);
        settle.setSingleShot(true);
        spacerCheck.setSingleShot(true);
        QObject::connect(&spacerCheck,&QTimer::timeout,[this]{if(view) hideMappedSpacers(); drain();});
        QObject::connect(&events,&QSocketNotifier::activated,[this]{drain();});
        QObject::connect(&settle,&QTimer::timeout,[this]{sync();drain();});
        auto monitor=[this](QScreen *s){
            QObject::connect(s,&QScreen::geometryChanged,&settle,[this]{scheduleReset();});
            scheduleReset();
        };
        for (auto s:QGuiApplication::screens()) monitor(s);
        QObject::connect(qApp,&QGuiApplication::screenAdded,&settle,monitor);
        QObject::connect(qApp,&QGuiApplication::screenRemoved,&settle,[this]{scheduleReset();});
    }
};

int main(int argc,char **argv) {
    if (argc==1) return listenForKeyboard(argc,argv);
    qputenv("QT_QPA_PLATFORM","wayland");
    QApplication app(argc,argv);
    app.setQuitOnLastWindowClosed(false);
    auto x=std::unique_ptr<xcb_connection_t,decltype(&xcb_disconnect)>(xcb_connect(nullptr,nullptr),xcb_disconnect);
    if (xcb_connection_has_error(x.get())) return 1;
    Dock dock(x.get(),QByteArray(argv[1]).toUInt());
    return app.exec();
}
