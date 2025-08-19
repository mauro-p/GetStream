Pod::Spec.new do |s|
  s.name             = 'StreamIOSFacadeKit'
  s.version          = '1.0.0'
  s.summary          = 'ObjC/Swift facade para StreamVideo usable desde Kotlin Multiplatform'
  s.homepage         = 'https://github.com/mauro-p/GetStream'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'Mauro' => 'you@example.com' }
  s.platform         = :ios, '13.0'
  s.source           = { :git => 'https://github.com/mauro-p/GetStream.git', :tag => s.version.to_s }
  s.source_files     = 'StreamIOSFacadeKit/**/*.{h,m,swift}'
  s.dependency       'StreamVideo'
  s.swift_version    = '5.0'
end
