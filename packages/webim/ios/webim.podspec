Pod::Spec.new do |s|
  s.name             = 'webim'
  s.version          = '1.0.0'
  s.summary          = 'Чат поддержки Webim для Flutter.'
  s.homepage         = 'https://github.com/edikii20/vsemeda_plugins'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = 'edikii20'
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  # В trunk этого пода нет: версию и адрес задаёт Podfile приложения.
  s.dependency 'WebimMobileSDK', '~> 3.42'
  s.platform         = :ios, '13.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version    = '5.0'
end
