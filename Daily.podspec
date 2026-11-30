Pod::Spec.new do |spec|
  spec.name               = "Daily"
  spec.version            = "0.42.0"
  spec.summary            = "The Daily Client SDK for iOS"
  spec.homepage           = "https://github.com/daily-co/daily-client-ios"
  spec.description        = "The Daily Client SDK allows you to build video and audio calling into your iOS applications"
  spec.documentation_url  = "https://docs.daily.co/guides/products/mobile/ios"
  spec.license            = { :type => "BSD-2" }
  spec.author             = { "Daily.co" => "help@daily.co" }
  spec.swift_version      = "5.0"
  spec.platforms          = { :ios => '13.0' }
  spec.source             = { :http => 'https://sdk-downloads.daily.co/daily-client-ios-0.42.0.zip',
                              :sha256 => "7b2d677a92f15c1a321559e8ec51449e57b36a86dd6b4a20c8e460d6fce2404d",
                              :flatten => false }
  spec.vendored_frameworks = "Daily.xcframework"
end
