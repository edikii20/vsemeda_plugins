Pod::Spec.new do |s|
  s.name             = 'debug_panel'
  s.version          = '1.0.0'
  s.summary          = 'Нагрев, батарея и время процессора для дебаг-панели.'
  s.homepage         = 'https://github.com/edikii20/vsemeda_plugins'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = 'edikii20'
  s.source           = { :path => '.' }
  s.source_files     = 'debug_panel/Sources/debug_panel/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '13.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version    = '5.0'
end
