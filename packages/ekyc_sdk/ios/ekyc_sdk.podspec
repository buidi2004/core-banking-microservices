#
# Sen Hồng eKYC SDK native iOS plugin (CoreNFC + AVFoundation/Vision)
#
Pod::Spec.new do |s|
  s.name             = 'ekyc_sdk'
  s.version          = '0.1.0'
  s.summary          = 'Sen Hồng Core Banking eKYC SDK native plugin (NFC + Camera)'
  s.description      = <<-DESC
Sen Hồng Core Banking eKYC SDK native plugin providing CoreNFC CCCD chip reading and AVFoundation/Vision camera liveness pipeline.
                       DESC
  s.homepage         = 'https://senhongbank.vn'
  s.license          = { :type => 'Proprietary' }
  s.author           = { 'Sen Hồng Engineering' => 'engineering@senhongbank.vn' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '16.0'
  s.frameworks       = 'CoreNFC', 'AVFoundation', 'Vision', 'CoreMedia', 'CoreVideo', 'ImageIO', 'Security'

  # Optional macOS Gate pods if OpenSSL C APIs or MLKitFaceDetection are linked explicitly:
  # s.dependency 'OpenSSL-Universal'
  # s.dependency 'GoogleMLKit/FaceDetection', '~> 7.0.0'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386'
  }
  s.swift_version    = '5.0'
end
