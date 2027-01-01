Pod::Spec.new do |s|
  s.name = "___MODULE___Plugins"
  s.version = "0.1.0"
  s.summary = "___MODULE___Plugins for Boardy v2"
  s.homepage = "https://example.com/___MODULE___"
  s.license = { :type => "MIT", :file => "LICENSE" }
  s.author = "___MODULE___ Team"
  s.source = { :git => "https://example.com/___MODULE___.git", :tag => s.version.to_s }
  s.ios.deployment_target = "15.0"
  s.swift_version = "5.0"
  s.dependency "Boardy", "~> 2.0"
  s.dependency "___MODULE___", s.version.to_s
  s.source_files = "Sources/**/*.swift"
  s.resources = "Sources/**/*.{xib,storyboard,strings,xcassets}"
end
