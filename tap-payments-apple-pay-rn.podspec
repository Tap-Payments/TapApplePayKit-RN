require "json"
require_relative "ios/tap_spm"

package = JSON.parse(File.read(File.join(__dir__, "package.json")))
folly_compiler_flags = '-DFOLLY_NO_CONFIG -DFOLLY_MOBILE=1 -DFOLLY_USE_LIBCPP=1 -Wno-comma -Wno-shorten-64-to-32'

Pod::Spec.new do |s|
  s.name         = "tap-payments-apple-pay-rn"
  s.version      = package["version"]
  s.summary      = package["description"]
  s.homepage     = package["homepage"]
  s.license      = package["license"]
  s.authors      = package["author"]

  s.platforms    = { :ios => "15.0" }
  s.source       = { :git => "https://github.com/Tap-Payments/TapApplePayKit-RN.git", :tag => "#{s.version}" }

  s.source_files = "ios/**/*.{h,m,mm,swift}"

  s.dependency "React-Core"
  # TapApplePayKit-iOS comes from CocoaPods by default. CocoaPods trunk became read-only in December
  # 2026 and stops at 1.0.34; 1.0.35 is published to Tap's spec repo
  # (https://github.com/Tap-Payments/PodSpecs): apps whose Podfile lists that source get 1.0.35, the
  # others keep 1.0.34. Run `APPLE_PAY_IOS_SPM=1 pod install` to take 1.0.35 from its Swift package
  # instead (React Native's spm_dependency adds it to the Pods project).
  apple_pay_ios_pod_versions = ['>= 1.0.34', '<= 1.0.35']
  apple_pay_ios_spm_version = '1.0.35'
  if ENV['APPLE_PAY_IOS_SPM'] == '1'
    unless respond_to?(:spm_dependency, true)
      raise "APPLE_PAY_IOS_SPM=1 needs React Native 0.75 or later, which provides spm_dependency."
    end
    spm_dependency(s,
      url: 'https://github.com/Tap-Payments/TapApplePayKit-iOS.git',
      requirement: { kind: 'exactVersion', version: apple_pay_ios_spm_version },
      products: ['TapApplePayKit_iOS']
    )
  else
    s.dependency 'TapApplePayKit-iOS', *apple_pay_ios_pod_versions
  end
  # With other Tap packages on Swift Package Manager, links the shared Swift packages once (ios/tap_spm.rb).
  TapSPM.register(s.name, ENV['APPLE_PAY_IOS_SPM'] == '1')

  # Don't install the dependencies when we run `pod install` in the old architecture.
  if ENV['RCT_NEW_ARCH_ENABLED'] == '1' then
    if defined?(install_modules_dependencies)
      install_modules_dependencies(s)
    else
      s.compiler_flags = folly_compiler_flags + " -DRCT_NEW_ARCH_ENABLED=1"
      s.pod_target_xcconfig    = {
          "HEADER_SEARCH_PATHS" => "\"$(PODS_ROOT)/boost\"",
          "OTHER_CPLUSPLUSFLAGS" => "-DFOLLY_NO_CONFIG -DFOLLY_MOBILE=1 -DFOLLY_USE_LIBCPP=1",
          "CLANG_CXX_LANGUAGE_STANDARD" => "c++17"
      }
      s.dependency "React-Codegen"
      s.dependency "RCTRequired"
      s.dependency "RCTTypeSafety"
      s.dependency "ReactCommon/turbomodule/core"
      if ENV['RCT_USE_RN_DEP'] != '1'
        s.dependency "RCT-Folly"
      end
    end
  end
end
