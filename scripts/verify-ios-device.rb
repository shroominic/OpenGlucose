# frozen_string_literal: true

require "find"
require "open3"
require "set"

# Simulator and iPhone binaries can both be arm64. Inspect the platform of
# each Mach-O slice, including the libraries loaded lazily by Dart.
class IOSDeviceBundle
  class Invalid < StandardError; end

  def initialize(app)
    @app = File.expand_path(app)
  end

  def verify!
    unless @app.end_with?(".app") && File.directory?(@app)
      raise Invalid, "expected a device .app directory"
    end

    binaries = Set.new
    Find.find(@app, ignore_error: false) do |path|
      raise Invalid, "unexpected symlink in iOS bundle" if File.symlink?(path)
      if File.directory?(path)
        next unless path.end_with?(".app", ".appex", ".framework")

        plist = File.join(path, "Info.plist")
        name = capture("/usr/libexec/PlistBuddy", "-c", "Print :CFBundleExecutable", plist)
        if name.empty? || name != File.basename(name) || name.match?(/[[:cntrl:]]/)
          raise Invalid, "invalid executable name in #{File.basename(path)}"
        end
        binaries << File.join(path, name)
      elsif path.end_with?(".dylib") || File.executable?(path)
        binaries << path
      end
    end

    # path_provider_foundation loads this native asset on first access to
    # Application Support. A missing framework also breaks startup.
    asset = File.join(@app, "Frameworks/objective_c.framework/objective_c")
    raise Invalid, "missing objective_c native asset" unless binaries.include?(asset)

    binaries.each { |binary| verify_binary(binary) }
    binaries.size
  end

  private

  def capture(*command)
    output, _, status = Open3.capture3(*command)
    unless status.success?
      raise Invalid, "cannot inspect #{File.basename(command.last)} with #{File.basename(command.first)}"
    end

    output.strip
  end

  def verify_binary(path)
    name = File.basename(path)
    raise Invalid, "missing executable #{name}" unless File.file?(path)

    architectures = capture("/usr/bin/lipo", "-archs", path).split
    unless [%w[arm64], %w[arm64 arm64e]].include?(architectures.sort)
      raise Invalid, "unsupported device architecture for #{name}"
    end
    architectures.each do |arch|
      commands = capture("/usr/bin/otool", "-arch", arch, "-l", path)
      versions = commands.scan(/^[ \t]*cmd (LC_BUILD_VERSION|LC_VERSION_MIN_\w+)[ \t]*$/).flatten
      platforms = commands.scan(/^[ \t]*platform[ \t]+(\S+)[ \t]*$/).flatten
      # mach-o/loader.h defines PLATFORM_IOS as 2 and PLATFORM_IOSSIMULATOR as 7.
      next if versions == ["LC_BUILD_VERSION"] && platforms == ["2"]

      # Xcode embeds back-deployed arm64 Swift runtimes such as
      # libswift_Concurrency.dylib with the older explicit iPhoneOS command.
      next if name.match?(/\Alibswift\w+\.dylib\z/) &&
              versions == ["LC_VERSION_MIN_IPHONEOS"] && platforms.empty?

      raise Invalid, "#{name} (#{arch}) must target iPhoneOS platform 2, found #{platforms.inspect}"
    end
  end
end

if $PROGRAM_NAME == __FILE__
  abort "usage: ruby scripts/verify-ios-device.rb APP_PATH" unless ARGV.length == 1
  begin
    count = IOSDeviceBundle.new(ARGV.first).verify!
    puts "Verified #{count} iPhoneOS binaries, including the Objective-C native asset."
  rescue IOSDeviceBundle::Invalid, SystemCallError => e
    abort "iOS device verification failed: #{e.message}"
  end
end
