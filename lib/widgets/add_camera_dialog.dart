import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_camera.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import 'glass/glass_surface.dart';

/// 添加 / 编辑用户相机弹窗：
/// - >=720px（桌面 / 平板）：居中弹窗（maxWidth 500、rLg）
/// - <720px（移动）：底部抽屉（顶部 rLg 圆角）
///
/// 全量迁移至 [FilmVaultTokens]，提供 11 个主流相机品牌胶囊 + 自定义手输 + 机身型号 + 画幅胶囊。
class AddCameraDialog extends StatefulWidget {
  final UserCamera? initialCamera;

  const AddCameraDialog({super.key, this.initialCamera});

  static const double dialogBreakpoint = 720.0;

  static Future<UserCamera?> show(BuildContext context, {UserCamera? camera}) {
    final tokens = FilmVaultTokens.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < dialogBreakpoint;
    if (isCompact) {
      return showModalBottomSheet<UserCamera>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: tokens.isLiquidGlass ? tokens.bgScrim : null,
        elevation: 0,
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: AddCameraDialog(initialCamera: camera),
        ),
      );
    }
    return showDialog<UserCamera>(
      context: context,
      barrierDismissible: true,
      barrierColor: FilmVaultTokens.of(context).bgScrim,
      builder: (context) => AddCameraDialog(initialCamera: camera),
    );
  }

  @override
  State<AddCameraDialog> createState() => _AddCameraDialogState();
}

