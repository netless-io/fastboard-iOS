
- [入房埋点与动态 PPT 配置](#入房埋点与动态-ppt-配置)
- [确认白板比例](#确认白板比例)
- [插入多媒体内容](#插入多媒体内容)
- [自定义App插件](#自定义app插件)
- [自定义JS交互](CustomJS-zh.md)
- [界面自定义](#界面自定义)
  - [切换主题](#切换主题)
  - [修改画笔颜色集合](#修改画笔颜色集合)
  - [切换默认布局工具栏](#切换默认布局工具栏)
  - [调整全局外观](#调整全局外观)
  - [工具栏显示隐藏](#工具栏显示隐藏)
  - [自定义工具栏](#自定义工具栏)
  - [跟随Pencil行为](#跟随pencil行为)
- [使用YYKit](#使用yykit)
- [教具初始化回调](#教具初始化回调)

## 教具初始化回调

复用 Whiteboard iOS 的 `WhiteCommonCallbackDelegate` 和 `WhiteApplianceInitLoadingChangeEvent`。Fastboard 已有 `commonDelegate` 代理入口，会保留内部处理并转发底层回调，无需新增 Fastboard 专用事件。底层 Whiteboard 版本必须包含 `onApplianceInitLoadingChange`。

```swift
// 在持有 FastRoom 的 UIViewController 中实现 WhiteCommonCallbackDelegate。
// 创建 FastRoom 后、joinRoom() 前：
fastRoom.commonDelegate = self
fastRoom.joinRoom()

func onApplianceInitLoadingChange(_ event: WhiteApplianceInitLoadingChangeEvent) {
    DispatchQueue.main.async { [weak self] in
        guard let self = self, !event.loading, event.phase == "ready" else { return }
        if event.status == "error" {
            // 显示初始化失败，提供业务侧重新打开白板入口。
        } else if event.status == "success" {
            // 初始化完成，收起业务初始化提示。
        }
    }
}
```

代理弱引用业务 delegate，业务需持有它（如上例由页面控制器自身实现）。`commonDelegate = nil` 移除观察者。不要直接替换 `whiteSDK` 的 common callback delegate，否则会绕过 Fastboard 内部处理。

同一个 `sdkSetupFail` 会同时到达 Fastboard 内部处理与业务 delegate：内部失败状态、待完成入房回调和 FastRoomDelegate 错误通知继续执行。教具初始化的 `status="error"` 由业务处理提示和重新打开入口，本次未新增自动重入房。

网络 `connected` 与教具初始化完成是两个事件。`timeout` 是过程状态；主 View 自动恢复耗尽后才发 `loading=false, phase="ready", status="error"`。重试次数配置为 0 时，首次初始化失败后发该错误，仍会先等待首次初始化。事件没有 viewId、错误码或次数。直接使用 WhiteSDK 时，向其初始化方法传入同一协议的 delegate 即可。

## 入房埋点与动态 PPT 配置

创建 `FastRoom` 之前，可以通过 `whiteSdkConfiguration.whiteSlideAppParams` 配置单次 Slide 资源超时，以及通过 `whiteRoomConfig.actionQueue` 配置本次入房的操作队列。

```swift
let slide = config.whiteSdkConfiguration.whiteSlideAppParams ?? WhiteSlideAppParams()
slide.resourceTimeout = 45_000
config.whiteSdkConfiguration.whiteSlideAppParams = slide
config.whiteRoomConfig.actionQueue = [
    "enabled": true,
    "drainTimeoutMs": 5_000
]

let fastRoom = Fastboard.createFastRoom(withFastRoomConfig: config)
fastRoom.commonDelegate = observer
fastRoom.setSlideDelegate(observer)
fastRoom.joinRoom()
```

`actionQueue` 的类型为 `[String: Any]?`。`enabled` 控制是否启用队列，`drainTimeoutMs` 是以毫秒为单位的队列排空等待上限。使用内嵌 Web SDK 2.16.64 时，省略配置或传 `nil` 会使用默认启用的队列。传入 `["enabled": false]` 可关闭队列。

宿主持有 `observer`，并实现 `WhiteCommonCallbackDelegate.onRoomInitializationProgress` 和 `WhiteSlideDelegate.onSlideResourceMaxRetries`。入房前注册委托可接收到早期初始化事件和课件资源通知。可选预加载若已完成，后续设置的 `commonDelegate` 可通过 `onPreloadStateChange` 收到仍待投递的结果。 [Swift Example](./Example/Fastboard/ViewController.swift)

## 确认白板比例

[如何正确设置白板比例](ratio-zh.md)

## 插入多媒体内容

在实时白板中可以插入多种文件类型。插入的方法可以`FastRoom`中找到
- 插入音乐或视频
   
  `func insertMedia(_ src: URL, title: String, completionHandler: ((String)->Void)? = nil)`
- 插入图片

  `func insertImg(_ src: URL, imageSize: CGSize)`
- 插入动态ppt

  `func insertPptx(_ pages: [WhitePptPage],
                           title: String,
                           completionHandler: ((String)->Void)? = nil)`
- 插入静态文件(包括 pdf, ppt, doc)

  `func insertStaticDocument(_ pages: [WhitePptPage],
                                     title: String,
                                     completionHandler: ((String)->Void)? = nil)`

## 自定义App插件

自定义App插件可以扩展白板功能，用户通过编写js代码来实现自己的白板插件。

操作自定义App插件需要用到`WhiteSDK`和`WhiteRoom`对象，这两个对象均可以在`FastRoom`中找到。

对应的属性名为`whiteSDK`和`room`

自定义App插件详情见[Whiteboard-README-CustomApp](https://github.com/netless-io/Whiteboard-iOS/blob/master/README-zh.md#自定义App插件)

## 界面自定义

以下的所有的内容在示例工程中均有代码演示

### 切换主题
- 切换预置主题
    - 白色 `FastRoomThemeManager.shared.apply(FastRoomDefaultTheme.defaultLightTheme)`
    - 黑色 `FastRoomThemeManager.shared.apply(FastRoomDefaultTheme.defaultDarkTheme)`
    - 自动 `FastRoomThemeManager.shared.apply(FastRoomDefaultTheme.defaultAutoTheme)`
- 切换自定义主题
    ```Swift
    let white = FastRoomWhiteboardAssets(whiteboardBackgroundColor: .green, containerColor: .yellow)

    let control = FastRoomControlBarAssets(backgroundColor: .blue, borderColor: .gray, effectStyle: .init(style: .regular))

    let panel = FastRoomPanelItemAssets(normalIconColor: .black, selectedIconColor: .systemRed, highlightBgColor: .cyan, subOpsIndicatorColor: .yellow, pageTextLabelColor: .orange)

    let theme = FastRoomThemeAsset(whiteboardAssets: white, controlBarAssets: control, panelItemAssets: panel)

    FastRoomThemeManager.shared.apply(theme)
    ```

### 修改画笔颜色集合
- 切换预置画笔颜色 
  ```Swift
  FastRoomDefaultOperationItem.defaultColors = [.red, .yellow, .blue]
  ```

### 切换默认布局工具栏
- iPhone
    ```swift
    CompactFastRoomOverlay.defaultCompactAppliance = [
                    .AppliancePencil,
                    .ApplianceSelector,
                    .ApplianceEraser]
    ```
 - iPad
     ```swift
     var items: [FastRoomOperationItem] = []
     let shape = SubOpsItem(subOps: RegularFastRoomOverlay.shapeItems)
     items.append(shape)
     items.append(FastRoomDefaultOperationItem.selectableApplianceItem(.AppliancePencil, shape: nil))
     items.append(FastRoomDefaultOperationItem.clean())

     let panel = FastRoomPanel(items: items)

     RegularFastRoomOverlay.customOptionPanel = {
       return panel
     }
     ```       
### 调整全局外观
- 调整全局外观
  ```swift
  // 工具栏方向左边
  FastRoomView.appearance().operationBarDirection == .left
  // 工具栏方向右边
  FastRoomView.appearance().operationBarDirection == .right
  // 工具栏宽度
  FastRoomControlBar.appearance().itemWidth = 64
  // Icon替换
  FastRoomThemeManager.shared.updateIcons(using: **Some Bundle**)
  ```
### 工具栏显示隐藏
- 工具栏显示隐藏
  ```swift
  // 全部隐藏 
  fastRoom.setAllPanel(hide: **isHide**)
  // 特定隐藏
  fastRoom.setPanelItemHide(item: **key**, hide: **isHide**)
  ```
### 自定义工具栏
- 使用自己的工具栏（不推荐)
  ```swift
  let config = FastRoomConfiguration(appIdentifier: *,
                               roomUUID: *,
                               mToken: *,
                               region: *,
                               userUID: *)
  // 实现自己的一个FastRoomOverlay
  let customOverlay = CustomOverlay()
  // 添加到FastConfiguration中
  config.customOverlay = customOverlay
  // 生成Fastboard
  ```
- 自定义工具栏约束
  ```swift
  // 使默认布局失效
  public func invalidAllLayout()
  ```

### 跟随Pencil行为
- 选择Pencil行为
  ```swift
  Fastboard.followSystemPencilBehavior
  ```

## 使用YYKit
本SDK默认有依赖YYModel, 如果需要更改依赖为YYKit，可以使用如下命令:

``` ruby
pod 'Fastboard/core-YYKit'
```
