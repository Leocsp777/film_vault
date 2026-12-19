import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_camera.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';

/// 添加用户相机弹窗
class AddCameraDialog extends StatefulWidget {
  final UserCamera? initialCamera;

  const AddCameraDialog({super.key, this.initialCamera});

  static Future<UserCamera?> show(BuildContext context, {UserCamera? camera}) {
    return showDialog<UserCamera>(
      context: context,
      barrierDismissible: true,
      builder: (context) => AddCameraDialog(initialCamera: camera),
    );
  }

  @override
  State<AddCameraDialog> createState() => _AddCameraDialogState();
}

class _AddCameraDialogState extends State<AddCameraDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _brandController;
  String? _selectedFormat;
  bool _isSaving = false;

  // 经典相机推荐预设
  static const List<String> _popularSuggestions = [
    'Leica M6',
    'Leica M3',
    'Nikon FM2',
    'Canon AE-1',
    'Olympus OM-1',
    'Olympus μ2',
    'Contax T2',
    'Ricoh GR1s',
    'Minolta X-700',
    'Pentax LX',
    'Pentax 67',
    'Hasselblad 500C/M',
    'Rolleiflex 2.8F',
    'Mamiya 7',
    'Fuji GW690',
  ];

  static const List<String> _formatOptions = [
    '135 旁轴/便携',
    '135 单反',
    '120 中画幅',
    '傻瓜机',
    '半格相机',
    '大画幅/其他',
  ];

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: widget.initialCamera?.name ?? '');
    _brandController =
        TextEditingController(text: widget.initialCamera?.brand ?? '');
    _selectedFormat = widget.initialCamera?.format;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    super.dispose();
  }

  void _applySuggestion(String name) {
    _nameController.text = name;
    // 自动推断品牌
    if (_brandController.text.isEmpty) {
      final firstWord = name.split(' ').first;
      if (['Leica', 'Nikon', 'Canon', 'Olympus', 'Contax', 'Ricoh', 'Minolta', 'Pentax', 'Hasselblad', 'Rolleiflex', 'Mamiya', 'Fuji'].contains(firstWord)) {
        _brandController.text = firstWord;
      }
    }
    // 自动推断画幅
    if (_selectedFormat == null) {
      if (name.contains('67') || name.contains('500') || name.contains('Rolleiflex') || name.contains('Mamiya') || name.contains('690')) {
        _selectedFormat = '120 中画幅';
      } else if (name.contains('μ2') || name.contains('GR1') || name.contains('T2')) {
        _selectedFormat = '傻瓜机';
      } else if (name.contains('M6') || name.contains('M3')) {
        _selectedFormat = '135 旁轴/便携';
      } else {
        _selectedFormat = '135 单反';
      }
    }
    setState(() {});
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final provider = context.read<VaultProvider>();
      final isEditing = widget.initialCamera != null;

      UserCamera savedCamera;
      if (isEditing) {
        savedCamera = widget.initialCamera!.copyWith(
          name: _nameController.text.trim(),
          brand: _brandController.text.trim().isNotEmpty ? _brandController.text.trim() : null,
          format: _selectedFormat,
        );
        await provider.updateCamera(savedCamera);
      } else {
        savedCamera = await provider.addCamera(
          name: _nameController.text.trim(),
          brand: _brandController.text.trim().isNotEmpty ? _brandController.text.trim() : null,
          format: _selectedFormat,
        );
      }

      if (mounted) {
        final colors = AppTheme.of(context);
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop(savedCamera);
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: colors.surfaceElevated,
            content: Row(
              children: [
                Icon(Icons.check_circle, color: colors.success, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    isEditing ? '已更新相机信息' : '已添加相机：【${savedCamera.name}】',
                    style: AppType.base(color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final colors = AppTheme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: colors.danger,
            content: Text(
              '保存失败: $e',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final isEditing = widget.initialCamera != null;
    final isCompact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;
    final desktop = !isCompact;

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xxl,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppBreakpoints.dialogMax,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: AppRadius.lgAll,
            border: Border.all(
              color: colors.borderStrong,
              width: AppStroke.hairline,
            ),
            boxShadow: [colors.shadowFloat],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. 固定顶部标题行（始终可见，不随滑动而移出视图）
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.camera_alt_outlined,
                      color: colors.accentText,
                      size: 22,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditing ? '编辑相机' : '添加我的相机',
                            style: AppType.lg(
                              desktop: desktop,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '录入相机后，新卷中可一键点选快捷标签',
                            style: AppType.sm(
                              desktop: desktop,
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: colors.textMuted, size: 20),
                      tooltip: '关闭',
                      constraints: const BoxConstraints(
                        minWidth: AppBreakpoints.minTouch,
                        minHeight: AppBreakpoints.minTouch,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

              Divider(
                color: colors.border,
                height: AppStroke.hairline,
                thickness: AppStroke.hairline,
              ),

              // 2. 中间表单滚动区（滑动条仅出现在此区域内部，绝不会碰到或溢出弹窗四个圆角）
              Flexible(
                child: Scrollbar(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.lg,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 快速点选经典相机
                          Text(
                            '快速选用经典相机型号：',
                            style: AppType.sm(
                              desktop: desktop,
                              color: colors.textSecondary,
                              fontWeight: AppType.wMedium,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _nameController,
                            builder: (context, val, _) {
                              final currentText = val.text.trim();
                              return Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.sm,
                                children: _popularSuggestions.map((cam) {
                                  return _SelectChip(
                                    label: cam,
                                    selected: currentText == cam,
                                    compact: isCompact,
                                    colors: colors,
                                    onTap: () => _applySuggestion(cam),
                                  );
                                }).toList(),
                              );
                            },
                          ),

                          const SizedBox(height: AppSpacing.lg),

                          // 1. 相机型号输入框
                          Text(
                            '相机型号 *',
                            style: AppType.base(
                              desktop: desktop,
                              color: colors.textPrimary,
                            ).copyWith(fontWeight: AppType.wMedium),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _nameController,
                            builder: (context, val, _) {
                              return TextFormField(
                                controller: _nameController,
                                style: AppType.base(
                                  desktop: desktop,
                                  color: colors.textPrimary,
                                ),
                                decoration: InputDecoration(
                                  hintText: '如: Leica M6, Nikon FM2, 玛米亚 7',
                                  prefixIcon: Icon(
                                    Icons.camera_alt_outlined,
                                    color: colors.accentText,
                                    size: 20,
                                  ),
                                  suffixIcon: val.text.isNotEmpty
                                      ? IconButton(
                                          icon: Icon(
                                            Icons.clear,
                                            size: 16,
                                            color: colors.textMuted,
                                          ),
                                          tooltip: '清空相机型号',
                                          constraints: const BoxConstraints(
                                            minWidth: AppBreakpoints.minTouch,
                                            minHeight: AppBreakpoints.minTouch,
                                          ),
                                          onPressed: () =>
                                              _nameController.clear(),
                                        )
                                      : null,
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return '请输入相机型号';
                                  }
                                  return null;
                                },
                              );
                            },
                          ),

                          const SizedBox(height: AppSpacing.md),

                          // 2. 品牌 (可选)
                          Text(
                            '品牌厂商 (选填)',
                            style: AppType.base(
                              desktop: desktop,
                              color: colors.textPrimary,
                            ).copyWith(fontWeight: AppType.wMedium),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: _brandController,
                            style: AppType.base(
                              desktop: desktop,
                              color: colors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: '如: 徕卡 / 尼康 / 佳能 / 哈苏',
                              prefixIcon: Icon(
                                Icons.business_outlined,
                                color: colors.accentText,
                                size: 20,
                              ),
                            ),
                          ),

                          const SizedBox(height: AppSpacing.md),

                          // 3. 画幅类型 (选填)
                          Text(
                            '画幅类型 (选填)',
                            style: AppType.base(
                              desktop: desktop,
                              color: colors.textPrimary,
                            ).copyWith(fontWeight: AppType.wMedium),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: _formatOptions.map((fmt) {
                              return _SelectChip(
                                label: fmt,
                                selected: _selectedFormat == fmt,
                                compact: isCompact,
                                colors: colors,
                                onTap: () {
                                  setState(() {
                                    _selectedFormat =
                                        _selectedFormat == fmt ? null : fmt;
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              Divider(
                color: colors.border,
                height: AppStroke.hairline,
                thickness: AppStroke.hairline,
              ),

              // 3. 固定底部按钮栏（始终吸底可见）
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, AppBreakpoints.minTouch),
                      ),
                      child: Text(
                        '取消',
                        style: AppType.base(color: colors.textMuted),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    ElevatedButton.icon(
                      onPressed: _isSaving ? null : _submit,
                      icon: _isSaving
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                color: colors.onAccent,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.check, size: 18),
                      label: Text(isEditing ? '保存修改' : '确认添加'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, AppBreakpoints.minTouch),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 4px 锐利圆角选择标签（桌面高 32 / 触控热区 >= 48）
class _SelectChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool compact;
  final AppColors colors;
  final VoidCallback onTap;

  const _SelectChip({
    required this.label,
    required this.selected,
    required this.compact,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.sm);
    final visual = Container(
      height: 32,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: selected ? colors.surface : colors.surfaceVariant,
        borderRadius: radius,
        border: Border.all(
          color: selected ? colors.accent : colors.border,
          width: selected ? 1.5 : AppStroke.hairline,
        ),
      ),
      child: Text(
        label,
        style: AppType.sm(
          desktop: !compact,
          color: selected ? colors.accentText : colors.textPrimary,
          fontWeight: selected ? AppType.wMedium : AppType.wRegular,
        ),
      ),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: compact ? AppBreakpoints.minTouch : 32.0,
          ),
          child: Center(widthFactor: 1, heightFactor: 1, child: visual),
        ),
      ),
    );
  }
}
