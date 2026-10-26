import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_camera.dart';
import '../providers/film_vault_provider.dart';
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
    _nameController = TextEditingController(text: widget.initialCamera?.name ?? '');
    _brandController = TextEditingController(text: widget.initialCamera?.brand ?? '');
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
      final provider = context.read<FilmVaultProvider>();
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
        Navigator.of(context).pop(savedCamera);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.darkSurfaceVariant,
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: AppTheme.amberGold, size: 20),
                const SizedBox(width: 8),
                Text(
                  isEditing ? '已更新相机信息' : '已添加相机：【${savedCamera.name}】',
                  style: const TextStyle(color: AppTheme.textPrimary),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text('保存失败: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialCamera != null;

    return Dialog(
      backgroundColor: AppTheme.darkSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.darkBorder, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. 固定顶部标题行（始终可见，不随滑动而移出视图）
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 16, 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.amberGold.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.camera_alt, color: AppTheme.amberGold, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEditing ? '编辑相机' : '添加我的相机',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          '录入相机后，新卷中可一键点选快捷标签',
                          style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppTheme.textMuted, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            const Divider(color: AppTheme.darkBorder, height: 1),

            // 2. 中间表单滚动区（滑动条仅出现在此区域内部，绝不会碰到或溢出弹窗四个圆角）
            Flexible(
              child: Scrollbar(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 快速点选经典相机
                        const Text(
                          '快速选用经典相机型号：',
                          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _popularSuggestions.map((cam) {
                            final isCurrent = _nameController.text.trim() == cam;
                            return ActionChip(
                              label: Text(cam, style: const TextStyle(fontSize: 11)),
                              backgroundColor: isCurrent ? AppTheme.amberGold : AppTheme.darkSurfaceVariant,
                              labelStyle: TextStyle(
                                color: isCurrent ? Colors.black : AppTheme.textPrimary,
                                fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                              ),
                              side: BorderSide(
                                color: isCurrent ? AppTheme.amberGold : AppTheme.darkBorder,
                              ),
                              onPressed: () => _applySuggestion(cam),
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: 16),

                        // 1. 相机型号输入框
                        const Text(
                          '相机型号 *',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _nameController,
                          style: const TextStyle(color: AppTheme.textPrimary),
                          decoration: InputDecoration(
                            hintText: '如: Leica M6, Nikon FM2, 玛米亚 7',
                            prefixIcon: const Icon(Icons.camera_alt_outlined, color: AppTheme.amberGold, size: 20),
                            suffixIcon: _nameController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 16, color: AppTheme.textMuted),
                                    onPressed: () => setState(() => _nameController.clear()),
                                  )
                                : null,
                          ),
                          onChanged: (_) => setState(() {}),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return '请输入相机型号';
                            return null;
                          },
                        ),

                        const SizedBox(height: 14),

                        // 2. 品牌 (可选)
                        const Text(
                          '品牌厂商 (选填)',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _brandController,
                          style: const TextStyle(color: AppTheme.textPrimary),
                          decoration: const InputDecoration(
                            hintText: '如: 徕卡 / 尼康 / 佳能 / 哈苏',
                            prefixIcon: Icon(Icons.business_outlined, color: AppTheme.amberGold, size: 20),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // 3. 画幅类型 (选填)
                        const Text(
                          '画幅类型 (选填)',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _formatOptions.map((fmt) {
                            final isSelected = _selectedFormat == fmt;
                            return ChoiceChip(
                              label: Text(fmt, style: const TextStyle(fontSize: 11)),
                              selected: isSelected,
                              selectedColor: AppTheme.amberGold,
                              backgroundColor: AppTheme.darkSurfaceVariant,
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.black : AppTheme.textPrimary,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                              side: BorderSide(
                                color: isSelected ? AppTheme.amberGold : AppTheme.darkBorder,
                              ),
                              onSelected: (selected) {
                                setState(() {
                                  _selectedFormat = selected ? fmt : null;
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

            const Divider(color: AppTheme.darkBorder, height: 1),

            // 3. 固定底部按钮栏（始终吸底可见）
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消', style: TextStyle(color: AppTheme.textMuted)),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _submit,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                          )
                        : const Icon(Icons.check, size: 18),
                    label: Text(isEditing ? '保存修改' : '确认添加'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
