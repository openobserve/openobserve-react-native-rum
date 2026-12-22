# Unless otherwise stated in the LICENSE file, this file is licensed under the Apache License,
# Version 2.0. Copyright 2026-Present OpenObserve, Inc.

# OPENOBSERVE_POD_RESOLUTION=1 adds a real `pod install` (network + CocoaPods) against the git tag
# OPENOBSERVE_POD_VERSION (default: the helper's NATIVE_IOS_VERSION).
require 'fileutils'
require 'minitest/autorun'
require 'open3'
require 'tmpdir'

CORE_DIR = File.expand_path('../..', __dir__)
PACKAGES_DIR = File.expand_path('..', CORE_DIR)
HELPER = File.join(CORE_DIR, 'openobserve_pods.rb')
PODSPECS = {
  'core' => File.join(CORE_DIR, 'OpenObserveSDKReactNative.podspec'),
  'session-replay' => File.join(PACKAGES_DIR, 'react-native-session-replay', 'OpenObserveSDKReactNativeSessionReplay.podspec'),
  'webview' => File.join(PACKAGES_DIR, 'react-native-webview', 'OpenObserveSDKReactNativeWebView.podspec')
}.freeze

require HELPER

class PodRecorder
  attr_reader :pods

  def initialize
    @pods = []
  end

  def pod(name, options = {})
    @pods << [name, options]
  end

  def run(**kwargs)
    instance_eval { use_openobserve_native_pods(**kwargs) }
    self
  end
end

class OpenObservePodsTest < Minitest::Test
  def native_pins
    PODSPECS.values.flat_map do |path|
      File.read(path).scan(/dependency '(OpenObserve\w+)', '([^']+)'/)
    end
  end

  def test_podspec_pins_equal_the_helper_version
    pins = native_pins
    refute_empty pins
    pins.each do |name, version|
      assert_equal OpenObserveNativePods::NATIVE_IOS_VERSION, version, "#{name} podspec pin differs from the helper"
    end
  end

  def test_helper_declares_every_pod_the_react_native_podspecs_pin
    pinned = native_pins.map(&:first).uniq.sort
    declared = OpenObserveNativePods.pod_names(session_replay: true, webview_tracking: true).sort
    assert_equal pinned, declared
  end

  def test_every_pod_is_declared_from_the_git_tag
    pods = PodRecorder.new.run(session_replay: true).pods
    assert_equal OpenObserveNativePods.pod_names(session_replay: true), pods.map(&:first)
    pods.each do |name, options|
      assert_equal 'https://github.com/openobserve/openobserve-sdk-ios.git', options[:git], name
      assert_equal OpenObserveNativePods::NATIVE_IOS_VERSION, options[:tag], name
    end
  end

  def test_internal_pod_is_always_declared
    names = PodRecorder.new.run(session_replay: false, webview_tracking: false).pods.map(&:first)
    assert_includes names, 'OpenObserveInternal'
    refute_includes names, 'OpenObserveSessionReplay'
    refute_includes names, 'OpenObserveWebViewTracking'
  end

  def test_version_can_be_overridden
    pods = PodRecorder.new.run(version: '0.2.0').pods
    assert(pods.all? { |_, options| options[:tag] == '0.2.0' })
  end

  def test_session_replay_is_detected_from_the_sibling_package
    names = PodRecorder.new.run.pods.map(&:first)
    assert_includes names, 'OpenObserveSessionReplay' # packages/react-native-session-replay exists in this monorepo
  end

  def test_session_replay_is_detected_in_the_npm_layout
    Dir.mktmpdir('openobserve-npm-layout') do |dir|
      scope = File.join(dir, 'node_modules', '@openobserve')
      core = File.join(scope, 'mobile-react-native')
      FileUtils.mkdir_p(core)
      FileUtils.cp(HELPER, core)
      refute detects_session_replay?(core), 'no session-replay package installed'
      FileUtils.mkdir_p(File.join(scope, 'mobile-react-native-session-replay'))
      File.write(File.join(scope, 'mobile-react-native-session-replay', 'package.json'), '{}')
      assert detects_session_replay?(core)
    end
  end

  def test_pods_resolve_from_the_git_tag
    skip 'set OPENOBSERVE_POD_RESOLUTION=1 to run pod install' unless ENV['OPENOBSERVE_POD_RESOLUTION'] == '1'
    version = ENV['OPENOBSERVE_POD_VERSION'] || OpenObserveNativePods::NATIVE_IOS_VERSION
    Dir.mktmpdir('openobserve-pods') do |dir|
      write_project(dir, version, use_helper: true)
      out, status = pod_install(dir)
      assert status.success?, out
      installed = out.scan(/Installing (OpenObserve\w+) \(#{Regexp.escape(version)}\)/).flatten.sort
      installed.reject! { |name| name.start_with?('OpenObserveSDKReactNative') } # same version string as the package
      assert_equal OpenObserveNativePods.pod_names(session_replay: true).sort, installed, out
    end
  end

  def test_podspec_warns_when_the_podfile_skips_the_helper
    skip 'set OPENOBSERVE_POD_RESOLUTION=1 to run pod install' unless ENV['OPENOBSERVE_POD_RESOLUTION'] == '1'
    Dir.mktmpdir('openobserve-pods') do |dir|
      write_project(dir, OpenObserveNativePods::NATIVE_IOS_VERSION, use_helper: false)
      out, status = pod_install(dir)
      refute status.success?, out
      assert_match(/use_openobserve_native_pods/, out)
    end
  end

  private

  # Runs a copy of the helper in its own process, since it locates siblings relative to its own file.
  def detects_session_replay?(core_dir)
    out, status = Open3.capture2e('ruby', '-e', 'require ARGV[0]; print OpenObserveNativePods.session_replay_installed?',
                                  File.join(core_dir, 'openobserve_pods.rb'))
    assert status.success?, out
    out == 'true'
  end

  # Copies the three podspecs with their pins rewritten to `version` and React-Core removed, so
  # CocoaPods resolves the whole closure without a React Native checkout.
  def write_project(dir, version, use_helper:)
    FileUtils.cp(HELPER, dir)
    lines = ["install! 'cocoapods', :integrate_targets => false, :warn_for_unused_master_specs_repo => false",
             "platform :ios, '15.1'"]
    lines << "require_relative 'openobserve_pods'" if use_helper
    lines << "target 'App' do"
    lines << "  use_openobserve_native_pods(version: '#{version}', session_replay: true)" if use_helper
    PODSPECS.each do |key, path|
      pkg_dir = File.join(dir, key)
      FileUtils.mkdir_p(File.join(pkg_dir, 'ios'))
      FileUtils.cp(File.join(File.dirname(path), 'package.json'), pkg_dir)
      FileUtils.cp(HELPER, pkg_dir)
      spec = File.read(path).gsub(OpenObserveNativePods::NATIVE_IOS_VERSION, version).gsub(/^.*"React-Core".*$/, '')
      File.write(File.join(pkg_dir, File.basename(path)), spec)
      lines << "  pod '#{File.basename(path, '.podspec')}', :path => '#{key}'"
    end
    lines << 'end'
    File.write(File.join(dir, 'Podfile'), lines.join("\n") + "\n")
  end

  def pod_install(dir)
    Open3.capture2e({ 'LANG' => 'en_US.UTF-8' }, 'pod', 'install', chdir: dir)
  end
end
