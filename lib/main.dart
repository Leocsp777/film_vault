import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'providers/film_vault_provider.dart';
import 'screens/home_screen.dart';
import 'services/photo_import_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storageService = StorageService();
  final photoImportService = PhotoImportService(storageService: storageService);
  final filmProvider = FilmVaultProvider(
    storageService: storageService,
    importService: photoImportService,
  );

  // 优化图片解码缓存池，防止多图滑动时被频繁驱逐重新解码造成闪烁卡顿
  PaintingBinding.instance.imageCache.maximumSizeBytes = 256 * 1024 * 1024; // 256 MB
  PaintingBinding.instance.imageCache.maximumSize = 2000;

  // 初始化加载本地历史记录
  await filmProvider.initialize();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: filmProvider),
      ],
      child: const FilmVaultApp(),
    ),
  );
}

class FilmVaultApp extends StatelessWidget {
  const FilmVaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<FilmVaultProvider>(
      builder: (context, provider, _) {
        return MaterialApp(
          title: 'FilmVault 胶卷档案',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: provider.themeMode,
          builder: (context, child) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            AppTheme.updateMode(isDark);
            return child!;
          },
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
