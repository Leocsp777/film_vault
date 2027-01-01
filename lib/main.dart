import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'providers/settings_provider.dart';
import 'providers/vault_provider.dart';
import 'screens/home_screen.dart';
import 'services/photo_import_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storageService = StorageService();
  final photoImportService = PhotoImportService(storageService: storageService);
  final settingsProvider = SettingsProvider(storageService: storageService);
  final vaultProvider = VaultProvider(
    storageService: storageService,
    importService: photoImportService,
    settingsProvider: settingsProvider,
  );

  // 优化图片解码缓存池，防止多图滑动时被频繁驱逐重新解码造成闪烁卡顿
  PaintingBinding.instance.imageCache.maximumSizeBytes = 256 * 1024 * 1024; // 256 MB
  PaintingBinding.instance.imageCache.maximumSize = 2000;

  // 先加载配置（主题/存储路径/排序），再加载胶卷与相机业务数据
  await settingsProvider.initialize();
  await vaultProvider.initialize();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settingsProvider),
        ChangeNotifierProvider.value(value: vaultProvider),
      ],
      child: const FilmVaultApp(),
    ),
  );
}

class FilmVaultApp extends StatelessWidget {
  const FilmVaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 仅监听 SettingsProvider 的界面风格与亮暗模式变化，避免胶卷/相机数据变动触发全局 MaterialApp 重建
    return Selector<SettingsProvider, ({ThemeStyle style, ThemeMode mode})>(
      selector: (_, settings) => (
        style: settings.themeStyle,
        mode: settings.themeMode,
      ),
      builder: (context, state, _) {
        return MaterialApp(
          title: 'FilmVault',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.themeFor(state.style, Brightness.light),
          darkTheme: AppTheme.themeFor(state.style, Brightness.dark),
          themeMode: state.mode,
          themeAnimationDuration: const Duration(milliseconds: 280),
          themeAnimationCurve: const Cubic(0.22, 1, 0.36, 1),
          // 中文本地化支持 (针对系统日期与时间选择器)
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('zh', 'CN'),
            Locale('en', 'US'),
          ],
          home: const HomeScreen(),
        );
      },
    );
  }
}
