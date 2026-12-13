/**
 * Expo config plugin for @tap-payments/apple-pay-rn. Add it to app.json / app.config.js:
 *
 *   "plugins": ["@tap-payments/apple-pay-rn"]
 *   "plugins": [["@tap-payments/apple-pay-rn", { "ios": { "spm": true } }]]
 *
 * - iOS: adds Tap's CocoaPods spec repo to the generated Podfile. CocoaPods trunk became read-only
 *   in December 2026, so newer TapApplePayKit-iOS versions are published to
 *   https://github.com/Tap-Payments/PodSpecs (see README "Installation").
 *   `ios.tapSpecsRepo: false` leaves the Podfile's sources alone.
 * - iOS: `ios.spm: true` takes TapApplePayKit-iOS from its Swift package instead of CocoaPods (sets
 *   APPLE_PAY_IOS_SPM in the Podfile).
 */

// Resolve expo from the app being built (the Expo CLI runs in it), not from this package, which
// does not depend on expo.
const { withPodfile } = require(
  require.resolve('expo/config-plugins', { paths: [process.cwd(), __dirname] })
);

const TAP_SPECS_REPO = 'https://github.com/Tap-Payments/PodSpecs.git';
// Naming any source turns off the default one, so CocoaPods trunk is listed too.
const TRUNK = 'https://cdn.cocoapods.org/';
const SPM_LINE = "ENV['APPLE_PAY_IOS_SPM'] = '1'";

function withTapSpecsRepo(config, repo) {
  return withPodfile(config, (mod) => {
    const missing = [repo, TRUNK].filter(
      (url) => !mod.modResults.contents.includes(url)
    );
    if (missing.length > 0) {
      const lines = missing.map((url) => `source '${url}'`).join('\n');
      mod.modResults.contents = `${lines}\n${mod.modResults.contents}`;
    }
    return mod;
  });
}

function withSPM(config) {
  return withPodfile(config, (mod) => {
    if (!mod.modResults.contents.includes(SPM_LINE)) {
      mod.modResults.contents = `${SPM_LINE}\n${mod.modResults.contents}`;
    }
    return mod;
  });
}

module.exports = function withTapApplePay(config, options = {}) {
  const repo = options.ios?.tapSpecsRepo ?? TAP_SPECS_REPO;
  if (repo) config = withTapSpecsRepo(config, repo);
  if (options.ios?.spm) config = withSPM(config);
  return config;
};
