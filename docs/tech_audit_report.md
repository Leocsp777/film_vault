# FilmVault 重复造轮子与技术选型专项审计报告

- 审计日期：2026-12-26
- 审计对象：FilmVault（Flutter 3.47.7，五端目标 macOS / Windows / Linux / Android / iOS，Light + Dark 双主题，桌面端绿色便携模式 `FilmVaultData`）
- 审计性质：生产级只读专项审计（全程未修改文件、未执行依赖安装命令）
- 参与角色：TechScout（源码深读与联网核验）、Coder-1（只读模块与依赖摸底）、Chief（裁决提炼）

## 1. 审计范围与信源

- 依赖与构建：`pubspec.yaml`、`pubspec.lock`、`.github/workflows/ci_release.yml`、`android/app/build.gradle.kts`、`package_dmg.sh`。
- 服务层：`lib/services/storage_service.dart`、`vault_backup_service.dart`、`photo_import_service.dart`、`lib/utils/*`、`lib/widgets/film_image.dart`。
- 状态与模型：`lib/providers/*`、`lib/models/*`。
- 交互与 UI：`photo_viewer_screen.dart`、`film_date_picker_dialog.dart`、`new_roll_sheet.dart`、`storage_settings_dialog.dart` 等。
- 联网核验说明：受搜索摘要能力限制，所有第三方库版本号与开源协议来自搜索摘要，**最近发版日期与仓库健康度未逐一核实**，P0 实施前需再做精确核对。

## 2. 总体结论

项目工程克制，**未发现“装了库却又手写一遍”的情况**。核心风险不在乱造轮子，而在两处真实的数据安全隐患（备份恢复的内存峰值与半恢复、元数据并发写入与单世代备份）以及发布链路缺口（iOS 未纳入 CI、Android 默认签名与包名、macOS 未签名公证）。

## 3. P0 落地项（已获批准，分两阶段串行实施）

### 阶段一：元数据持久化串行队列 + 多世代 .bak 轮转 + 报告归档

- 写入串行化：`StorageService` 新增 FIFO 异步串行队列，覆盖 `saveVaultData`、`saveRolls`、`saveCameras`、`loadVaultData`；单次任务失败不会毒化后续任务；入队前对入参列表做快照，避免排队期间内容漂移。
- 多世代备份：保留最新 `vault_metadata.json.bak`（兼容旧版），历史世代命名为 `vault_metadata.bak.<yyyyMMdd_HHmmss_SSS>.json`（UTC，文件名不含 Windows 非法字符）；总上限 3 个世代（`.bak` + 最近 2 份历史）；主文件损坏时按从新到旧尝试全部备份，全部损坏则安全中止且不删除任何文件；仅当现有主文件可完整解析时才轮转备份。
- Windows rename 失败降级为 copy 时输出调试日志，且不删除任何有效备份。
- 影响文件：`lib/services/storage_service.dart`、`test/provider_storage_test.dart`、`docs/tech_audit_report.md`。

### 阶段二：全库 ZIP 备份/恢复流式化与原子切换（已完成）

- 依赖：`archive` 由 3.6.1 升至 `^4.0.0`，实际解析为 **4.8.0**（纯 Dart 编解码，无原生资产/构建钩子；新增传递依赖 `posix 6.5.4` → `ffi`，`ffi` 原已在 lock 中；`posix` 仅被 archive 的 `extractArchiveToDisk` / tar 命令路径引用，本服务未调用，Windows 下不会触发其 libc 加载）。未升级 `file_picker` 及其他依赖。
- 导出：`ZipFileEncoder` 逐张流式写入 `<目标>.zip.tmp`，照片使用 store 模式直写避免压缩缓冲；元数据与多世代备份、临时目录、隐藏项均被过滤；成功后原子替换目标文件，异常时清理 `.zip.tmp`。
- 恢复：`InputFileStream` + `ZipDecoder(verify: true)` 流式打开，`OutputFileStream` 流式解压到同级暂存目录；保留 Zip-Slip 校验、`__MACOSX`/`._` 过滤、元数据校验与跨设备路径重映射。
- 原子切换与回滚：
  - default / portable（独立 `photos` 目录）：旧目录移至 `photos_old_<ts>`，暂存目录 `photos_restore_tmp_<ts>` 重命名为 `photos`，再写元数据；任一步失败自动还原旧目录并清理暂存目录。
  - custom（同目录布局）：不 rename 根目录，仅将原有照片条目移入 `.film_vault_restore_rollback_<ts>`、新照片从 `.film_vault_restore_stage_<ts>` 移入，元数据与 `vault_metadata.*` 多世代备份全程不动；失败时完整移回并清理临时目录。
  - `VaultBackupService.onRestorePhase` 提供测试阶段钩子（`extractEntry` / `afterMoveOld` / `afterMoveNew` / `beforeSaveMetadata` 等），可稳定注入故障验证回滚。
