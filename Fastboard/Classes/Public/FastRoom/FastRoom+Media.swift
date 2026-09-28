//
//  FastRoom+Media.swift
//  Fastboard
//
//  Created by xuyunshi on 2022/2/22.
//

import Whiteboard

extension FastRoom {
    /// Returns the committed App ID, not an App-render-ready signal.
    @objc public func addApp(_ param: WhiteAppParam, completionHandler: ((String?) -> Void)? = nil) {
        precondition(Thread.isMainThread, "FastRoom must be used on the main thread")
        guard let room = room, lifecycle.state == .joined else {
            completionHandler?(nil); return
        }
        let generation = lifecycle.generation
        room.addApp(param) { [weak self] appId in
            guard let self = self, self.room === room, self.lifecycle.generation == generation else {
                completionHandler?(nil); return
            }
            completionHandler?(appId)
        }
    }
    /// Insert MP3 or MP4
    /// - Parameters:
    ///   - src: media source
    ///   - title: media title
    ///   - completionHandler: Committed App ID, or nil on creation/focus failure or cancellation.
    @objc
    public func insertMedia(_ src: URL, title: String, completionHandler: ((String?)->Void)? = nil) {
        let appParam = WhiteAppParam.createMediaPlayerApp(src.absoluteString, title: title)
        addApp(appParam, completionHandler: completionHandler)
    }
    
    /// Insert image in current viewer's center
    /// - Parameters:
    ///   - src: image source
    ///   - imageSize: image size
    @objc
    public func insertImg(_ src: URL, imageSize: CGSize) {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in
                self?.insertImg(src, imageSize: imageSize)
            }
            return
        }
        guard let room = room, lifecycle.state == .joined else { return }
        let info = WhiteImageInformation(size: imageSize)
        if let x = room.state.cameraState?.centerX,
           let y = room.state.cameraState?.centerY {
            info.centerX = CGFloat(x.floatValue)
            info.centerY = CGFloat(y.floatValue)
        }
        room.insertImage(info, src: src.absoluteString)
    }
    
    /// Insert pptx
    /// - Parameters:
    ///   - pages: pptx files. source, preview, and itemSize
    ///   - title: pptx's title
    ///   - completionHandler: Committed App ID, or nil on creation/focus failure or cancellation.
    @objc
    public func insertPptx(_ pages: [WhitePptPage],
                           title: String,
                           completionHandler: ((String?)->Void)? = nil) {
        let scenes = pages.enumerated().map { (index, item) -> WhiteScene in
            return WhiteScene(name: (index + 1).description, ppt: item)
        }
        let appParam = WhiteAppParam.createSlideApp("/" + UUID().uuidString, scenes: scenes, title: title)
        addApp(appParam, completionHandler: completionHandler)
    }
    
    @objc
    public func insertPptx(uuid: String,
                           url: String,
                           title: String,
                           completionHandler: ((String?)->Void)? = nil) {
        let appParam = WhiteAppParam.createSlideApp("/" + UUID().uuidString, taskId: uuid, url: url, title: title)
        addApp(appParam, completionHandler: completionHandler)
    }
    
    /// Insert pdf, ppt, or doc
    /// - Parameters:
    ///   - pages: files. source, preview, and itemSize
    ///   - title: file title
    ///   - completionHandler: Committed App ID, or nil on creation/focus failure or cancellation.
    @objc
    public func insertStaticDocument(_ pages: [WhitePptPage],
                                     title: String,
                                     completionHandler: ((String?)->Void)? = nil) {
        let scenes = pages.enumerated().map { (index, item) -> WhiteScene in
            return WhiteScene(name: (index + 1).description, ppt: item)
        }
        let appParam = WhiteAppParam.createDocsViewerApp("/" + UUID().uuidString, scenes: scenes, title: title)
        addApp(appParam, completionHandler: completionHandler)
    }

    /// Opens static converted image pages using the built-in Presentation app.
    /// Dynamic ppt:// pages and raw PDF/PPT URLs must be converted first.
    /// Existing insertStaticDocument continues to create DocsViewer.
    /// Completion returns the SDK app ID, or nil for invalid input/setup failure/stale session.
    @objc
    public func insertPresentation(_ pages: [WhitePptPage],
                                   title: String,
                                   originSize: WhiteWindowOriginSize? = nil,
                                   completionHandler: ((String?) -> Void)? = nil) {
        precondition(Thread.isMainThread, "FastRoom must be used on the main thread")
        guard !pages.isEmpty, pages.allSatisfy({ page in
            // ObjC's inherited init/JSON decoding can leave the nonnull src unset.
            let src = (page.jsonDict()["src"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return !src.isEmpty && !src.lowercased().hasPrefix("ppt") &&
                page.width.isFinite && page.width > 0 && page.height.isFinite && page.height > 0
        }), originSize.map({ $0.width.isFinite && $0.width > 0 && $0.height.isFinite && $0.height > 0 }) ?? true else {
            completionHandler?(nil)
            return
        }
        let scenes = pages.enumerated().map { WhiteScene(name: String($0.offset + 1), ppt: $0.element) }
        let param = WhiteAppParam.createPresentationApp("/" + UUID().uuidString, scenes: scenes, title: title)
        param.originSize = originSize
        addApp(param, completionHandler: completionHandler)
    }
}
