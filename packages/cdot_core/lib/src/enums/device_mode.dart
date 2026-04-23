/// How the device presents itself to the end user.
///
/// `agent` is the standard companion experience (full Android launcher stays
/// stock Android; the MDM app is one icon among many). `kioskSingle` and
/// `kioskMulti` replace the home screen with our launcher; `webKiosk` pins
/// the device to a single whitelisted URL.
enum DeviceMode {
  agent,
  kioskSingle,
  kioskMulti,
  webKiosk,
  locked,
}