- UI：桌面端先选路径再直接流式导出到目标路径；移动端先用流式导出到临时 zip，再读取临时文件交给 `file_picker` 8.x 的 `saveFile(bytes:)` 并在 finally 清理临时目录；恢复入口改为 `withData: false` 直接传文件路径给 `restoreBackupFromFile`。
- 影响文件：`pubspec.yaml`、`pubspec.lock`、`lib/services/vault_backup_service.dart`、`lib/widgets/storage_settings_dialog.dart`、`test/provider_storage_test.dart`。

## 4. P1 待办项（下一迭代或正式发版前处理）

1. **schemaVersion 校验**：写入时已有 `schemaVersion: 1`，读取与备份恢复均未检查；后续升级字段前需补版本判断，避免旧版误读新格式。
   - 影响面：`lib/services/storage_service.dart`、`lib/services/vault_backup_service.dart`、`lib/models/`。
2. **Windows / Linux HEIC 兼容收口**：导入白名单含 `heic`，但两平台 Flutter 引擎默认不保证原生解码，可能出现“导入成功但显示无法读取”。先实机验证；如不可解码，在两端导入入口移除或提示不支持，暂不引入 libheif 等重型原生依赖。
   - 影响面：`lib/services/photo_import_service.dart`。
3. **移除零引用 `cupertino_icons`**：`lib/` 与 `test/` 内均为 0 处引用。
   - 影响面：`pubspec.yaml`、`pubspec.lock`。
4. **清理仅测试引用的 `FilmVaultProvider`**：222 行门面在 `lib/` 内零调用，仅 `test/provider_storage_test.dart` 使用；将测试迁移到 `VaultProvider` 后删除或明确归档。
5. **CI 与发布链路补缺口**：
   - `.github/workflows/ci_release.yml` 增加 `flutter build ios --no-codesign` 编译校验，补齐五端防线。
   - 正式发版前修正 Android release 的 debug 签名与 `com.example.film_vault` 默认包名（`android/app/build.gradle.kts`）。
   - 明确 macOS DMG 签名与公证策略（当前仅适合自用，公开分发会被 Gatekeeper 拦截）。

## 5. P2 暂缓观察项（避免过度重构）

1. `VaultProvider`（935 行）内部职责拆分（胶卷 CRUD / 相机 CRUD / 照片清理 / 目录迁移），暂不迁移 Riverpod。
2. 自研日期选择器（733 行）是否替换为原生 `CalendarDatePicker`，需先由 Designer 确认“暗房档案风”视觉取舍。
3. Web 残留代码（`kIsWeb` 分支、`*_web.dart`、`web/` 目录）与 `pubspec.yaml` 描述中的 HarmonyOS 字样清理。
4. `package_dmg.sh` 与 CI 内 DMG 打包步骤的重复逻辑合并。
5. `shared_preferences` 未来向 `SharedPreferencesAsync` 迁移的弃用时间表观察。

## 6. 明确保留自研不动项

- 元数据 JSON 方案主体（不换 SQLite，避免 FFI 与五端原生构建风险）。
- 照片导入服务与原生 `ResizeImage` + `cacheWidth` 缩略图方案。
- 灯箱缩放（已基于原生 `InteractiveViewer`，不替换为长期停滞的 `photo_view`）。
- A-Z 字母索引条（约 50 行，贴合胶卷型号库业务）。
- 手写序列化模型（仅 4 个类，不引入 build_runner / json_serializable / freezed）。
- `provider` 状态管理框架本身。

## 7. 需 Reviewer 后续抽查的备注

- 桌面端灯箱：外层 `Listener` 处理滚轮翻页与内层 `InteractiveViewer` 滚轮缩放是否存在手势冲突，需在 macOS / Windows 实机复核一次。
- Windows 下 `rename` 被占用导致降级 `copy` 的路径，建议实机触发一次确认日志与数据完整性。
- Windows / Linux 上 HEIC 照片的真实解码表现（对应 P1-2）。
- Android 正式包名/签名与 iOS 编译任务在正式发版前的落地情况（对应 P1-5）。
