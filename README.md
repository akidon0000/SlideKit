# SlideKit
<p align="center">
    <img width="280" alt="logo" src="https://github.com/mtj0928/SlideKit/assets/12427733/5ba5419b-d0d1-4450-9a40-0e8b33133138">
</p>
<p align="center">
    <strong>SlideKit</strong><br>
    SlideKit helps you make presentation slides on SwiftUI.<br/>
    You can easily make presentation slides and customize the design perfectly because the all components are just SwiftUI's View.  
</p>

![Slides](https://user-images.githubusercontent.com/12427733/190956930-ea9ce4d0-0a19-4bb3-b43b-28dd2d73374a.png)

## Requirements
- Swift 6.0+
- iOS 17+, macOS 14+, visionOS 1+, tvOS 17+

## Documents
First, see the [Tutorial for SlideKit](https://mtj0928.github.io/SlideKit/tutorials/meet-slidekit).  
You can learn how to use SlideKit and make presentation slides through making the sample presentation slides.

If you want to know more details, refer the [DocC Style Document](https://mtj0928.github.io/SlideKit/documentation/slidekit/)

## Features
- [x] Support all SwiftUI Views🔥
- [x] Provide `HeaderSlide`, it is a template slide which has a title.
- [x] Support `HeaderSlideStyle`, so you can customize the design of the `HeaderSlide`.
- [x] Provide some utility view components
    - `Code`: Syntax Highlighted view (Only Swift is supported now.)
    - `Item`: Itemization view. `Item` supports nested structures.
- [x] Show the current slide index at bottom right on slide.
- [x] Support two windows, presentation window and presenter window.
- [x] Show scripts on only presenter window (only macOS)
- [x] Provide `@Phase`, so you can divide a one slide step by step.
- [x] Export PDF file
- [x] Use an iPhone as a laser pointer, with no calibration (see [Smartphone laser pointer](Docs/SmartphonePointer.md))

## Smartphone pointer: build check

Checked on 2026-12-25 with Xcode 27.1 (Swift 6.4) on an iPhone 17 simulator (iOS 26.2).

| PointerRemote (iPhone app) | SlideKitDemo-iOS |
|---|---|
| <img src="Docs/screenshots/pointer-remote/launch.png" width="300" alt="PointerRemote presentation list"> | <img src="Docs/screenshots/demo-ios/launch.png" width="300" alt="SlideKit iOS demo"> |

```sh
swift test
cd PointerRemote && xcodegen generate
xcodebuild build -project PointerRemote.xcodeproj -scheme PointerRemote \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
```

| Target | Result |
|---|---|
| `swift test` | 14 tests passed (`SlideKitPointerCoreTests`, 4 suites) |
| PointerRemote | Builds and launches; no Mac presentation was on the network, so the list is empty |
| SlideKitDemo-iOS | Builds and launches with a concrete simulator destination. With `generic/platform=iOS Simulator` the x86_64 slice of swift-syntax fails (`_SwiftSyntaxCShims`); this also happens without this branch |
| SlideKitDemo-macOS | Builds |
| Pointer over the network with a real iPhone | Not checked |

## Simple Example
You can create a presentation by SwiftUI like this.

```swift
@Slide
struct IntroductionSlide: View {
    var body: some View {
        HeaderSlide("SlideKit") {
            Item("SlideKit helps you make presentation slides by SwiftUI")
            Item("The followings are provided") {
                Item("Views")
                Item("Structures")
                Item("Utilities")
            }
        }
    }
}
```
And then, this is the result of the code.  
<img width="1096" alt="IntroductionSlide" src="https://user-images.githubusercontent.com/12427733/190955403-ed64a5fd-eed0-4a4c-8684-75f39623a563.png">

## Presentations made with SlideKit
Feel free to add your presentations made by SlideKit to the following list!!
- [After iOSDC](https://github.com/mtj0928/AfteriOSDC): A presentation, which shares the hard points to make presentations slides by SwiftUI. (Japanese)
- [iOSDC23](https://github.com/mtj0928/iOSDC23) A presentation, which shows a dependency injection strategy on SwiftUI. (Japanese)
