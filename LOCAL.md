# 麒麟键盘开发入口

本地 main 从 openKylin 4.20.1.0-1 的浅克隆快照 c3f384f 开始。upstream-4.20.1.0 标记原版，local-baseline 标记迁入时的本机版本。用 git diff upstream-4.20.1.0 -- qml src 查看定制内容。

## 修改位置

- qml/VirtualKeyboard.qml 负责按键分发、候选反馈与未提交编码。优先采用 Fcitx 预编辑，缺失时依据虚拟按键和候选反馈补显。候选为空有可能是无效编码，混用实体键盘、分段提交仍可能不同步。
- qml/CandidateList.qml、ToolbarAndCandidateArea.qml 和 DragBar.qml 负责候选、顶栏和拖动。src/virtualkeyboard/virtualkeyboardmodel.cpp 复用候选模型。
- src/geometrymanager/ 和 src/virtualkeyboard/ 管理尺寸与窗口。保留原按键尺寸，顶部编码不应改变避让高度。
- local/workarea/ 包含 Wayland 避让辅助程序和用户服务。local/launcher/ 保存本机自启项和 xcb 启动脚本，当前仅对定制版使用 Qt Quick 软件渲染。

## 微软双拼纠错（试用）

使用 Rime 微软双拼时，在没有输入时点击顶栏右侧的 A✓ 图标切换纠错。蓝色高亮表示开启，普通图标表示关闭。默认关闭。键盘只保存开关 `correction/mspy`，不保存输入。开启后在后台读取 Fcitx5 数据目录下雾凇拼音的 `rime/cn_dicts/base.dict.yaml`，只索引词频不低于 50000 的二至四字常用词。缺少该词表或 `rime/build/double_pinyin_mspy.schema.yaml` 时不显示开关。Fcitx 只告知键盘当前输入法为 Rime，切换到其他 Rime 方案时请手动关闭。

例如误打 `nihj`，可点顶栏右侧的「改为 你好 / nihk」。Dock 优先用顶栏右侧空白，空间不足时才缩短候选栏。点选后键盘发 Esc 取消当前组合，再输入建议的双拼码，仍需按空格或点候选上屏。忽略提示时原有候选和空格行为不变。只尝试一次邻键替换、相邻换序或去除重复键。整串命中常用词、没有候选反馈、光标不在末尾或收到的预编辑与本机编码不符时不提示。缺少预编辑时依赖虚拟键盘本地推算，混用实体键盘可能不同步。

运行 `./local/test-correction.sh` 用模拟词表、Qt Quick Test 和独立 D-Bus 检查两种布局、点选纠错、退格和候选。该测试不连接桌面输入法。

## 构建与运行

从仓库根目录运行 ./local/build.sh，产物为 build/kylin-virtual-keyboard 和 build/kylin-workarea。脚本在 build 下生成独立源码副本，避免改写已纳入 Git 的翻译文件。只构建，不安装或重启。构建依赖见上游 README.md，辅助程序还使用 Qt6Widgets、Qt6DBus、xcb、xcb-shape 和 LayerShellQtInterface。

本机自启项 ~/.config/autostart/kylin-virtual-keyboard.desktop 通过 ~/.local/bin/kylin-virtual-keyboard-xwayland 启动 ~/.local/libexec/kylin-compact/kylin-virtual-keyboard。用户服务 kylin-workarea.service 执行 ~/.local/libexec/kylin-workarea。保留 /usr/bin 下的原版。键盘为单实例，测试副本应使用隔离的 D-Bus 会话。

## 回归检查

本机横屏 2400×1600，桌面缩放 190%，键盘比例 80。迁入时浮动 1727×557，Dock 2400×557，停靠时工作区高度 1043。检查占位窗透明、收起恢复和旋转后的避让。微软双拼模拟输入 nihk，退格后应显示 nih，Esc 清空。用大候选列表复查连续按键和选词。尚需实测手指连打和竖屏体验。

在 KDE Wayland 会话中，定制键盘只由 kylin-workarea 根据键盘窗口的位置预留工作区。不要再映射 X11 占位窗，即使它完全透明，KWin 也可能把 XWayland 输入框的焦点转给它，导致键盘反复弹收。原版键盘仍由辅助程序兼容处理。

构建后运行 ./local/test-dock-focus.sh。脚本使用独立 D-Bus、虚拟 KWin、XWayland、xmessage 和 xprop，检查连续两次展开和收起时焦点是否保持、工作区是否缩小并恢复。测试不连接桌面输入法。另在微信输入框复查触屏唤起和手动收起。

微信在本机最大化后，改变窗口高度会让 Wayland 文本输入停用，Fcitx 随即要求收起键盘。local/workarea/wechatshift.h 通过当前会话的 KWin 脚本，在单屏微信活动时保持窗口尺寸并上移到 Dock 上沿，跳过全局工作区缩小。顶部会暂时移出屏幕。收起、切到浮动或激活其他窗口时恢复位置。脚本按键盘进程和窗口类匹配，不读取标题或输入。其他应用仍使用原有避让。更新或回退辅助程序时先收起键盘，若回退到不加载脚本的版本，请用 busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s local-kylin-wechat-shift 卸载会话脚本。

./local/test-dock-focus.sh 和 ./local/test-dock-focus.sh portrait 还会用名为 wechat 的独立 Wayland 编辑器检查窗口高度、焦点、底边位置和收起后恢复。
