# Using more than one Tap package

Use one route for all of Tap's React Native packages in the app. `card-react-native`, `checkout-react-native` and `@tap-payments/apple-pay-rn` share iOS libraries: all three use `TapCardVlidatorKit-iOS`, and Card-iOS and Checkout-IOS also share `TapSwiftEntryKit`, `SharedDataModels-iOS`, `TapCardScannerWebWrapper-iOS` and `TapFontKit-iOS`.

- **All on CocoaPods** (the default): nothing to set.
- **All on Swift Package Manager:** set `CARD_IOS_SPM`, `CHECKOUT_IOS_SPM` and `APPLE_PAY_IOS_SPM` for the packages the app uses (Expo: `"ios": { "spm": true }` on each plugin). Each package ships `ios/tap_spm.rb`, which then links the shared Swift packages once, from one of the pods, after your Podfile's `post_install`. Works with static libraries (React Native's default), `USE_FRAMEWORKS=static` and `USE_FRAMEWORKS=dynamic`; with dynamic frameworks the other Tap pods link the framework that holds the shared packages.
- **A mix** puts the shared libraries in the app twice; `pod install` warns with a `[Tap]` line.
