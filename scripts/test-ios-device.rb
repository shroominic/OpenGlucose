# frozen_string_literal: true

require "tmpdir"
require "fileutils"
require_relative "verify-ios-device"

# Use fixture output for the three macOS utilities. Exercise bundle discovery
# and the real policy on Linux CI too, without Xcode or a signing identity.
class FixtureBundle < IOSDeviceBundle
  private

  def capture(tool, *arguments)
    path = arguments.last
    case tool
    when "/usr/libexec/PlistBuddy"
      raise unless arguments.first(2) == ["-c", "Print :CFBundleExecutable"]
      File.read(path)
    when "/usr/bin/lipo"
      raise unless arguments.first == "-archs"
      File.read(path).split.map { |slice| slice.split(":").first }.join(" ")
    when "/usr/bin/otool"
      raise unless arguments.first == "-arch" && arguments[2] == "-l"
      platform = File.read(path).split.to_h { |slice| slice.split(":") }.fetch(arguments[1])
      case platform
      when "legacy" then "      cmd LC_VERSION_MIN_IPHONEOS\n  cmdsize 16"
      when "unknown" then "      cmd LC_LOAD_DYLIB"
      when "mixed" then "      cmd LC_BUILD_VERSION\n platform 2\n platform 7"
      else "      cmd LC_BUILD_VERSION\n  cmdsize 32\n platform #{platform}\n    minos 14.0"
      end
    else raise "unexpected tool"
    end
  end
end

def rejected!(bundle, reason)
  bundle.verify!
  raise "accepted invalid iOS device bundle: #{reason}"
rescue IOSDeviceBundle::Invalid => e
  raise unless e.message.include?(reason)
end

Dir.mktmpdir("ios-device-contract") do |directory|
  app = File.join(directory, "Test App.app")
  widget = File.join(app, "PlugIns/Widget.appex")
  asset = File.join(app, "Frameworks/objective_c.framework")
  runtime = File.join(app, "Frameworks/libswift_Concurrency.dylib")
  { app => "Runner", widget => "Widget", asset => "objective_c" }.each do |path, name|
    FileUtils.mkdir_p(path)
    File.write(File.join(path, "Info.plist"), name)
    File.write(File.join(path, name), "arm64:2")
  end
  File.write(runtime, "arm64:legacy")
  bundle = FixtureBundle.new(app)
  raise "expected four iOS binaries" unless bundle.verify! == 4

  binary = File.join(asset, "objective_c")
  File.write(binary, "arm64:7")
  rejected!(bundle, "objective_c (arm64)")
  File.write(binary, "arm64:2 arm64e:7")
  rejected!(bundle, "objective_c (arm64e)")
  File.write(binary, "arm64:2 x86_64:7")
  rejected!(bundle, "unsupported device architecture")
  %w[unknown mixed legacy 1 6].each do |target|
    File.write(binary, "arm64:#{target}")
    rejected!(bundle, "objective_c (arm64)")
  end
  File.write(binary, "arm64:2")
  File.write(runtime, "arm64:7")
  rejected!(bundle, "libswift_Concurrency.dylib (arm64)")
  File.write(runtime, "arm64:legacy")
  File.write(File.join(widget, "Widget"), "arm64:7")
  rejected!(bundle, "Widget (arm64)")
  File.write(File.join(widget, "Widget"), "arm64:2")
  File.unlink(binary)
  rejected!(bundle, "missing executable objective_c")
  FileUtils.rm_r(asset)
  rejected!(bundle, "missing objective_c native asset")
end

# On macOS also check the actual lipo/otool output against tiny headers
# containing only LC_BUILD_VERSION. No compiled code or signing is needed.
if RUBY_PLATFORM.include?("darwin")
  Dir.mktmpdir("ios-mach-o") do |directory|
    app = File.join(directory, "Runner.app")
    asset = File.join(app, "Frameworks/objective_c.framework")
    FileUtils.mkdir_p(asset)
    { app => "Runner", asset => "objective_c" }.each do |path, name|
      File.write(File.join(path, "Info.plist"), <<~PLIST)
        <plist version="1.0"><dict>
        <key>CFBundleExecutable</key><string>#{name}</string>
        </dict></plist>
      PLIST
    end
    header = lambda do |platform|
      [0xfeedfacf, 0x0100000c, 0, 6, 1, 24, 0, 0, 0x32, 24, platform, 0x0e0000, 0x0e0000, 0].pack("V*")
    end
    File.binwrite(File.join(app, "Runner"), header.call(2))
    File.binwrite(File.join(asset, "objective_c"), header.call(2))
    bundle = IOSDeviceBundle.new(app)
    raise "device fixture must pass" unless bundle.verify! == 2
    File.binwrite(File.join(asset, "objective_c"), header.call(7))
    rejected!(bundle, "objective_c (arm64)")
  end
end

workspace = File.read(File.join(__dir__, "flutter-workspace.sh"))
unless workspace.match?(%r{flutter build ios --no-codesign --no-pub\s+ruby "\$repo_root/scripts/verify-ios-device.rb" build/ios/iphoneos/Runner.app})
  raise "unsigned iOS builds must verify the embedded binaries"
end
puts "iOS device platform checks passed."
