# FilmVault 胶卷档案管理软件

专为胶片摄影爱好者打造的跨平台胶片相机档案与底片管理软件。支持 **macOS、Windows、iOS、Android、HarmonyOS（4.2+ 原生兼容）**。

---

## 🌟 核心功能

1. **主页面与胶卷盒展示 (Home Dashboard)**
   - 瀑布流/网格展示已记录的胶卷盒，采用复古暗房胶片美学风格（包含底片齿孔条、暗盒品牌辨识色）。
   - 每个胶卷卡片直观显示：胶卷型号、画幅规格、相机型号、拍摄日期、结束地点、备注及已导入底片张数。
   - 每个胶卷卡片自带 **【导入照片】** 快捷操作入口。

2. **开启新卷 (Open New Roll)**
   - 点击主页顶栏或悬浮按钮唤起【打开新卷】面板。
   - 完整记录：
     - **胶卷型号**（内置 Kodak Portra、Fuji C200、Ilford HP5+ 等快捷预设，亦可自由输入）。
     - **画幅规格**（支持 135 全画幅、135 半格、120 6x6、120 6x7、120 6x4.5、120 6x9、4x5 大画幅等预设及默认张数提示）。
     - **开始拍摄时间**（集成日期与时间选择器）。
     - **所使用的相机型号**（内置常见旁轴/单反/中画幅预设）。
     - **结束拍摄地点**。
     - **备注栏**（冲洗配方、曝光补偿、测光方式等多行记录）。

3. **双源照片导入 (Dual-source Photo Import)**
   - **本地相册导入**：调用系统相册多选底片翻拍或扫描图。
   - **文件管理导入**：从本地文件夹、底片扫描仪导出目录、外部存储批量选取底片。
   - 自动在应用底片沙盒内安全归档副本，并按帧号（#01, #02...）顺序编号。

4. **底片灯箱与查看器 (Lightbox & Viewer)**
   - 胶卷详情底片网格展示，支持设置单张为封面。
   - 全屏暗房灯箱查看器，支持多点触控缩放（Pinch-to-zoom）、帧号与拍摄时间回溯。

---

## 🚀 跨平台运行与测试指南

### 1. 本地 macOS 运行与调试
```bash
# 获取依赖
flutter pub get

# 运行单元与部件测试
flutter test

# 在 macOS 原生桌面运行
flutter run -d macos
```

### 2. 手机真机与模拟器调试 (Android / iOS / HarmonyOS 4.2+)
- **Android / HarmonyOS 4.2+**：
  手机开启【开发者模式】并打开【USB 调试】，数据线连上电脑后运行：
  ```bash
  flutter devices
  flutter run -d <你的设备ID>
  ```
- **iOS 模拟器**：
  ```bash
  open -a Simulator
  flutter run -d iPhone
  ```

### 3. Windows 平台打包输出 (.exe)
将本项目目录拷贝至 Windows 电脑（注意已安装 Visual Studio 2022 C++ 工作负载及 Flutter SDK）：
```powershell
flutter build windows --release
```
编译生成的 `.exe` 位于 `build\windows\x64\runner\Release\` 目录。

---

## 📁 目录结构

```
film_vault/
├── lib/
│   ├── main.dart                      # 程序入口与本地化配置
│   ├── models/
│   │   ├── film_format.dart           # 画幅规格定义与预设
│   │   ├── film_photo.dart            # 单张底片数据模型
│   │   └── film_roll.dart             # 胶卷档案模型
│   ├── providers/
│   │   └── film_vault_provider.dart   # 业务状态管理
│   ├── screens/
│   │   ├── home_screen.dart           # 主页面（胶卷卡片流与统计）
│   │   ├── new_roll_sheet.dart        # “打开新卷”录入表单
│   │   ├── roll_detail_screen.dart    # 胶卷底片灯箱详情
│   │   └── photo_viewer_screen.dart   # 全屏暗房底片查看器
│   ├── services/
│   │   ├── photo_import_service.dart  # 相册与文件管理器导入处理
│   │   └── storage_service.dart       # 本地跨平台持久化存储
│   ├── theme/
│   │   └── app_theme.dart             # 复古暗房胶片美学主题
│   └── widgets/
│       ├── film_card.dart             # 主页胶卷暗盒卡片
│       ├── film_sprocket_bar.dart     # 仿底片齿孔条
│       └── import_source_dialog.dart  # 导入照片来源选择弹窗
└── test/
    ├── film_models_test.dart          # 领域模型与序列化测试
    ├── provider_storage_test.dart     # 状态管理与持久化测试
    └── widget_test.dart               # 主页与打开新卷交互测试
```
