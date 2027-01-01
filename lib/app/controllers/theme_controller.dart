/// Single canonical import for the app's reactive theme controller and
/// dynamic theme tokens.
///
/// The active implementation lives in `lib/constants/dynamic_theme.dart` and
/// is registered globally in `main.dart`. Re-exporting here avoids duplicate
/// `ThemeController` definitions while keeping every existing import valid.
export 'package:foduu_ecommerce/constants/dynamic_theme.dart'
    show
        AppThemeColors,
        DefaultThemeColors,
        DynamicThemeManager,
        ThemeColorExtension,
        ThemeController;
