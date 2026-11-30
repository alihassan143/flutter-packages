## 0.1.0

Fixed a Gradle build error: `kotlinOptions { jvmTarget = ... }` is a hard compile error on current Kotlin Gradle Plugin versions, not just a warning. Moved to the `compilerOptions` DSL in both the plugin and the example app. Left `android.builtInKotlin`/`android.newDsl` turned off for now since `device_info_plus` hasn't migrated yet and flipping those breaks it.

Bumped `jni`, `jni_flutter`, `objective_c`, `jnigen`, and `ffigen` to their latest versions and rewrote both binding-generation scripts for their new APIs. Regenerated all Android/iOS/macOS bindings (the iOS/macOS ones had gone silently empty from an `==` that should've been `=` in a filter callback — fixed that too).

### Android Gradle Plugin 9 Support
* **AGP bumped to 9.3.1** (from 8.11.1), with the example app's Gradle wrapper updated to 9.6.1 to satisfy AGP 9.3's minimum Gradle requirement.
* **Built-in Kotlin compatibility**: the plugin's `android/build.gradle` now only applies the standalone Kotlin Gradle Plugin when built-in Kotlin isn't active (`agpMajor < 9`, or the consuming app hasn't opted in via the `android.builtInKotlin` Gradle property) - the same conditional pattern other actively-maintained plugins (e.g. `file_picker`) use, so the plugin keeps building correctly under both older and newer AGP without forcing consumers to update. See [Flutter's built-in Kotlin migration guide for plugin authors](https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors).
* Verified with an actual `flutter build apk --debug` against the example app on AGP 9.3.1, not just a config change.
* Loosened the `jni_flutter` dependency from an exact pin to `^1.0.1` (flagged by `flutter pub publish --dry-run` as too tight for consumers).

## 0.0.8

### Swift Package Manager (SPM) Support
* **SPM Integration**: Added full support for Swift Package Manager on iOS and macOS, following modern Flutter plugin guidelines.
* **Modernized Structure**: Migrated `ios/` and `macos/` directory structures to use the SPM-compatible `Sources` layout.
* **Binding Generation**: Updated `tool/generate_bindings.dart` to automatically output native bindings to the new SPM source directories.
* **Backward Compatibility**: Updated `.podspec` files to maintain support for CocoaPods while utilizing the new shared SPM source paths.

### Performance & Memory Management
* **Native Autorelease Pools**: Integrated `autoReleasePool` blocks in iOS and macOS engines to ensure immediate reclamation of Objective-C objects during PDF generation.
* **SDK Constraints**: Updated minimum SDK requirements to **Flutter 3.41+** and **Dart 3.11+** for compatibility with the latest SPM features.

## 0.0.7

### Android PDF Engine Stabilization
* **Native Printing Migration**: Refactored the Android conversion logic to use the native `PrintDocumentAdapter` workflow, ensuring high-fidelity rendering for complex and multi-page HTML content.
* **Release Mode Reliability**: Fixed `ClassNotFoundException` in release builds by aligning package namespaces and applying comprehensive ProGuard rules.
* **WebView Lifecycle Optimization**: Improved stability by explicitly attaching the hidden `WebView` to the Activity context and ensuring proper cleanup via `destroy()`.
* **Java SDK Bridge**: Implemented `PrintCallbackShim` in Java to safely access package-private Android printing APIs.
* **Native Threading**: Enhanced thread safety between the Flutter UI thread and the Android main loop for more predictable PDF generation.

### JNI 1.0 Finalization
* **Migrated to `jni: ^1.0.1` and `jnigen: ^0.16.0`:** Updated all Android bindings and usage patterns to comply with JNI 1.0 standards, including reference counting and new property accessors.

## 0.0.6

### JNI 1.0 Migration & Breaking Changes
* **Migrated to `jni: ^1.0.0` and `jnigen: ^0.16.0`:** Updated codebase to work with the latest major versions of JNI and JNIgen.
* **Added `jni_flutter` dependency:** Now uses `jni_flutter` for accessing the current Android activity, replacing the deprecated `jni.Jni.androidActivity`.
* **Updated Android Property Accessors:** Refactored Android platform code to use new property-style getters/setters (e.g., `webView.settings`, `webView.progress`) introduced in `jnigen` 0.16.0.
* **Simplified Binding Casting:** Replaced `fromReference` calls with direct `as` casting for strongly-typed JNI objects.

### Improvements
* **Enhanced Android Layout Stability:** Increased the settling delay from 200ms to 400ms after a layout change to more reliably capture content height.
* **Swift String Extensions:** Refactored Java string creation to use the `.toJString()` extension method for cleaner code.

## 0.0.5

### Stability & Reliability
* **Fixed silent hang on callback failure:** Added 30-second timeout on all pending PDF generation futures to prevent indefinite hangs when native code fails silently.
* **Fixed premature GC of ObjC completion handlers:** Introduced `_activeCompletionHandler` static reference to prevent Dart garbage collection of Objective-C blocks before native callbacks fire (iOS/macOS).
* **Fixed use-after-free on native memory:** Copied PDF data out of native `NSData` buffers via `Uint8List.fromList()` before native memory is deallocated (iOS/macOS).
* **Fixed silent exception swallowing:** Removed `async` from `_handleMacOSNavigationFinished` to prevent exceptions from being silently dropped.
* **Added comprehensive try/catch wrappers:** All platform setup paths now catch exceptions and properly complete the `Completer` with an error instead of leaving it pending.

### Memory Management
* **Arena-based native memory cleanup:** Replaced manual `calloc`/`free` with `Arena` for `CGRect` allocations on iOS/macOS, ensuring memory is freed even on exceptions.
* **Arena for native strings:** Linux and Windows now use `toNativeUtf8(allocator: arena)` with `arena.releaseAll()` in `finally` blocks for leak-proof string management.
* **Android JNI resource cleanup:** Added `finally` block to close `PdfDocument`, `FileOutputStream`, and `ByteArrayOutputStream` even when PDF generation throws.

### Tooling
* **Fixed ffigen URLSession duplicate symbol error:** Added `NSURLRequest.h` as an explicit entry point header for both iOS and macOS binding generation configs.

### Testing
* **Added comprehensive integration tests:** 18 tests covering all API surfaces — HTML/URL to file/data, concurrent call rejection, sequential cleanup, Unicode content, complex CSS, large documents, and mixed-mode memory safety.


## 0.0.4
* Fixed clipping issues on Android by implementing dynamic height detection using `getContentHeight`.
* Improved rendering quality on Android by enabling `slowWholeDocumentDraw`.
* Enhanced page load detection and layout stability with precise delays.
* Optimized Android conversion logic for better reliability.

## 0.0.2
* Added `convertToData` and `convertUrlToData` to retrieve PDF data directly as `Uint8List`.
* Added `ByteArrayOutputStream` to Android bindings to support in-memory PDF generation.

## 0.0.1

* Initial release.
* Platform implementations for iOS (WKWebView), macOS (WKWebView), and Android (Pure JNI WebView).
* Support for converting HTML strings and URLs to PDF.
