# Xcode 27 with React Native before 0.84

React Native's own `fmt` pod doesn't compile in C++20
with Xcode 27 ("call to consteval function fmt::basic_format_string … is not a constant
expression"), with or without Tap's packages (seen on 0.80 and 0.82). Build it as C++17 in
your Podfile's `post_install`, after `react_native_post_install(...)`:

```ruby
installer.pods_project.targets.each do |target|
  next unless target.name == 'fmt'
  target.build_configurations.each { |c| c.build_settings['CLANG_CXX_LANGUAGE_STANDARD'] = 'c++17' }
end
```

React Native 0.84 and later use prebuilt dependencies by default, so there is no `fmt` pod to fix.
The snippet changes nothing where there is none.
