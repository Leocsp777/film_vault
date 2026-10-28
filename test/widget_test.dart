import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:film_vault/providers/film_vault_provider.dart';
import 'package:film_vault/screens/home_screen.dart';
import 'package:film_vault/services/storage_service.dart';
import 'package:film_vault/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late StorageService storageService;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async {
        return '.';
      },
    );
    SharedPreferences.setMockInitialValues({});
    storageService = StorageService();
  });

  testWidgets('HomeScreen displays Open New Roll button and opens NewRollSheet', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = FilmVaultProvider(storageService: storageService);
    await provider.initialize();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: provider),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 验证初始状态：存在“打开新卷”按钮与空状态提示
    expect(find.text('打开新卷'), findsWidgets);
    expect(find.text('还没有开启任何胶卷'), findsOneWidget);

    // 点击“打开新卷”
    await tester.tap(find.text('打开新卷').first);
    await tester.pumpAndSettle();

    // 验证弹出的表单包含所有用户要求的必填字段
    expect(find.text('胶卷型号 *'), findsOneWidget);
    expect(find.text('画幅规格 *'), findsOneWidget);
    expect(find.text('开始拍摄时间 *'), findsOneWidget);
    expect(find.text('相机型号 *'), findsOneWidget);
    expect(find.text('拍摄地点'), findsOneWidget);
    expect(find.text('备注栏'), findsOneWidget);
  });
}
