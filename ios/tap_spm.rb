# Shared by Tap's React Native packages: card-react-native, checkout-react-native and
# @tap-payments/apple-pay-rn. Each package ships the same file; the first one loaded is used.
#
# Tap's iOS SDKs share Swift packages: all three use TapCardVlidatorKit-iOS, and Card-iOS and
# Checkout-IOS also share SwiftEntryKit, SharedDataModels-iOS, TapCardScannerWebWrapper-iOS and
# TapFontKit-iOS. React Native's spm_dependency links each pod's packages into that pod, so with two
# Tap packages on Swift Package Manager the shared code lands in two static archives and the app
# fails to link with duplicate symbols. After the Podfile's post_install hook, this:
#
#   1. links all Tap Swift packages from one Tap pod (the owner) and leaves the others a build-only
#      dependency, so their packages are still built before they compile but linked once. The owner is
#      tap-payments-apple-pay-rn when present: its Objective-C code imports TapApplePayKit_iOS and its
#      graph has an Objective-C target (TapSwiftFixesV2ObjC), and Xcode passes the module maps those
#      need only to a target that links the package. Card and Checkout import their SDKs from Swift
#      only, which a build-only dependency is enough for;
#   2. gives each Tap pod that React Native builds into the shared products folder (0.87 and later,
#      static libraries) a module map without an umbrella header. Two umbrella headers in one
#      folder fail with "Umbrella for module ... already covers this directory";
#   3. points the app at the module map of a Tap pod whose module name differs from its pod name
#      (tap-payments-apple-pay-rn) in that folder. React Native 0.87 and 0.88 assume the two match
#      and leave the app looking for "<pod>/<module>.modulemap", which isn't there; 0.89 fixed it;
#   4. with USE_FRAMEWORKS=dynamic, where each pod is linked on its own, links the other Tap pods
#      against the owner's framework, which holds the Swift packages, so the app still has one copy.
unless defined?(TapSPM)
  module TapSPM
    VERSION = 1
    STATIC_LIBRARY = 'com.apple.product-type.library.static'.freeze
    # Pods that must keep linking their package (see 1. above), in order of preference.
    OWNERS = %w[tap-payments-apple-pay-rn].freeze

    @pods = {}

    class << self
      # Called by each Tap podspec: spm is true when the pod takes its SDK from Swift Package Manager.
      def register(pod_name, spm)
        @pods[pod_name] = spm
      end

      def post_install(installer)
        project = installer.pods_project
        return if project.nil? || @pods.empty?

        targets = project.targets.select { |t| @pods.key?(t.name) }
        spm_targets = targets.select { |t| @pods[t.name] && t.package_product_dependencies.any? }
        pod_targets = targets.reject { |t| @pods[t.name] }
        if spm_targets.any? && pod_targets.any?
          Pod::UI.warn "[Tap] #{names(spm_targets)} take Tap's iOS SDKs from Swift Package Manager and " \
                       "#{names(pod_targets)} from CocoaPods. The SDKs share libraries, so the app would " \
                       'get them twice. Use the same route for all Tap packages.'
        end

        spm_targets.each { |target| use_plain_module_map(installer, target) }
        fix_module_map_paths(installer, spm_targets)
        link_packages_once(installer, project, spm_targets) if spm_targets.size > 1
      end

      private

      def names(targets)
        targets.map(&:name).join(', ')
      end

      def use_plain_module_map(installer, target)
        return unless flattened?(target)

        pod_target = installer.pod_targets.find { |pt| pt.name == target.name }
        return if pod_target.nil?

        path = pod_target.module_map_path
        path = path.realpath if path.exist?
        return unless path.exist? && path.read.include?('umbrella header')

        umbrella = pod_target.umbrella_header_path.basename
        path.write(<<~MODULEMAP)
          module #{pod_target.product_module_name} {
            header "#{umbrella}"
            export *
          }
        MODULEMAP
        Pod::UI.puts "[Tap] #{target.name}: module map without an umbrella header"
      end

      def flattened?(target)
        target.product_type == STATIC_LIBRARY && target.build_configurations.all? do |config|
          config.build_settings['CONFIGURATION_BUILD_DIR'] == '${PODS_CONFIGURATION_BUILD_DIR}'
        end
      end

      def fix_module_map_paths(installer, spm_targets)
        pods = spm_targets.select { |t| flattened?(t) }
                          .map { |t| installer.pod_targets.find { |pt| pt.name == t.name } }
                          .compact.reject { |pt| pt.name == pt.product_module_name }
        return if pods.empty?

        installer.aggregate_targets.each do |aggregate|
          aggregate.xcconfigs.each do |config_name, config|
            changed = false
            %w[OTHER_CFLAGS OTHER_SWIFT_FLAGS].each do |key|
              value = config.attributes[key]
              next unless value

              updated = pods.reduce(value) do |acc, pt|
                acc.gsub("${PODS_CONFIGURATION_BUILD_DIR}/#{pt.name}/#{pt.product_module_name}.modulemap",
                         "${PODS_CONFIGURATION_BUILD_DIR}/#{pt.product_module_name}.modulemap")
              end
              next if updated == value

              config.attributes[key] = updated
              changed = true
            end
            config.save_as(aggregate.xcconfig_path(config_name)) if changed
          end
        end
      end

      def link_packages_once(installer, project, spm_targets)
        names = spm_targets.map(&:name)
        apps = installer.aggregate_targets.select { |a| a.pod_targets.any? { |pt| names.include?(pt.name) } }
        unless apps.all? { |a| (names - a.pod_targets.map(&:name)).empty? }
          Pod::UI.warn "[Tap] #{names.join(', ')} aren't all in the same app targets, so their Swift packages " \
                       'are linked by each pod. Use the same Tap packages in every app target, or CocoaPods.'
          return
        end

        owner = spm_targets.min_by { |t| [OWNERS.index(t.name) || OWNERS.size, t.name] }
        (spm_targets - [owner]).each do |target|
          # Before the build-only dependencies: Xcodeproj's add_dependency can't read those.
          link_owner_framework(installer, target, owner) if dynamic?(installer, target)
          target.package_product_dependencies.to_a.each do |dependency|
            add_product(project, owner, dependency)
            add_build_only_dependency(project, target, dependency)
            target.package_product_dependencies.delete(dependency)
            dependency.remove_from_project
          end
        end
        Pod::UI.puts "[Tap] #{owner.name} links the Swift packages of #{names(spm_targets)}"
      end

      # A dynamic framework must resolve every symbol when it is linked. The owner's framework holds
      # the Tap Swift packages, so the other Tap pods link against it instead of carrying a copy.
      def link_owner_framework(installer, target, owner)
        owner_pod = installer.pod_targets.find { |pt| pt.name == owner.name }
        unless owner_pod&.build_as_dynamic_framework?
          Pod::UI.warn "[Tap] #{target.name} is a dynamic framework but #{owner.name} isn't, so it can't " \
                       'link the Tap Swift packages from there. Build all Tap pods the same way.'
          return
        end

        target.add_dependency(owner)
        target.build_configurations.each do |config|
          settings = config.build_settings
          settings['FRAMEWORK_SEARCH_PATHS'] = ['$(inherited)', "\"${PODS_CONFIGURATION_BUILD_DIR}/#{owner_pod.name}\""]
          settings['OTHER_LDFLAGS'] = ['$(inherited)', '-framework', "\"#{owner_pod.product_module_name}\""]
        end
        Pod::UI.puts "[Tap] #{target.name} links #{owner_pod.product_module_name}.framework for the Swift packages"
      end

      def dynamic?(installer, target)
        pod_target = installer.pod_targets.find { |pt| pt.name == target.name }
        pod_target&.build_as_dynamic_framework?
      end

      def add_product(project, target, dependency)
        return if target.package_product_dependencies.any? do |d|
          d.package == dependency.package && d.product_name == dependency.product_name
        end

        target.package_product_dependencies << product_ref(project, dependency)
      end

      # A target dependency on a package product builds the product first without linking it.
      def add_build_only_dependency(project, target, dependency)
        target_dependency = new_object(project, Xcodeproj::Project::Object::PBXTargetDependency)
        target_dependency.product_ref = product_ref(project, dependency)
        target.dependencies << target_dependency
      end

      def product_ref(project, dependency)
        ref = new_object(project, Xcodeproj::Project::Object::XCSwiftPackageProductDependency)
        ref.package = dependency.package
        ref.product_name = dependency.product_name
        ref
      end

      # The Pods project's UUID generator can hand out a UUID already in use after post_install edits,
      # so probe for a free one (React Native's spm.rb does the same).
      def new_object(project, klass)
        uuid = project.generate_uuid
        uuid = project.generate_uuid while project.objects_by_uuid.key?(uuid)
        object = klass.new(project, uuid)
        object.initialize_defaults
        object
      end
    end

    module InstallerHook
      private

      def run_podfile_post_install_hooks
        super
        TapSPM.post_install(self)
      end
    end
  end

  Pod::Installer.prepend(TapSPM::InstallerHook) if defined?(Pod::Installer)
end
