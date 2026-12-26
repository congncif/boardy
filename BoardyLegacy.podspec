Pod::Spec.new do |s|
  s.name = "BoardyLegacy"
  s.version = "2.0.0"
  s.summary = "Optional Boardy 1.x IO adapters for incremental migration."
  s.homepage = "https://github.com/congncif/boardy"
  s.license = { :type => "MIT", :file => "LICENSE" }
  s.author = { "congncif" => "congnc.if@gmail.com" }
  s.source = { :git => "https://github.com/congncif/boardy.git", :tag => s.version.to_s }
  s.ios.deployment_target = "15.0"
  s.swift_version = "5.0"
  # SwiftPM tự đặt package-name. CocoaPods chỉ cấp quyền này cho hai target thư viện.
  s.pod_target_xcconfig = { 'OTHER_SWIFT_FLAGS' => '$(inherited) -package-name BoardyRuntime' }
  s.source_files = "BoardyLegacy/**/*.swift"
  s.dependency "Boardy", "= #{s.version}"
end
