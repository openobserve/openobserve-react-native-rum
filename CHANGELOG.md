# Changelog

## 0.2.0

- Pins the OpenObserve native SDKs to 0.2.1 on iOS (podspecs) and Android (`build.gradle`); 0.1.x pinned 0.1.0.
  The 0.2 natives rename Objective-C names and Android provider authorities and storage directories, so a
  minor bump keeps `@openobserve/mobile-react-native` and its satellites in lockstep.
- iOS: CocoaPods Trunk is read-only, so the 0.2.x iOS pods are served from the `0.2.1` git tag of
  `openobserve-sdk-ios`. Add the Podfile helper shipped in `@openobserve/mobile-react-native`:
  `require_relative '../node_modules/@openobserve/mobile-react-native/openobserve_pods'` and
  `use_openobserve_native_pods` inside the app target. Without it `pod install` fails to resolve
  `OpenObserveCore (= 0.2.1)`. Android needs no change.
- Inter-package ranges on `@openobserve/mobile-react-native` move to `^0.2.0` (`workspace:0.2.0` for code-push).
