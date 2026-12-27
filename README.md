<p align="center">
  <img src="docs/icon.png" alt="BarScan" width="96" height="96">
</p>

# BarScan

**English** · [简体中文](README.zh-CN.md)

BarScan is a native macOS app for reading barcodes and QR codes from images, screenshots and live video. Point an iPhone at a sheet of labels, move across the page, and see each new code as BarScan finds it. All recognition runs on your Mac.

## Build and run

You need **macOS 14 or later** and **Swift 5.9 or later** from Xcode or the Xcode Command Line Tools. BarScan uses Apple frameworks and has no third-party dependencies.

Clone this repository or download its source ZIP. From the project directory, build and launch the app.

```sh
./scripts/build.sh
open .build/BarScan.app
```

The script builds a release binary, bundles the icon and localizations, and signs the app locally. To launch it from Spotlight, copy `BarScan.app` from `.build` into Applications. Use **Go to Folder** (⌘⇧G) in Finder to open the hidden `.build` directory.

The app uses English by default and supports Simplified Chinese. To change the language, open **System Settings → General → Language & Region → Applications**, add BarScan, and choose a language. Reopen the app to apply the change.

## Scan

| Input | How to use it |
| --- | --- |
| Image | Drag a file into the window or press **⌘O**. BarScan marks each detected code on the image. |
| Screenshot | Copy a screenshot to the clipboard with **⌃⇧⌘4**, then press **⌘V** in BarScan. |
| Camera | Select a camera and press **⌘Return** to start. Press it again to finish. |

BarScan reads common formats such as QR, Code 128 and EAN-13. Click **Copy** beside a result to put its text on the clipboard.

### Multiple codes in one scan

Camera scanning continues until you finish it. A code with the same format and payload appears only once per session. The final preview shows the frame with the most distinct codes. Results seen only in other frames appear below it in the list.

Enable **Auto-finish** to end the session after two seconds without a new code. The countdown starts with the first detection. BarScan remembers this setting and your camera choice.

## Use an iPhone as the camera

1. Use an iPhone XR or later running iOS 16 or later. Sign in to both devices with the same Apple Account and enable two-factor authentication.
2. On iPhone, enable **Settings → General → AirPlay & Continuity → Continuity Camera**. Turn on Wi-Fi and Bluetooth on both devices.
3. Lock the iPhone and place it near the Mac with its rear camera facing the labels. You can also connect it by USB and trust the Mac when prompted.
4. Select the iPhone in BarScan's camera menu. If it is missing, choose **Refresh Camera List**. When you change phones, select the new iPhone once.

Allow camera access when prompted. If access was denied, check **System Settings → Privacy & Security → Camera**. [Apple's Continuity Camera guide](https://support.apple.com/en-us/102546)

## Development

Run `swift test` to check mixed codes in a single image, repeated detections across frames, and blank or invalid images. The tests generate sample codes locally and work without a camera.

- [App.swift](Sources/BarScan/App.swift) contains the SwiftUI window, keyboard shortcuts and results.
- [Model.swift](Sources/BarScan/Model.swift) manages the scan session, camera discovery and saved preferences.
- [Camera.swift](Sources/BarScan/Camera.swift) uses AVFoundation to capture video frames.
- [Scanner.swift](Sources/BarScan/Scanner.swift) uses Vision to decode images and combine results across frames.
- [Resources](Resources) contains the app metadata, icon and Chinese translations.

BarScan keeps the selected camera and auto-finish preference in macOS user defaults. It processes images and video in memory and sends no scan data to a server.
