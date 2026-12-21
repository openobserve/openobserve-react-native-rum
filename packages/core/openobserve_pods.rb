# Unless otherwise stated in the LICENSE file, this file is licensed under the Apache License,
# Version 2.0. Copyright 2026-Present OpenObserve, Inc.

# CocoaPods Trunk is read-only, so the 0.2.x iOS SDK pods exist only as a git tag. Every
# OpenObserve pod pins OpenObserveInternal exactly, so the whole closure must be declared.
module OpenObserveNativePods
  # Must equal the pins in the three OpenObserveSDKReactNative*.podspec files (a test checks it).
  NATIVE_IOS_VERSION = '0.2.1'
  GIT_URL = 'https://github.com/openobserve/openobserve-sdk-ios.git'

  CORE_PODS = %w[
    OpenObserveInternal
    OpenObserveCore
    OpenObserveLogs
    OpenObserveTrace
    OpenObserveRUM
    OpenObserveCrashReporting
    OpenObserveFlags
  ].freeze
  WEBVIEW_TRACKING_POD = 'OpenObserveWebViewTracking'.freeze
  SESSION_REPLAY_POD = 'OpenObserveSessionReplay'.freeze

  # npm layout (node_modules/@openobserve/<pkg>) and monorepo layout (packages/<dir>).
  SESSION_REPLAY_PACKAGE_DIRS = %w[
    ../mobile-react-native-session-replay
    ../react-native-session-replay
  ].freeze

  def self.session_replay_installed?
    SESSION_REPLAY_PACKAGE_DIRS.any? do |dir|
      File.exist?(File.expand_path(File.join(dir, 'package.json'), __dir__))
    end
  end

  # Resolution fails before any hook can run, so the hint is printed as `pod` exits non-zero.
  # Config.instance.podfile must not be read here: it loads the Podfile again while it is evaluated.
  def self.hint_on_failed_install
    return if $openobserve_native_pods_hint_registered
    $openobserve_native_pods_hint_registered = true
    at_exit do
      failed = $!.is_a?(SystemExit) && !$!.success?
      next if $openobserve_native_pods_declared || !failed
      warn "\n[!] OpenObserveSDKReactNative pins OpenObserve iOS pods #{NATIVE_IOS_VERSION}, which are not on CocoaPods Trunk.\n" \
           "    Add `require_relative '../node_modules/@openobserve/mobile-react-native/openobserve_pods'` and\n" \
           "    `use_openobserve_native_pods` to your Podfile (ignore this if your own spec source hosts them)."
    end
  end

  def self.pod_names(session_replay: nil, webview_tracking: true)
    session_replay = session_replay_installed? if session_replay.nil?
    names = CORE_PODS.dup
    names << WEBVIEW_TRACKING_POD if webview_tracking
    names << SESSION_REPLAY_POD if session_replay
    names
  end
end

# Call once inside the app target of the Podfile, after use_react_native!:
#
#   require_relative '../node_modules/@openobserve/mobile-react-native/openobserve_pods'
#   use_openobserve_native_pods
#
# session_replay: nil detects @openobserve/mobile-react-native-session-replay; true/false forces it.
# webview_tracking: false is for tvOS targets (OpenObserveWebViewTracking is iOS only).
def use_openobserve_native_pods(version: OpenObserveNativePods::NATIVE_IOS_VERSION,
                                session_replay: nil, webview_tracking: true)
  $openobserve_native_pods_declared = true
  OpenObserveNativePods.pod_names(session_replay: session_replay, webview_tracking: webview_tracking).each do |name|
    pod name, :git => OpenObserveNativePods::GIT_URL, :tag => version
  end
end
