// Serves /.well-known/assetlinks.json (via the rewrite in vercel.json) so
// Android can verify the Castiron App Link https://castironapp.vercel.app/join.
// Fingerprint below is the locally built APKs' cert (debug-signed fallback,
// see android/app/build.gradle.kts). ADD the release keystore fingerprint
// here before publishing CI-signed release APKs, or verified links will
// only open locally built installs.
const SHA256_CERT_FINGERPRINTS = [
  '1a:73:6d:2f:a7:b8:04:6f:64:a5:32:f2:e5:3e:55:6e:70:c6:e2:b7:44:80:86:fd:2a:88:07:8d:f7:44:be:f3',
];

module.exports = function handler(req, res) {
  res.setHeader('Content-Type', 'application/json');
  res.setHeader('Cache-Control', 'public, max-age=3600');
  return res.status(200).json([
    {
      relation: ['delegate_permission/common.handle_all_urls'],
      target: {
        namespace: 'android_app',
        package_name: 'com.hoid.castiron',
        sha256_cert_fingerprints: SHA256_CERT_FINGERPRINTS,
      },
    },
  ]);
};
