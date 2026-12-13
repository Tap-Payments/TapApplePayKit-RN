# @tap-payments/apple-pay-rn

ReactNative wrapper for apple pay button

## Installation

```sh
npm install @tap-payments/apple-pay-rn
```

CocoaPods trunk became read-only in December 2026, so new TapApplePayKit-iOS versions are published to Tap's own spec repo, [Tap-Payments/PodSpecs](https://github.com/Tap-Payments/PodSpecs). Add it at the top of `ios/Podfile` together with trunk (naming any source turns off the default one):

```ruby
source 'https://github.com/Tap-Payments/PodSpecs.git'
source 'https://cdn.cocoapods.org/'
```

```sh
cd ios && pod install --repo-update
```

With these lines CocoaPods installs TapApplePayKit-iOS 1.0.35. Without them it installs 1.0.34, the last version on trunk.

### Expo

Expo regenerates `ios/Podfile` on every prebuild, so add the package's config plugin to `app.json` instead. It adds the two lines for you:

```json
{
  "expo": {
    "plugins": ["@tap-payments/apple-pay-rn"]
  }
}
```

Then run `npx expo prebuild --clean`, or build with EAS. The package has native code, so it needs a [development build](https://docs.expo.dev/develop/development-builds/introduction/), not Expo Go. To leave the Podfile's sources alone, pass `["@tap-payments/apple-pay-rn", { "ios": { "tapSpecsRepo": false } }]`.

### Supported versions

| | Version |
|---|---|
| Native iOS SDK | TapApplePayKit-iOS **1.0.35** through CocoaPods with Tap's spec repo (above), or **1.0.34** from CocoaPods trunk, which became read-only in December 2026. 1.0.35 only raises the declared minimum iOS, so the code is the same. |
| Minimum iOS | 15.0 |
| React Native | 0.76 or later works as is. 0.75 and earlier need the `post_install` below. |
| Tested with | React Native 0.87.1 (example app), Xcode 27.1, iOS 27.0 and iOS 26.5 simulators |

Swift Package Manager is not supported yet: TapApplePayKit-iOS depends on SwiftyRSA, a dynamic framework, which React Native's `spm_dependency` does not link into the app (checked on React Native 0.87.1 and 0.89.0).

React Native 0.76 and later already build every pod for iOS 15.1 or later, so no extra setup is needed.

On React Native 0.75 or earlier, set `platform :ios, '15.0'` in `ios/Podfile` and raise every pod to iOS 15 in `post_install`, after `react_native_post_install(...)`. Otherwise Xcode can fail with `compiling for iOS 13.4, but module 'TapCardVlidatorKit_iOS' has a minimum deployment target of iOS 15.0`:

```ruby
post_install do |installer|
  # ... react_native_post_install(...) ...
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      if config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'].to_f < 15.0
        config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
      end
    end
  end
end
```

### Configure SDK Example


```ts
enum SdkMode {
  production,
  sandbox,
}
```

```ts
enum AllowedCardNetworks {
  VISA = 'VISA',
  AMEX = 'AMEX',
  JCB = 'JCB',
  MADA = 'MADA',
  JAYWAN = 'JAYWAN', // iOS 18.4+
}

enum MerchantCapabilities {
  threeDSecure,
  credit,
  debit,
}
```

```ts
ApplePayConfig = {
  sandboxKey: string;
  productionKey: string;
  countryCode: string;
  transactionCurrency: TapCurrencyCode;
  allowedCardNetworks: AllowedCardNetworks[];
  environmentMode: SdkMode;
  merchantId: string;
  amount: number;
  merchantCapabilities: MerchantCapabilities[];
};
```
## Setup (Prewarm)

Call `setupApplePay` once at app startup to pre-configure the Tap merchant. This avoids a network round-trip on the first payment request.

```ts
import { setupApplePay, SdkMode } from '@tap-payments/apple-pay-rn';

useEffect(() => {
  const init = async () => {
    try {
      const res = await setupApplePay({
        sandboxKey: 'pk_test_XXXXXXXXXXXXXXXXXXXXXXX',
        productionKey: 'pk_live_XXXXXXXXXXXXXXXXXXXXXXX',
        merchantId: 'xxxxxxx',
        environmentMode: SdkMode.sandbox,
      });
      console.log('Setup done, skipped:', res.alreadySetup);
    } catch (err) {
      console.warn('Setup failed:', err);
    }
  };
  init();
}, []);
```

```ts
ApplePaySetupConfig = {
  sandboxKey: string;
  productionKey: string;
  merchantId: string;
  environmentMode: SdkMode;
};
```

- Subsequent calls with the same credentials are no-ops and resolve immediately with `{ alreadySetup: true }`.
- If credentials change, call `setupApplePay` again with the new values.
- This step is optional. If you skip it, the setup network call happens automatically on the first token request (existing behavior).

## Events

### addApplePaySheetPresentedListener

Listen for when the Apple Pay sheet is presented or dismissed.

```ts
import { addApplePaySheetPresentedListener } from '@tap-payments/apple-pay-rn';

useEffect(() => {
  const subscription = addApplePaySheetPresentedListener((event) => {
    console.log('Apple Pay sheet presented:', event.presented);
  });
  return () => subscription.remove();
}, []);
```

- `event.presented` is `true` when the sheet appears and `false` when it is dismissed.
- Returns a subscription object. Call `.remove()` to unsubscribe (e.g. on component unmount).

## Usage

```ts
const init = useCallback(async () => {
    try {
            const config = {
            sandboxKey: 'pk_test_XXXXXXXXXXXXXXXXXXXXXXX',    // public key
            productionKey: 'pk_test_XXXXXXXXXXXXXXXXXXXXXXX', // public key
            countryCode: 'US',
            transactionCurrency: TapCurrencyCode.USD,
            allowedCardNetworks: [AllowedCardNetworks.VISA],
            environmentMode: SdkMode.sandbox,
            merchantId: 'xxxxxxx',
            amount: 23,
            merchantCapabilities: [
              MerchantCapabilities.threeDSecure,
              MerchantCapabilities.credit,
              MerchantCapabilities.debit,
            ],
        };


      let res: AppleToken = await getApplePayToken(config);
      // let res: TapToken = await getTapToken(config);

      console.log("🚀", JSON.stringify(res))
    } catch (error) {
      console.log("🚀", JSON.stringify(error))
    }
  }, []);
```

```ts
    enum ApplePayButtonType {
        appleLogoOnly,
        buyWithApplePa,
        setupApplePay,
        payWithApplePa,
        donateWithApplePay,
        checkoutWithApplePay,
        bookWithApplePay,
        subscribeWithApplePay,
    }

    enum ApplePayButtonStyle {
        Black,
        White,
        WhiteOutline,
        Auto,
    }

    <ApplePay
        style={styles.button}
        onPress={init}
        buttonStyle={ApplePayButtonStyle.Black}
        buttonType={ApplePayButtonType.appleLogoOnly}
        cornerRadius={8}
    />
```

### Props

| Prop | Type | Description |
|------|------|-------------|
| `buttonType` | `ApplePayButtonType` | Visual variant (e.g. *Buy with Apple Pay*, *Setup Apple Pay*) |
| `buttonStyle` | `ApplePayButtonStyle` | Color style: `Black` / `White` / `WhiteOutline` / `Auto` |
| `cornerRadius` | `number` | Button corner radius in points (e.g. `8`) |
| `style` | `ViewStyle` | Container style — sets the button size |
| `onPress` | `() => void` | Tap handler — usually triggers `getApplePayToken` |