class _AddCameraDialogState extends State<AddCameraDialog> {
  static const List<String> _brandPresets = [
    'Leica',
    'Nikon',
    'Canon',
    'Contax',
    'Pentax',
    'Hasselblad',
    'Mamiya',
    'Olympus',
    'Rollei',
    'Fujifilm',
    'Minolta',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _brandController;
  String? _selectedFormat;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: widget.initialCamera?.name ?? '');
    _brandController =
        TextEditingController(text: widget.initialCamera?.brand ?? '');
    // 历史画幅（含已下线的「傻瓜机」）映射至现行 3 项之一，避免编辑丢值
    _selectedFormat = UserCamera.toDialogFormat(widget.initialCamera?.format);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    super.dispose();
  }

  void _toggleBrand(String name) {
    final current = _brandController.text.trim().toLowerCase();
    setState(() {
      _brandController.text = current == name.toLowerCase() ? '' : name;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final provider = context.read<VaultProvider>();
      final isEditing = widget.initialCamera != null;
      final brandText = _brandController.text.trim();

      UserCamera savedCamera;
      if (isEditing) {
        savedCamera = widget.initialCamera!.copyWith(
          name: _nameController.text.trim(),
          brand: brandText.isNotEmpty ? brandText : null,
          format: _selectedFormat,
        );
        await provider.updateCamera(savedCamera);
      } else {
        savedCamera = await provider.addCamera(
          name: _nameController.text.trim(),
          brand: brandText.isNotEmpty ? brandText : null,
          format: _selectedFormat,
        );
      }

      if (mounted) {
        final tokens = FilmVaultTokens.of(context);
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop(savedCamera);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            elevation: 0,
            backgroundColor: tokens.bgSurfaceElevated,
            shape: RoundedRectangleBorder(
              borderRadius: FilmVaultRadii.mdAll,
              side: BorderSide(color: tokens.borderDefault, width: 1),
            ),
            content: Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  color: tokens.statusShooting,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isEditing ? '已更新相机信息' : '已添加相机：【${savedCamera.name}】',
                    style: FilmVaultType.body(
                      desktop: true,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final tokens = FilmVaultTokens.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            elevation: 0,
            backgroundColor: tokens.danger,
            shape: const RoundedRectangleBorder(
              borderRadius: FilmVaultRadii.mdAll,
            ),
            content: Text(
              '保存失败: $e',
              style: FilmVaultType.body(
                desktop: true,
                color: tokens.textOnAccent,
              ),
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
    final tokens = FilmVaultTokens.of(context);
    final isEditing = widget.initialCamera != null;
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < AddCameraDialog.dialogBreakpoint;
    final liquid = tokens.isLiquidGlass;
    final panel = Material(
      type: MaterialType.transparency,
      child: _buildPanel(tokens, isEditing: isEditing, isCompact: isCompact),
    );

    if (isCompact) {
      return SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: media.size.height * 0.92),
          child: liquid
              ? GlassSurface(
                  key: const ValueKey('add_camera_sheet'),
                  tier: GlassTier.modal,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(tokens.glass.radiusModal),
                  ),
                  child: panel,
                )
              : Container(
                  key: const ValueKey('add_camera_sheet'),
                  decoration: BoxDecoration(
                    color: tokens.bgSurfaceElevated,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(FilmVaultRadii.rLg),
                    ),
                    border: Border(
                      top: BorderSide(color: tokens.borderDefault, width: 1),
                    ),
                    boxShadow: tokens.modalShadow,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: panel,
                ),
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 500,
          maxHeight: media.size.height * 0.86,
        ),
        child: liquid
            ? GlassSurface(
                key: const ValueKey('add_camera_dialog'),
                tier: GlassTier.modal,
                borderRadius: BorderRadius.circular(tokens.glass.radiusModal),
                child: panel,
              )
            : Container(
                key: const ValueKey('add_camera_dialog'),
                decoration: BoxDecoration(
                  color: tokens.bgSurfaceElevated,
                  borderRadius: FilmVaultRadii.lgAll,
                  border: Border.all(color: tokens.borderDefault, width: 1),
                  boxShadow: tokens.modalShadow,
                ),
                clipBehavior: Clip.antiAlias,
                child: panel,
              ),
      ),
    );
  }

  Widget _buildPanel(
    FilmVaultTokens tokens, {
    required bool isEditing,
    required bool isCompact,
  }) {
    final divider = BorderSide(color: tokens.borderSubtle, width: 1);
    final desktop = !isCompact;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isCompact)
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(
                color: tokens.borderDefault,
                borderRadius: FilmVaultRadii.fullAll,
              ),
            ),
          ),
        // 标题栏
        Container(
          constraints: BoxConstraints(minHeight: isCompact ? 56 : 52),
          padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
          decoration: BoxDecoration(border: Border(bottom: divider)),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: tokens.accentSoft,
                  borderRadius: FilmVaultRadii.xsAll,
                ),
                child: Icon(
                  Icons.photo_camera_outlined,
                  size: 16,
                  color: tokens.accentText,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isEditing ? '编辑相机' : '添加相机机身',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FilmVaultType.pageTitle(
                    desktop: desktop,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                tooltip: '关闭',
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(FilmVaultSpacing.minTouch),
                  maximumSize: const Size.square(FilmVaultSpacing.minTouch),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
        // 正文表单
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildBrandGroup(tokens, isCompact: isCompact),
                  const SizedBox(height: 18),
                  _buildModelGroup(tokens, isCompact: isCompact),
                  const SizedBox(height: 18),
                  _buildFormatGroup(tokens, isCompact: isCompact),
                ],
              ),
            ),
          ),
        ),
        // 底部操作栏
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(border: Border(top: divider)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  minimumSize: Size(0, isCompact ? FilmVaultSpacing.minTouch : 36),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  foregroundColor: tokens.textSecondary,
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(tokens.glass.radiusControl),
                  ),
                ),
                child: Text(
                  '取消',
                  style: FilmVaultType.body(
                    desktop: desktop,
                    color: tokens.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _isSaving ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: tokens.accentBg,
                  foregroundColor: tokens.textOnAccent,
                  disabledBackgroundColor:
                      tokens.accentBg.withValues(alpha: 0.5),
                  disabledForegroundColor: tokens.textOnAccent,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  minimumSize: Size(0, isCompact ? FilmVaultSpacing.minTouch : 36),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(tokens.glass.radiusControl),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
                child: _isSaving
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          color: tokens.textOnAccent,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(isEditing ? '保存修改' : '保存机身'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLabel(FilmVaultTokens tokens, String text) {
    return Text(
      text,
      style: FilmVaultType.caption(color: tokens.textSecondary).copyWith(
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildBrandGroup(FilmVaultTokens tokens, {required bool isCompact}) {
    final currentBrand = _brandController.text.trim().toLowerCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '品牌'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _brandPresets.map((brand) {
            return _CameraSelectPill(
              label: brand,
              selected: currentBrand == brand.toLowerCase(),
              compact: isCompact,
              tokens: tokens,
              onTap: () => _toggleBrand(brand),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        TextFormField(
          key: const ValueKey('camera_brand_input'),
          controller: _brandController,
          onChanged: (_) => setState(() {}),
          style: FilmVaultType.body(
            desktop: !isCompact,
            color: tokens.textPrimary,
          ),
          decoration: _inputDecoration(
            tokens,
            hint: '或输入自定义品牌（选填）',
            isCompact: isCompact,
          ),
        ),
      ],
    );
  }

  Widget _buildModelGroup(FilmVaultTokens tokens, {required bool isCompact}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '机身型号 *'),
        const SizedBox(height: 8),
        TextFormField(
          key: const ValueKey('camera_name_input'),
          controller: _nameController,
          style: FilmVaultType.body(
            desktop: !isCompact,
            color: tokens.textPrimary,
          ),
          decoration: _inputDecoration(
            tokens,
            hint: '例如：Nikon FM2n、Leica M6',
            isCompact: isCompact,
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return '请输入相机型号';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildFormatGroup(FilmVaultTokens tokens, {required bool isCompact}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '画幅格式（选填）'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: UserCamera.formatOptions.map((fmt) {
            return _CameraSelectPill(
              label: fmt,
              selected: _selectedFormat == fmt,
              compact: isCompact,
              tokens: tokens,
              onTap: () {
                setState(() {
                  _selectedFormat = _selectedFormat == fmt ? null : fmt;
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(
    FilmVaultTokens tokens, {
    required String hint,
    required bool isCompact,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: FilmVaultType.body(
        desktop: !isCompact,
        color: tokens.textTertiary,
      ),
      hintMaxLines: 1,
      filled: true,
      fillColor: tokens.bgSurfaceSubtle,
      isDense: true,
      contentPadding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: isCompact ? 12 : 10,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.glass.radiusControl),
        borderSide: BorderSide(color: tokens.borderSubtle, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.glass.radiusControl),
        borderSide: BorderSide(color: tokens.accentBg, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.glass.radiusControl),
        borderSide: BorderSide(color: tokens.danger, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.glass.radiusControl),
        borderSide: BorderSide(color: tokens.danger, width: 1.5),
      ),
    );
  }
}

class _CameraSelectPill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool compact;
  final FilmVaultTokens tokens;
  final VoidCallback onTap;

  const _CameraSelectPill({
    required this.label,
    required this.selected,
    required this.compact,
    required this.tokens,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final visualHeight = compact ? 38.0 : 30.0;
    final pillRadius = BorderRadius.circular(tokens.glass.radiusControl);
    return Material(
      color: selected ? tokens.accentSoft : tokens.bgSurfaceSubtle,
      borderRadius: pillRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: pillRadius,
        hoverColor: tokens.bgSurfaceHover,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: compact ? FilmVaultSpacing.minTouch : visualHeight,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: pillRadius,
              border: Border.all(
                color: selected ? tokens.accentBg : tokens.borderSubtle,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FilmVaultType.caption(
                  color: selected ? tokens.accentText : tokens.textSecondary,
                ).copyWith(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
