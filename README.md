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
| Native iOS SDK | TapApplePayKit-iOS **1.0.35** from @tap-payments/apple-pay-rn 1.0.39, with CocoaPods from Tap's spec repo (see [Installation](#installation)) or with Swift Package Manager (see [Swift Package Manager](#swift-package-manager)). CocoaPods trunk, which became read-only in December 2026, stops at **1.0.34**. |
| Minimum iOS | 15.0 |
| React Native | 0.80 or later, with CocoaPods or `APPLE_PAY_IOS_SPM`. |
| Tested with | React Native 0.80.3, 0.82.1, 0.84.1, 0.88.2 and 0.89.0 and Expo SDK 54, 57 and 58, with CocoaPods and with `APPLE_PAY_IOS_SPM=1`, alone and together with the other Tap packages, on Xcode 27.1; run on the iOS 27.0 and 18.5 simulators. Details: https://claude.ai/artifact/Fr32bT5n1YCAPxnx5rz7sx |

### Swift Package Manager

To take TapApplePayKit-iOS 1.0.35 from its Swift package instead of CocoaPods, set `APPLE_PAY_IOS_SPM`:

```sh
cd ios && APPLE_PAY_IOS_SPM=1 pod install
```

With Expo, use the plugin option instead: `["@tap-payments/apple-pay-rn", { "ios": { "spm": true } }]`.

The podspec then uses React Native's `spm_dependency` to add the `TapApplePayKit_iOS` product of `https://github.com/Tap-Payments/TapApplePayKit-iOS.git` (exact version 1.0.35) to the Pods project. 1.0.35 takes CommonDataModelsKit-iOS 1.0.151 and TapNetworkKit-iOS 1.0.19, which no longer use SwiftyRSA, a dynamic framework that `spm_dependency` didn't add to the app.

- The variable is read on every `pod install`. To keep it, set `ENV['APPLE_PAY_IOS_SPM'] = '1'` at the top of your Podfile.
- Switching between CocoaPods and SPM needs a fresh `pod install`.

> [!IMPORTANT]
> Use one route for all of Tap's React Native packages in the app. `card-react-native`, `checkout-react-native` and `@tap-payments/apple-pay-rn` share iOS libraries: all three use `TapCardVlidatorKit-iOS`, and Card-iOS and Checkout-IOS also share `TapSwiftEntryKit`, `SharedDataModels-iOS`, `TapCardScannerWebWrapper-iOS` and `TapFontKit-iOS`.
>
> - **All on CocoaPods** (the default): nothing to set.
> - **All on Swift Package Manager:** set `CARD_IOS_SPM`, `CHECKOUT_IOS_SPM` and `APPLE_PAY_IOS_SPM` for the packages the app uses (Expo: `"ios": { "spm": true }` on each plugin). Each package ships `ios/tap_spm.rb`, which then links the shared Swift packages once, from one of the pods, after your Podfile's `post_install`. Works with static libraries (React Native's default), `USE_FRAMEWORKS=static` and `USE_FRAMEWORKS=dynamic`; with dynamic frameworks the other Tap pods link the framework that holds the shared packages.
> - **A mix** puts the shared libraries in the app twice; `pod install` warns with a `[Tap]` line.


> [!NOTE]
> **Xcode 27 with React Native before 0.84.** React Native's own `fmt` pod doesn't compile in C++20
> with Xcode 27 ("call to consteval function fmt::basic_format_string … is not a constant
> expression"), with or without Tap's packages (seen on 0.80 and 0.82). Build it as C++17 in
> your Podfile's `post_install`, after `react_native_post_install(...)`:
>
> ```ruby
> installer.pods_project.targets.each do |target|
>   next unless target.name == 'fmt'
>   target.build_configurations.each { |c| c.build_settings['CLANG_CXX_LANGUAGE_STANDARD'] = 'c++17' }
> end
> ```
>
> React Native 0.84 and later use prebuilt dependencies by default, so there is no `fmt` pod to fix.
> The snippet changes nothing where there is none.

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
