# ChangeLog

## [1.4.8] - 2026-12-03
- 更新 Whiteboard iOS 至 2.16.153。
- 在 Swift Example 展示上传队列积压时暂停输入和恢复输入。

## [1.4.7] - 2026-12-02
- 更新 Whiteboard iOS 依赖到 2.16.152。
- 新增 EU 法兰克福区域，保留旧伦敦区域的枚举值和映射。
- 补齐房间初始化和预加载回调，添加教具白板与标准白板示例。
- 修复 iOS 12 进入示例房间时的黑屏，以及重建房间后的工具栏绑定。

## [1.4.6] - 2026-09-28
- 更新 `Whiteboard` 依赖到正式版 2.16.145，对齐 CocoaPods 与 Swift Package Manager。
- 新增 Presentation 静态课件、App 聚焦及结构化文档分页 API；原静态文档 API 继续使用 DocsViewer。
- 修复入房取消、重复入房、晚到回调、Pencil 生命周期、工具栏释放和多房间形状工具共享问题。
- 使用公开 SDK API 管理 Pencil，补齐 SPM 图标资源加载。
- 迁移提示：最低支持 iOS 12；媒体与课件插入回调的 App ID 为 `String?`，需处理创建失败或取消时的 nil；UI 与房间操作须在主线程调用。

## [1.4.5] - 2026-03-24
- 修复 `FastProxy` 代理对象被提前释放的时候，可能引发的 crash
## [1.4.4] - 2026-01-08
- 更新 `Whiteboard` 依赖到 2.16.129
- `FastRoomConfiguration` 新增 `enableHttpScheme` 参数，用于使用 `WKWebview.loadHTMLString:baseURL:` 加载本地资源。
## [1.4.3] - 2025-06-23
- 修改 `FastRoomOverlay` 的部分实现为可重写。
## [1.4.2] - 2024-02-12
- 修复仅使用 ApplePencil 涂鸦功能在某些高版本 iOS 中不生效的问题。
## [1.4.1] - 2024-02-12
- 消除 cocoapods 'duplicate UUIDs' warnings 
## [1.4.0] - 2023-12-07
- 更新 `Whiteboard` 依赖到 2.16.81，不再区分 `YYModel` 和 `YYKit`, 之前使用 `pod 'Fastboard/core-YYKit'` 的用户可以切换成 `pod 'Fastboard'` 
## [1.3.0] - 2023-07-08
- 移除 fpa 功能
## [1.2.2] - 2023-02-09
### 修复
- 修复 iOS 14 以下用户 `drawOnlyApplePencil`可能造成的 crash
- 修复 `Shape` 教具初始化样式不正确  
## [1.2.0] - 2022-11-23
### 变更
- 默认开启用户光标
### 新增
- 新增 `UserPayload` 类，可以在初始化 `FastRoomConfiguration` 时传入，用于在光标中显示的用户信息。
## [1.1.2] - 2022-09-21
### 修复
- iOS 13 以前设置教具背景色显示错误
## [1.1.1] - 2022-09-19
### 新增
- `FastRoomControlBarAssets` 新增 `open` 属性 `backgroundColor` 、 `borderColor` 和 `effectStyle`
## [1.1.0] - 2022-09-05
### 新增
- `FastRoomPanelItemAsset` 新增 `selectedBackgroundCornerradius` 和 `selectedBackgroundEdgeinset` 参数。 对应选中状态的背景圆角和背景内边距。从 1.1.0 以下的用户迁移来可以设置该值为 0 和 UIEdgeInsetsZero
## [1.0.9] - 2022-08-18
### 升级
- `Whiteboard`升级到2.16.36
### 优化
- `RegularFastRoomOverlay` 增加属性暴露，便于修改样式
## [1.0.8] - 2022-08-01
### 升级
- `Whiteboard`升级到2.16.30
### 优化
- 修改橡皮擦默认擦除行为，现在默认不能擦除图片
- 加入房间时如果是 `writable` 为 false 状态，并且之后设置为 `writable` 为 true 。现在会正确设置色盘颜色
## [1.0.7] - 2022-06-09
### 升级
- `Whiteboard`升级到2.16.24
### 新增
- 新增插入projector pptx的方法 
## [1.0.6] - 2022-05-17
内部接口重命名
### 升级
- `Whiteboard`升级到2.16.21
## [1.0.5] - 2022-04-24
## 新增
- 支持YYKit，详情见Advance
### 升级
- `Whiteboard`升级到2.16.19
## [1.0.4] - 2022-04-21
### 新增
- 支持自定义App注册和插入，详见README
### 升级
- `Whiteboard`升级到2.16.18
### 修复
- 修复`FastRoomControlBar`的`forceHide`
## [1.0.3] - 2022-03-21
### 变更
- `Fastboard`改名为`FastRoom`
- `Fastboard`增加`createFastRoom:`方法
## [1.0.2] - 2022-03-18
### 升级
- 升级`Whiteboard-iOS`到2.16.7
### 新增
- 新增OC插入多媒体示例
### 优化
- 优化`ControlBar`forceHide行为
## [1.0.0-beta.10] - 2022-02-28
### 新增
- 多种文档的插入Api。支持ppt/pptx/doc/docx/pdf/mp4/mp4/jpg/png等常见格式
- FPA加速，打开后可以在网络情况较差的情况提升应用稳定性。需要iOS13以上
## [1.0.0-beta.5]
- 更新`Whiteboad`版本到2.15.25
### 新增
- 弱网重连时增加Loading
### 优化
- 更新拦截Pencil行为，保留系统WKWebView代理行为
- 修改翻页显示和点击错误
- ControlBar使用Frame实现，不再使用UIStackView
### 修复
- 主题功能一些错误
## [1.0.0-beta.2]
### 新增
- 使用默认Overlay既可支持ApplePencil系统行为


## [1.0.0-beta.1]
### 修复
- 修复翻页错误
- 修复颜色可以多选的错误
## [0.3.4] - 2022-01-14
### 新增
- 主动隐藏SubPanel方法, Fastboard.dismissAllSubPanels
### 优化
- 优化默认SubPanel动画
## [0.3.2] - 2022-01-13
### 新增
- 支持自定义布局
- Fastboard增加setWritable方法
- 增加overlaySetup回调，可以在这里局部修改样式
- 增加SubPanel的默认动画
### 优化
- hook变为由oc的load实现，不再手动调用
- 修复主题的一些错误
- 优化了Whiteboard主题的更改，不再需要weaktable
## [0.2.0] - 2022-01-12
### 新增
- 增加对OC的支持，包括主题/工具操作/自定义面板
- FastboardView被拆解为FastboardView + FastOverlay
- 创建Fastboard参数由方法参数列表修改为FastConfiguration对象
- FastboardSDK重命名为FastboardManager
