[中文](Advance-zh.md)

- [Appliance Plugin initialization callbacks](#appliance-plugin-initialization-callbacks)
- [Room initialization and Slide options](#room-initialization-and-slide-options)
- [Confirm whiteboard ratio](#confirm-whiteboard-ratio)
- [Inserting multimedia content](#inserting-multimedia-content)
- [Custom App Plugin](#custom-app-plugin)
- [Custom JavaScript Interaction](CustomJS.md)
- [Interface customization](#interface-customization)
  - [Toggle theme](#toggle-theme)
  - [Modify brush color collection](#modify-brush-color-collection)
  - [Toggle the default layout overlay](#toggle-the-default-layout-overlay)
  - [Adjust global appearance](#adjust-global-appearance)
  - [Overlay show hide](#overlay-show-hide)
  - [Customized overlay](#customized-overlay)
  - [Follow ApplePencil preferred behavior](#follow-applepencil-preferred-behavior)
- [Using YYKit](#using-yykit)

## Appliance Plugin initialization callbacks

Assign a `WhiteCommonCallbackDelegate` to `fastRoom.commonDelegate` before calling `joinRoom()`. Fastboard forwards the native `WhiteApplianceInitLoadingChangeEvent` through `onApplianceInitLoadingChange(_:)`. Keep a strong reference to the delegate. Set `commonDelegate` to `nil` to remove it.

```swift
fastRoom.commonDelegate = self
fastRoom.joinRoom()

func onApplianceInitLoadingChange(_ event: WhiteApplianceInitLoadingChangeEvent) {
    DispatchQueue.main.async {
        guard !event.loading, event.phase == "ready" else { return }
        if event.status == "error" {
            // Show an error and let the user reopen the whiteboard.
        } else if event.status == "success" {
            // Dismiss the initialization indicator.
        }
    }
}
```

The room can become connected while the Appliance Plugin is still initializing. Treat `timeout` as an intermediate status. When the main view exhausts its recovery attempts, the event reports `loading=false`, `phase="ready"`, and `status="error"`. With zero recovery attempts, the first initialization still runs and a failure produces the terminal event.

Use `FastRoom.commonDelegate` to keep Fastboard's internal SDK error handling active. When integrating `WhiteSDK` directly, pass your delegate to the SDK initializer. [Swift Example](./Example/Fastboard/ViewController.swift)

## Room initialization and Slide options

Set the per-resource Slide timeout and the room's Action Queue options before creating the `FastRoom`.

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

`actionQueue` accepts `[String: Any]?`. `enabled` controls the queue and `drainTimeoutMs` sets its drain deadline in milliseconds. With the bundled Web SDK 2.16.64, omitting the configuration or passing `nil` uses the enabled default. Set `["enabled": false]` to disable it.

Keep a strong reference to `observer` and implement `WhiteCommonCallbackDelegate.onRoomInitializationProgress` and `WhiteSlideDelegate.onSlideResourceMaxRetries`. Register the delegates before joining to receive early initialization and Slide resource callbacks. If optional preloading has finished with a result still pending delivery, setting `commonDelegate` delivers it through `onPreloadStateChange`. [Swift Example](./Example/Fastboard/ViewController.swift)

## Confirm whiteboard ratio

[How to set the whiteboard scale correctly](ratio.md)

## Inserting multimedia content

A variety of file types can be inserted in the Fastboard. The methods of insertion can be found in `FastRoom`
- Inserting music or video
   
  `func insertMedia(_ src: URL, title: String, completionHandler: ((String)->Void)? = nil)`
- Inserting an image

  `func insertImg(_ src: URL, imageSize: CGSize)`
- Insert dynamic ppt

  `func insertPptx(_ pages: [WhitePptPage],
                           title: String,
                           completionHandler: ((String)->Void)? = nil)`
- Insert static files (including pdf, ppt, doc)

  `func insertStaticDocument(_ pages: [WhitePptPage],
                                     title: String,
                                     completionHandler: ((String)->Void)? = nil)`

## Custom App Plugin

The Custom App plugin extends the whiteboard functionality, and users write js code to implement their own whiteboard plugin.

To operate the Custom App plugin you need to use `WhiteSDK` and `WhiteRoom` objects, both of which can be found in `FastRoom`.

The corresponding property names are `whiteSDK` and `room`.

Custom App plugin details can be found in [Whiteboard-README-CustomApp](https://github.com/netless-io/Whiteboard-iOS/blob/master/README.md#custom-app-plugin)

## Interface customization
All of the following are demonstrated in code in the sample project
### Toggle theme
- Switching preset themes
    - Light `FastRoomThemeManager.shared.apply(FastRoomDefaultTheme.defaultLightTheme)`
    - Dark `FastRoomThemeManager.shared.apply(FastRoomDefaultTheme.defaultDarkTheme)`
    - Auto `FastRoomThemeManager.shared.apply(FastRoomDefaultTheme.defaultAutoTheme)`
- Switching custom themes
    ```Swift
    let white = FastRoomWhiteboardAssets(whiteboardBackgroundColor: .green, containerColor: .yellow)

    let control = FastRoomControlBarAssets(backgroundColor: .blue, borderColor: .gray, effectStyle: .init(style: .regular))

    let panel = FastRoomPanelItemAssets(normalIconColor: .black, selectedIconColor: .systemRed, highlightBgColor: .cyan, subOpsIndicatorColor: .yellow, pageTextLabelColor: .orange)

    let theme = FastRoomThemeAsset(whiteboardAssets: white, controlBarAssets: control, panelItemAssets: panel)

    FastRoomThemeManager.shared.apply(theme)
    ```

### Modify brush color collection
- Modify brush color collection 
  ```Swift
  FastRoomDefaultOperationItem.defaultColors = [.red, .yellow, .blue]
  ```

### Toggle the default layout overlay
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
### Adjust global appearance
- Adjust global appearance
  ```swift
  // Toolbar direction left
  FastRoomView.appearance().operationBarDirection == .left
  // Toolbar direction right
  FastRoomView.appearance().operationBarDirection == .right
  // Toolbar width
  FastRoomControlBar.appearance().itemWidth = 64
  // Toolbar Icons replace
  FastRoomThemeManager.shared.updateIcons(using: **Some Bundle**)
  ```
### Overlay show hide
- Overlay show hide
  ```swift
  // Hide all
  fastRoom.setAllPanel(hide: **isHide**)
  // Specific Hide 
  fastRoom.setPanelItemHide(item: **key**, hide: **isHide**)
  ```
### Customized overlay
- Use your own overlay (not recommended)
  ```swift
  let config = FastRoomConfiguration(appIdentifier: *,
                               roomUUID: *,
                               mToken: *,
                               region: *,
                               userUID: *)
  // Implement a FastOverlay of your own
  let customOverlay = CustomOverlay()
  // Add to FastConfiguration
  config.customOverlay = customOverlay
  // Generate Fastboard
  ```
- Remake overlay Constraints
  ```swift
  // invalid all overlay layout
  public func invalidAllLayout()
  ```

### Follow ApplePencil preferred behavior
- Choose whether followSystemPencilBehavior
```swift
  Fastboard.followSystemPencilBehavior
```

## Using YYKit
This SDK has a dependency on YYModel by default, if you need to change the dependency to YYKit, you can use the following command:

``` ruby
pod 'Fastboard/core-YYKit'
```
