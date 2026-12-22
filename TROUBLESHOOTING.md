# TROUBLESHOOTING

### No data is being sent to OpenObserve

See the [dedicated troubleshooting guide](./docs/troubleshooting_no_data.md).

### `pod install` fails with `None of your spec sources contain a spec satisfying the dependency: OpenObserveCore (= 0.2.1)`

The OpenObserve iOS pods 0.2.x are not on CocoaPods Trunk (read-only); they are served from a git tag. Add the helper shipped in `@openobserve/mobile-react-native` to your Podfile and run `pod install` again:

```ruby
require_relative '../node_modules/@openobserve/mobile-react-native/openobserve_pods'

target 'YourApp' do
  use_openobserve_native_pods
end
```

The helper declares every OpenObserve pod (`OpenObserveInternal`, `Core`, `Logs`, `Trace`, `RUM`, `CrashReporting`, `Flags`, `WebViewTracking` and, when installed, `SessionReplay`) from `https://github.com/openobserve/openobserve-sdk-ios.git` at the tag matching the version the React Native podspecs pin. Declaring only some of them fails, because each pod pins `OpenObserveInternal` exactly.

### `Undefined symbols: Swift`

Original issue: https://github.com/openobserve/openobserve-react-native-rum/issues/41

If you have the following error message:

```
Undefined symbols for architecture x86_64:
  "static Foundation.JSONEncoder.OutputFormatting.withoutEscapingSlashes.getter : Foundation.JSONEncoder.OutputFormatting", referenced from:
      static (extension in OpenObserve):Foundation.JSONEncoder.default() -> Foundation.JSONEncoder in libOpenObserveSDK.a(JSONEncoder.o)
...
```

open Xcode and go to `Build Settings` of your project (_not your app target_) then make sure `Library Search Paths` is the following:

```
LIBRARY_SEARCH_PATHS = (
  "\"$(TOOLCHAIN_DIR)/usr/lib/swift/$(PLATFORM_NAME)\"",
  "\"/usr/lib/swift\"",
  "\"$(inherited)\"",
);
```

### `Undefined symbol _RCTModule`

I had this issue when I run the project from Xcode. It might be related to this change in [`react-native v0.63 changelog`](https://github.com/facebook/react-native/commit/6e08f84719c47985e80123c72686d7a1c89b72ed)

We made the change below to fix it:

```
// O2Sdk.m
// instead of
#import <React/RCTBridgeModule.h>
// maybe that:
@import React // or @import React-Core
```

### Infinite loop-like error messages

Sometimes, almost randomly, my RN project gives error messages non-stop.
CPU usage goes up to 100%+ and you'll quickly notice a problem when your laptop fan goes crazy.

This is the issue: https://github.com/facebook/react-native/issues/28801

I tried some of the solutions, none worked. I solved the issue by creating a new RN project.
