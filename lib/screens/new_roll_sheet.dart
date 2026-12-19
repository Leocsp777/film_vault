import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/film_format.dart';
import '../models/film_roll.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/add_camera_dialog.dart';
import '../widgets/film_date_picker_dialog.dart';
import '../widgets/film_negative_icon.dart';

class NewRollSheet extends StatefulWidget {
  final String? initialCameraModel;
  final FilmRoll? roll;

  const NewRollSheet({
    super.key,
    this.initialCameraModel,
    this.roll,
  });

  static Future<void> show(
    BuildContext context, {
    String? initialCameraModel,
    FilmRoll? roll,
  }) {
    final isCompact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;

    // 移动端（<720）：底部抽屉
    if (isCompact) {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        builder: (context) => NewRollSheet(
          initialCameraModel: initialCameraModel,
          roll: roll,
        ),
      );
    }

    // 平板 / 桌面（>=720）：居中弹窗
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) => NewRollSheet(
        initialCameraModel: initialCameraModel,
        roll: roll,
      ),
    );
  }

  @override
  State<NewRollSheet> createState() => _NewRollSheetState();
}

class _NewRollSheetState extends State<NewRollSheet> {
  final _formKey = GlobalKey<FormState>();

  final _filmStockController = TextEditingController();
  final _cameraController = TextEditingController();
  final _locationController = TextEditingController();
  final _scannerController = TextEditingController();
  final _filmLabController = TextEditingController();
  final _notesController = TextEditingController();

  String _selectedFormatId = '135_full';
  RollStatus _selectedStatus = RollStatus.shooting;
  DateTime _startDate = DateTime.now();
  bool _isSubmitting = false;

  // 1. 全球在产在售主流及小众胶卷型号数据库（按名称首字母 A-Z 严格排序）
  static final List<String> _mainstreamFilmStocks = [
    // --- A ---
    'Adox CHS 100 II',
    'Adox CMS 20 II Pro',
    'Adox Color Mission 200',
    'Adox HR-50',
    'Adox Scala 50',
    'Adox Scala 160',
    'Adox Silvermax 100',
    'AgfaPhoto APX 100',
    'AgfaPhoto APX 400',
    'Amber 100',
    'Amber 400',
    'Amber 800',
    'Amber D400',
    'Amber T800',
    'Astrum Foto 100',
    'Astrum Foto 200',
    'Astrum Foto 400',

    // --- B ---
    'Bergger Pancro 400',

    // --- C ---
    'Candido 200',
    'Candido 400',
    'Candido 800',
    'CatLABS X FILM 80',
    'CatLABS X FILM 320',
    'CineStill 50D',
    'CineStill 400D',
    'CineStill 800T',
    'CineStill BwXX 5444',

    // --- D ---
    'Dubblefilm Cinema 800',
    'Dubblefilm Daily B&W 400',
    'Dubblefilm Daily Color 400',

    // --- F ---
    'Film Ferrania Orto 50',
    'Film Ferrania P30 80',
    'Film Ferrania P33 160',
    'Film Washi "A" 12',
    'Film Washi "D" 500',
    'Film Washi "F" 100',
    'Film Washi "S" 50',
    'Film Washi "V" 100',
    'Film Washi "W" 25',
    'Film Washi "Z" 400',
    'Foma Fomapan R 100',
    'Fomapan 100 Classic',
    'Fomapan 200 Creative',
    'Fomapan 400 Action',
    'Fomapan Retropan 320 Soft',
    'Fujifilm 200',
    'Fujifilm 400',
    'Fujifilm Fujicolor 100',
    'Fujifilm Neopan 100 Acros II',
    'Fujifilm Provia 100F',
    'Fujifilm Superia Premium 400',
    'Fujifilm Velvia 50',
    'Fujifilm Velvia 100',

    // --- H ---
    'Harman Direct Positive',
    'Harman Phoenix 200',

    // --- I ---
    'Ilford Delta 100 Professional',
    'Ilford Delta 400 Professional',
    'Ilford Delta 3200 Professional',
    'Ilford FP4 Plus 125',
    'Ilford HP5 Plus 400',
    'Ilford Ortho Plus 80',
    'Ilford Pan 100',
    'Ilford Pan 400',
    'Ilford Pan F Plus 50',
    'Ilford SFX 200',
    'Ilford XP2 Super 400',

    // --- J ---
    'JCH StreetPan 400',

    // --- K ---
    'Kentmere Pan 100',
    'Kentmere Pan 400',
    'Kodak ColorPlus 200',
    'Kodak Eastman Double-X 5222',
    'Kodak Ektachrome E100',
    'Kodak Ektar 100',
    'Kodak Gold 200',
    'Kodak Portra 160',
    'Kodak Portra 400',
    'Kodak Portra 800',
    'Kodak Pro Image 100',
    'Kodak T-Max 100',
    'Kodak T-Max 400',
    'Kodak T-Max P3200',
    'Kodak Tri-X 400',
    'Kodak UltraMax 400',
    'Kodak Vision3 50D (5203)',
    'Kodak Vision3 200T (5213)',
    'Kodak Vision3 250D (5207)',
    'Kodak Vision3 500T (5219)',
    'Kosmo Foto Agent Shadow 400',
    'Kosmo Foto Mono 100',

    // --- L ---
    'Lomography Babylon Kino B&W 13',
    'Lomography Berlin Kino B&W 400',
    'Lomography Color Negative 100',
    'Lomography Color Negative 400',
    'Lomography Color Negative 800',
    'Lomography Earl Grey B&W 100',
    'Lomography Fantôme Kino B&W 8',
    'Lomography Lady Grey B&W 400',
    'Lomography LomoChrome Color \'92 400',
    'Lomography LomoChrome Metropolis XR 100-400',
    'Lomography LomoChrome Purple XR 100-400',
    'Lomography LomoChrome Turquoise XR 100-400',
    'Lomography Potsdam Kino B&W 100',
    'Lucky 200',
    'Lucky SHD 100',
    'Lucky SHD 400',

    // --- O ---
    'ORWO UN54',
    'ORWO Wolfen NC400',
    'ORWO Wolfen NC500',
    'ORWO Wolfen NP100',
    'ORWO Wolfen NP400',

    // --- R ---
    'Rollei Blackbird 100',
    'Rollei Infrared 400',
    'Rollei Ortho 25 Plus',
    'Rollei Paul & Reinhold 640',
    'Rollei Retro 80S',
    'Rollei Retro 400S',
    'Rollei RPX 25',
    'Rollei RPX 100',
    'Rollei RPX 400',
    'Rollei Superpan 200',

    // --- S ---
    'Santa Color 100',
    'Shanghai GP3 100',
    'Shanghai GP3 400',
    'Shanghai Shenguang 400',
    'Silberra Color 100',
    'Silberra Pan 100',
    'Silberra Pan 160',
    'Silberra U400',
  ]..sort((a, b) => a.compareTo(b));

  Future<void> _openFilmStockPicker() async {
    final picked = await _FilmStockPickerSheet.show(
      context,
      filmStocks: _mainstreamFilmStocks,
      initialQuery: _filmStockController.text.trim(),
    );
    if (picked != null && mounted) {
      _filmStockController.text = picked;
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.roll != null) {
      final roll = widget.roll!;
      _filmStockController.text = roll.filmStock;
      _selectedFormatId = roll.formatId;
      _selectedStatus = roll.status;
      _startDate = roll.startDate;
      _cameraController.text = roll.cameraModel;
      _locationController.text = roll.endLocation;
      _scannerController.text = roll.scanner;
      _filmLabController.text = roll.filmLab;
      _notesController.text = roll.notes;
    } else if (widget.initialCameraModel != null &&
        widget.initialCameraModel!.isNotEmpty) {
      _cameraController.text = widget.initialCameraModel!;
    }
  }

  // 2. 常用备注/冲洗与拍摄参数预设 (点击可快速追加至备注框)
  final List<String> _notesPresets = [
    'C-41 冲洗',
    'ECN-2 冲洗',
    'E-6 冲洗',
    '迫冲 +1 档',
    '迫冲 +2 档',
    '减冲 -1 档',
    '柯达 D-76 显影',
    '依尔福 ID-11',
    'Rodinal 1:50 稀释',
  ];

  // 3. 常见底片扫描仪预设型号 (点击可一键点选)
  final List<String> _scannerPresets = [
    'Noritsu HS-1800',
    'Fuji Frontier SP-3000',
    'Fuji Frontier SP-500',
    'Epson Perfection V850 Pro',
    'Nikon Coolscan 5000 ED',
    'Hasselblad Flextight X5',
    '数码翻拍 (Camera Scan)',
  ];

  @override
  void dispose() {
    _filmStockController.dispose();
    _cameraController.dispose();
    _locationController.dispose();
    _scannerController.dispose();
    _filmLabController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await FilmDatePickerDialog.show(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(1900, 1, 1),
      lastDate: DateTime(2099, 12, 31),
    );

    if (picked != null) {
      setState(() {
        _startDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  /// 追加备注标签内容
  void _appendNoteTag(String tag) {
    final current = _notesController.text.trim();
    if (current.isEmpty) {
      _notesController.text = tag;
    } else {
      if (!current.contains(tag)) {
        _notesController.text = '$current；$tag';
      }
    }
    setState(() {});
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final provider = context.read<VaultProvider>();
      final colors = AppTheme.of(context);
      if (widget.roll != null) {
        final updatedRoll = widget.roll!.copyWith(
          filmStock: _filmStockController.text.trim(),
          formatId: _selectedFormatId,
          startDate: _startDate,
          endLocation: _locationController.text.trim(),
          cameraModel: _cameraController.text.trim(),
          scanner: _scannerController.text.trim(),
          filmLab: _filmLabController.text.trim(),
          status: _selectedStatus,
          notes: _notesController.text.trim(),
        );
        await provider.updateRoll(updatedRoll);

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: colors.surfaceElevated,
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: colors.success, size: 20),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '已更新胶卷档案: 【${updatedRoll.filmStock}】',
                      style: AppType.base(color: colors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      } else {
        final newRoll = await provider.createRoll(
          filmStock: _filmStockController.text.trim(),
          formatId: _selectedFormatId,
          startDate: _startDate,
          endLocation: _locationController.text.trim(),
          cameraModel: _cameraController.text.trim(),
          scanner: _scannerController.text.trim(),
          filmLab: _filmLabController.text.trim(),
          status: _selectedStatus,
          notes: _notesController.text.trim(),
        );

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: colors.surfaceElevated,
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: colors.success, size: 20),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '已开启新卷: 【${newRoll.filmStock}】，照片将安全复制入底片库',
                      style: AppType.base(color: colors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        final colors = AppTheme.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: colors.danger,
            content: Text(
              widget.roll != null ? '更新胶卷失败: $e' : '创建新卷失败: $e',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _buildFieldError(BuildContext context, String errorText) {
    final colors = AppTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 12, color: colors.danger),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              errorText,
              style: AppType.sm(color: colors.danger),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final screenSize = MediaQuery.sizeOf(context);
    final isCompact = screenSize.width < AppBreakpoints.compactMax;
    final touch = isCompact;
    final desktop = !isCompact;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final dateDisplay = DateFormat('yyyy年MM月dd日').format(_startDate);
    final horizontalPadding = isCompact ? AppSpacing.lg : AppSpacing.xl;
    final buttonHeight = touch ? AppBreakpoints.minTouch : 32.0;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 顶部拖拽条（仅移动端底部抽屉）
        if (isCompact)
          Container(
            margin: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.xs,
            ),
            width: 32,
            height: 4,
            decoration: BoxDecoration(
              color: colors.borderStrong,
              borderRadius: BorderRadius.circular(AppRadius.xs),
            ),
          ),

        // 标题栏
        Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Icon(
                widget.roll != null
                    ? Icons.edit_note_outlined
                    : Icons.camera_roll_outlined,
                color: colors.accentText,
                size: 22,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  widget.roll != null ? '编辑胶卷档案' : '打开新卷',
                  style: AppType.lg(
                    desktop: desktop,
                    color: colors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                tooltip: '关闭',
                icon: Icon(Icons.close, color: colors.textMuted, size: 20),
                constraints: const BoxConstraints(
                  minWidth: AppBreakpoints.minTouch,
                  minHeight: AppBreakpoints.minTouch,
                ),
              ),
            ],
          ),
        ),

        Container(height: AppStroke.hairline, color: colors.border),

        // 表单滚动内容区域
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              AppSpacing.lg,
              horizontalPadding,
              AppSpacing.xl,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. 胶卷型号 (Film Stock) — 带实时清除与可搜索懒加载选择器
                  _buildSectionHeader(
                    '胶卷型号 *',
                    '可直接输入型号，或点击右侧按钮打开搜索列表',
                    desktop: desktop,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _filmStockController,
                    builder: (context, value, _) {
                      return TextFormField(
                        controller: _filmStockController,
                        style: AppType.base(
                          desktop: desktop,
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: '点击输入胶卷型号',
                          prefixIcon: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                            ),
                            child: FilmNegativeIcon(
                              size: 20,
                              color: colors.textSecondary,
                            ),
                          ),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (value.text.isNotEmpty)
                                IconButton(
                                  icon: Icon(
                                    Icons.clear,
                                    size: 18,
                                    color: colors.textMuted,
                                  ),
                                  tooltip: '清空胶卷型号',
                                  onPressed: () =>
                                      _filmStockController.clear(),
                                ),
                              IconButton(
                                icon: Icon(
                                  Icons.manage_search_rounded,
                                  color: colors.accentText,
                                  size: 22,
                                ),
                                tooltip: '从胶卷库搜索选取',
                                onPressed: _openFilmStockPicker,
                              ),
                            ],
                          ),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return '请输入或选择胶卷型号';
                          }
                          return null;
                        },
                        errorBuilder: _buildFieldError,
                      );
                    },
                  ),

                  _buildSectionDivider(colors),

                  // 2. 画幅规格 (Format)
                  _buildSectionHeader(
                    '画幅规格 *',
                    '选择本次装卷的画幅尺寸',
                    desktop: desktop,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: FilmFormat.presets.map((fmt) {
                      final isSelected = fmt.id == _selectedFormatId;
                      final String chipLabel =
                          (fmt.id == '135_full' || fmt.id == '135_half')
                              ? fmt.displayName
                              : '${fmt.displayName} (${fmt.defaultFrames}张)';
                      return _SelectChip(
                        label: chipLabel,
                        selected: isSelected,
                        compact: isCompact,
                        colors: colors,
                        onTap: () {
                          setState(() => _selectedFormatId = fmt.id);
                        },
                      );
                    }).toList(),
                  ),

                  _buildSectionDivider(colors),

                  // 3. 胶卷状态 (Status)
                  _buildSectionHeader(
                    '胶卷状态',
                    '标记本卷当前处于拍摄中、已冲洗或已归档状态',
                    desktop: desktop,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: RollStatus.values.map((status) {
                      final isSelected = _selectedStatus == status;
                      return _SelectChip(
                        label: status.label,
                        selected: isSelected,
                        compact: isCompact,
                        colors: colors,
                        onTap: () {
                          setState(() => _selectedStatus = status);
                        },
                      );
                    }).toList(),
                  ),

                  _buildSectionDivider(colors),

                  // 4. 开始拍摄时间 (Start Date)
                  _buildSectionHeader(
                    '开始拍摄时间 *',
                    '记录开拍的日期',
                    desktop: desktop,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    key: ValueKey(_startDate),
                    initialValue: dateDisplay,
                    readOnly: true,
                    showCursor: false,
                    mouseCursor: SystemMouseCursors.click,
                    onTap: _pickDate,
                    style: AppType.monoBase(
                      color: colors.textPrimary,
                      fontWeight: AppType.wMedium,
                    ),
                    decoration: InputDecoration(
                      prefixIcon: Icon(
                        Icons.calendar_today_outlined,
                        color: colors.accentText,
                        size: 20,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          Icons.arrow_drop_down,
                          color: colors.accentText,
                          size: 24,
                        ),
                        tooltip: '选择日期',
                        onPressed: _pickDate,
                      ),
                    ),
                  ),

                  _buildSectionDivider(colors),

                  // 5. 相机型号 (Camera Model) — ValueListenableBuilder 实时联动清空按钮与芯片高亮
                  _buildSectionHeader(
                    '相机型号 *',
                    '快捷标签仅显示您添加过的相机，点击即可填入',
                    desktop: desktop,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _cameraController,
                    builder: (context, camValue, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextFormField(
                            controller: _cameraController,
                            style: AppType.base(
                              desktop: desktop,
                              color: colors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: '如: Leica M6, Olympus OM-1, 宾得 67',
                              prefixIcon: Icon(
                                Icons.camera_alt_outlined,
                                color: colors.accentText,
                                size: 20,
                              ),
                              suffixIcon: camValue.text.isNotEmpty
                                  ? IconButton(
                                      icon: Icon(
                                        Icons.clear,
                                        size: 18,
                                        color: colors.textMuted,
                                      ),
                                      tooltip: '清空相机型号',
                                      onPressed: () =>
                                          _cameraController.clear(),
                                    )
                                  : null,
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return '请选择或输入相机型号';
                              }
                              return null;
                            },
                            errorBuilder: _buildFieldError,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Consumer<VaultProvider>(
                            builder: (context, provider, _) {
                              final userCameras = provider.cameras;
                              if (userCameras.isEmpty) {
                                return Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: AppSpacing.sm,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.info_outline,
                                          size: 14,
                                          color: colors.textMuted,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '暂无已添加的相机',
                                          style: AppType.sm(
                                            desktop: desktop,
                                            color: colors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.sm,
                                        ),
                                        minimumSize: Size(
                                          48,
                                          touch ? AppBreakpoints.minTouch : 32,
                                        ),
                                        foregroundColor: colors.accentText,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: AppRadius.smAll,
                                        ),
                                      ),
                                      onPressed: () async {
                                        final newCam =
                                            await AddCameraDialog.show(context);
                                        if (newCam != null && mounted) {
                                          _cameraController.text = newCam.name;
                                        }
                                      },
                                      icon: Icon(
                                        Icons.add,
                                        size: 14,
                                        color: colors.accentText,
                                      ),
                                      label: Text(
                                        '添加我的相机',
                                        style: AppType.sm(
                                          color: colors.accentText,
                                          fontWeight: AppType.wMedium,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }

                              final currentText =
                                  camValue.text.trim().toLowerCase();
                              return Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.sm,
                                children: [
                                  ...userCameras.map((cam) {
                                    final isSelected =
                                        currentText ==
                                                cam.name.trim().toLowerCase() ||
                                            currentText ==
                                                cam.fullName
                                                    .trim()
                                                    .toLowerCase();
                                    return _SelectChip(
                                      label: cam.fullName,
                                      avatarIcon: Icons.camera_alt_outlined,
                                      selected: isSelected,
                                      compact: isCompact,
                                      colors: colors,
                                      onTap: () {
                                        _cameraController.text = cam.name;
                                      },
                                    );
                                  }),
                                  _SelectChip(
                                    label: '添加相机',
                                    avatarIcon: Icons.add,
                                    selected: false,
                                    compact: isCompact,
                                    colors: colors,
                                    onTap: () async {
                                      final newCam =
                                          await AddCameraDialog.show(context);
                                      if (newCam != null && mounted) {
                                        _cameraController.text = newCam.name;
                                      }
                                    },
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),

                  _buildSectionDivider(colors),

                  // 6. 拍摄地点 (Location) — ValueListenableBuilder 实时更新清空按钮
                  _buildSectionHeader(
                    '拍摄地点',
                    '记录本卷拍摄的城市、景点或旅程地点',
                    desktop: desktop,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _locationController,
                    builder: (context, locValue, _) {
                      return TextFormField(
                        controller: _locationController,
                        style: AppType.base(
                          desktop: desktop,
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: '如: 上海·外滩 / 京都·鸭川 / 冰岛环岛',
                          prefixIcon: Icon(
                            Icons.place_outlined,
                            color: colors.accentText,
                            size: 20,
                          ),
                          suffixIcon: locValue.text.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    Icons.clear,
                                    size: 18,
                                    color: colors.textMuted,
                                  ),
                                  tooltip: '清空拍摄地点',
                                  onPressed: () =>
                                      _locationController.clear(),
                                )
                              : null,
                        ),
                      );
                    },
                  ),

                  _buildSectionDivider(colors),

                  // 7. 扫描仪 (Scanner) — ValueListenableBuilder 局部更新标签与清空按钮
                  _buildSectionHeader(
                    '扫描仪',
                    '记录本卷胶卷扫描所使用的扫描仪型号（如 Noritsu HS-1800、SP-3000）',
                    desktop: desktop,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _scannerController,
                    builder: (context, scannerValue, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: _scannerPresets.map((scanner) {
                              final isSelected =
                                  scannerValue.text.trim() == scanner;
                              return _SelectChip(
                                label: scanner,
                                avatarIcon: Icons.scanner_outlined,
                                selected: isSelected,
                                compact: isCompact,
                                colors: colors,
                                onTap: () {
                                  if (isSelected) {
                                    _scannerController.clear();
                                  } else {
                                    _scannerController.text = scanner;
                                  }
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: _scannerController,
                            style: AppType.base(
                              desktop: desktop,
                              color: colors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText:
                                  '如: Noritsu HS-1800 / Fuji Frontier SP-3000 / Epson V850',
                              prefixIcon: Icon(
                                Icons.scanner_outlined,
                                color: colors.accentText,
                                size: 20,
                              ),
                              suffixIcon: scannerValue.text.isNotEmpty
                                  ? IconButton(
                                      icon: Icon(
                                        Icons.clear,
                                        size: 18,
                                        color: colors.textMuted,
                                      ),
                                      tooltip: '清空扫描仪',
                                      onPressed: () =>
                                          _scannerController.clear(),
                                    )
                                  : null,
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  _buildSectionDivider(colors),

                  // 8. 冲洗店 (Film Lab) — ValueListenableBuilder 实时更新清空按钮
                  _buildSectionHeader(
                    '冲洗店',
                    '记录本卷胶卷送洗冲印的暗房或冲洗店名称',
                    desktop: desktop,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _filmLabController,
                    builder: (context, labValue, _) {
                      return TextFormField(
                        controller: _filmLabController,
                        style: AppType.base(
                          desktop: desktop,
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: '如: 白塔暗房、凡人摄影、菲林实验室等',
                          prefixIcon: Icon(
                            Icons.storefront_outlined,
                            color: colors.accentText,
                            size: 20,
                          ),
                          suffixIcon: labValue.text.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    Icons.clear,
                                    size: 18,
                                    color: colors.textMuted,
                                  ),
                                  tooltip: '清空冲洗店',
                                  onPressed: () => _filmLabController.clear(),
                                )
                              : null,
                        ),
                      );
                    },
                  ),

                  _buildSectionDivider(colors),

                  // 9. 备注栏 (Notes)
                  _buildSectionHeader(
                    '备注栏',
                    '点击下方标签可一键追加拍摄与冲洗参数，亦可自由编辑多行文字',
                    desktop: desktop,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: _notesPresets.map((tag) {
                      return _SelectChip(
                        label: tag,
                        avatarIcon: Icons.add,
                        selected: false,
                        compact: isCompact,
                        colors: colors,
                        onTap: () => _appendNoteTag(tag),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _notesController,
                    maxLines: 3,
                    style: AppType.base(
                      desktop: desktop,
                      color: colors.textPrimary,
                    ),
                    decoration: const InputDecoration(
                      hintText: '记录冲洗配方、曝光补偿、配用镜头或这卷底片的特殊记忆...',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // 固定吸底提交操作栏（修改顶部字段无需滚到底部）
        Container(height: AppStroke.hairline, color: colors.border),
        SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              AppSpacing.md,
              horizontalPadding,
              isCompact ? AppSpacing.lg : AppSpacing.md,
            ),
            child: SizedBox(
              width: double.infinity,
              height: buttonHeight,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  minimumSize: Size.fromHeight(buttonHeight),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.smAll,
                  ),
                ),
                icon: _isSubmitting
                    ? const SizedBox.shrink()
                    : Icon(
                        widget.roll != null ? Icons.check : Icons.camera_roll,
                        size: 18,
                      ),
                label: _isSubmitting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: colors.onAccent,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        widget.roll != null ? '保存修改' : '确认开启新卷',
                      ),
              ),
            ),
          ),
        ),
      ],
    );

    if (isCompact) {
      return Container(
        constraints: BoxConstraints(maxHeight: screenSize.height * 0.92),
        padding: EdgeInsets.only(bottom: bottomInset),
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheetTop),
          ),
          border: Border(
            top: BorderSide(
              color: colors.borderStrong,
              width: AppStroke.hairline,
            ),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: content,
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xxl,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppBreakpoints.dialogMax,
          maxHeight: screenSize.height * 0.85,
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
          child: Material(
            type: MaterialType.transparency,
            child: content,
          ),
        ),
      ),
    );
  }

  Widget _buildSectionDivider(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Container(height: AppStroke.hairline, color: colors.border),
    );
  }

  Widget _buildSectionHeader(
    String title,
    String subtitle, {
    required bool desktop,
  }) {
    final colors = AppTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppType.base(
            desktop: desktop,
            color: colors.textPrimary,
          ).copyWith(fontWeight: AppType.wMedium),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: AppType.sm(desktop: desktop, color: colors.textMuted),
        ),
      ],
    );
  }
}

/// 4px 锐利圆角选择标签（桌面高 32 / 触控高 40，触控热区 >= 48）
class _SelectChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool compact;
  final AppColors colors;
  final IconData? avatarIcon;
  final VoidCallback onTap;

  const _SelectChip({
    required this.label,
    required this.selected,
    required this.compact,
    required this.colors,
    this.avatarIcon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.sm);
    final visualHeight = compact ? 40.0 : 32.0;
    final visual = Container(
      height: visualHeight,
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (avatarIcon != null) ...[
            Icon(
              avatarIcon,
              size: 14,
              color: selected ? colors.accentText : colors.textSecondary,
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: AppType.sm(
              desktop: !compact,
              color: selected ? colors.accentText : colors.textPrimary,
              fontWeight: selected ? AppType.wMedium : AppType.wRegular,
            ),
          ),
        ],
      ),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: compact ? AppBreakpoints.minTouch : visualHeight,
            minWidth: compact ? AppBreakpoints.minTouch : 0,
          ),
          child: Center(widthFactor: 1, heightFactor: 1, child: visual),
        ),
      ),
    );
  }
}

/// 带实时搜索过滤与 ListView.builder 懒加载的胶卷型号选择器
class _FilmStockPickerSheet extends StatefulWidget {
  final List<String> filmStocks;
  final String initialQuery;

  const _FilmStockPickerSheet({
    required this.filmStocks,
    required this.initialQuery,
  });

  static Future<String?> show(
    BuildContext context, {
    required List<String> filmStocks,
    String initialQuery = '',
  }) {
    final isCompact =
        MediaQuery.sizeOf(context).width < AppBreakpoints.compactMax;

    // 移动端（<720）：二级底部抽屉
    if (isCompact) {
      return showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        builder: (_) => _FilmStockPickerSheet(
          filmStocks: filmStocks,
          initialQuery: initialQuery,
        ),
      );
    }

    // 平板 / 桌面（>=720）：居中弹窗
    return showDialog<String>(
      context: context,
      builder: (_) => _FilmStockPickerSheet(
        filmStocks: filmStocks,
        initialQuery: initialQuery,
      ),
    );
  }

  @override
  State<_FilmStockPickerSheet> createState() => _FilmStockPickerSheetState();
}

sealed class _StockListEntry {
  const _StockListEntry();
}

class _StockHeaderEntry extends _StockListEntry {
  final String letter;
  const _StockHeaderEntry(this.letter);
}

class _StockItemEntry extends _StockListEntry {
  final String stock;
  const _StockItemEntry(this.stock);
}

class _FilmStockPickerSheetState extends State<_FilmStockPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late List<String> _allLetters;
  List<_StockListEntry> _entries = [];
  Map<String, int> _letterEntryIndex = {};
  int _matchedCount = 0;

  static const double _headerHeight = 32.0;

  @override
  void initState() {
    super.initState();
    final letterSet = <String>{};
    for (final s in widget.filmStocks) {
      if (s.isNotEmpty) letterSet.add(s[0].toUpperCase());
    }
    _allLetters = letterSet.toList()..sort();
    _rebuildEntries('');
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _rebuildEntries(String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.filmStocks
        : widget.filmStocks
            .where((s) => s.toLowerCase().contains(query))
            .toList();

    final entries = <_StockListEntry>[];
    final letterIndex = <String, int>{};
    String currentLetter = '';
    for (final stock in filtered) {
      final letter = stock[0].toUpperCase();
      if (letter != currentLetter) {
        currentLetter = letter;
        letterIndex[letter] = entries.length;
        entries.add(_StockHeaderEntry(letter));
      }
      entries.add(_StockItemEntry(stock));
    }

    _entries = entries;
    _letterEntryIndex = letterIndex;
    _matchedCount = filtered.length;
  }

  void _jumpToLetter(String letter, double listItemHeight) {
    final targetIdx = _letterEntryIndex[letter];
    if (targetIdx == null || !_scrollController.hasClients) return;

    double offset = 0.0;
    for (int i = 0; i < targetIdx; i++) {
      offset +=
          _entries[i] is _StockHeaderEntry ? _headerHeight : listItemHeight;
    }
    final clamped = offset.clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.animateTo(
      clamped,
      duration: AppMotion.micro,
      curve: AppMotion.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context);
    final screenSize = MediaQuery.sizeOf(context);
    final isCompact = screenSize.width < AppBreakpoints.compactMax;
    final touch = isCompact;
    final desktop = !isCompact;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final listItemHeight = touch ? AppBreakpoints.minTouch : 40.0;
    final horizontalPadding = isCompact ? AppSpacing.lg : AppSpacing.xl;

    final content = Column(
      children: [
        if (isCompact)
          Container(
            margin: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.xs,
            ),
            width: 32,
            height: 4,
            decoration: BoxDecoration(
              color: colors.borderStrong,
              borderRadius: BorderRadius.circular(AppRadius.xs),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Icon(
                Icons.manage_search_rounded,
                color: colors.accentText,
                size: 22,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '选择胶卷型号（共 $_matchedCount 款）',
                  style: AppType.lg(
                    desktop: desktop,
                    color: colors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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

        // 顶部实时搜索框
        Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            AppSpacing.sm,
            horizontalPadding,
            AppSpacing.md,
          ),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchController,
            builder: (context, val, _) {
              return TextField(
                controller: _searchController,
                autofocus: true,
                style: AppType.base(
                  desktop: desktop,
                  color: colors.textPrimary,
                ),
                onChanged: (text) {
                  setState(() {
                    _rebuildEntries(text);
                  });
                  if (_scrollController.hasClients) {
                    _scrollController.jumpTo(0);
                  }
                },
                decoration: InputDecoration(
                  hintText: '搜索品牌、型号或电影卷代号（如 Portra、5207、HP5）...',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: colors.accentText,
                    size: 20,
                  ),
                  suffixIcon: val.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear_rounded,
                            size: 18,
                            color: colors.textMuted,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _rebuildEntries(''));
                          },
                        )
                      : null,
                ),
              );
            },
          ),
        ),

        Container(height: AppStroke.hairline, color: colors.border),

        // 主体：ListView.builder 懒加载列表 + 字母快速跳转条
        Expanded(
          child: _buildListArea(
            colors,
            isCompact: isCompact,
            touch: touch,
            listItemHeight: listItemHeight,
          ),
        ),
      ],
    );

    if (isCompact) {
      return Container(
        height: screenSize.height * 0.78,
        padding: EdgeInsets.only(bottom: bottomInset),
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheetTop),
          ),
          border: Border(
            top: BorderSide(
              color: colors.borderStrong,
              width: AppStroke.hairline,
            ),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: content,
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xxl,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: screenSize.height * 0.78,
        ),
        child: Container(
          height: screenSize.height * 0.78,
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
          child: Material(
            type: MaterialType.transparency,
            child: content,
          ),
        ),
      ),
    );
  }

  Widget _buildListArea(
    AppColors colors, {
    required bool isCompact,
    required bool touch,
    required double listItemHeight,
  }) {
    if (_entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.search_off_rounded, size: 36, color: colors.textMuted),
              const SizedBox(height: AppSpacing.md),
              Text(
                '未找到匹配的预设胶卷，可直接返回输入框自定义型号',
                textAlign: TextAlign.center,
                style: AppType.base(
                  desktop: !isCompact,
                  color: colors.textSecondary,
                ),
              ),
              if (_searchController.text.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                ElevatedButton(
                  onPressed: () => Navigator.of(context)
                      .pop(_searchController.text.trim()),
                  child: Text('直接使用「${_searchController.text.trim()}」'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            itemCount: _entries.length,
            itemBuilder: (context, index) {
              final entry = _entries[index];
              if (entry is _StockHeaderEntry) {
                return SizedBox(
                  height: _headerHeight,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      entry.letter,
                      style: AppType.monoXs(color: colors.accentText),
                    ),
                  ),
                );
              }

              final stock = (entry as _StockItemEntry).stock;
              final isCurrent =
                  stock.toLowerCase() == widget.initialQuery.toLowerCase();
              return SizedBox(
                height: listItemHeight,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: AppRadius.smAll,
                    onTap: () => Navigator.of(context).pop(stock),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              stock,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.base(
                                desktop: !isCompact,
                                color: isCurrent
                                    ? colors.accentText
                                    : colors.textPrimary,
                              ).copyWith(
                                fontWeight: isCurrent
                                    ? AppType.wMedium
                                    : AppType.wRegular,
                              ),
                            ),
                          ),
                          if (isCurrent)
                            Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: colors.accentText,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (_searchController.text.trim().isEmpty && _allLetters.isNotEmpty) ...[
          VerticalDivider(
            width: AppStroke.hairline,
            thickness: AppStroke.hairline,
            color: colors.border,
          ),
          _buildLetterIndexBar(
            colors,
            touch: touch,
            listItemHeight: listItemHeight,
          ),
        ],
      ],
    );
  }

  /// 字母索引条：指针宽 32 / 触控宽 44，支持点击与拖拽选择
  Widget _buildLetterIndexBar(
    AppColors colors, {
    required bool touch,
    required double listItemHeight,
  }) {
    final barWidth = touch ? 44.0 : 32.0;
    final preferredItemHeight = touch ? 32.0 : 28.0;

    return SizedBox(
      width: barWidth,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxHeight = constraints.maxHeight - AppSpacing.sm * 2;
          final totalPreferred = _allLetters.length * preferredItemHeight;
          final itemHeight = totalPreferred > maxHeight && _allLetters.isNotEmpty
              ? (maxHeight / _allLetters.length)
                  .clamp(14.0, preferredItemHeight)
              : preferredItemHeight;
          final totalHeight = _allLetters.length * itemHeight;

          void selectAt(Offset localPosition) {
            if (_allLetters.isEmpty) return;
            final index = (localPosition.dy / itemHeight)
                .floor()
                .clamp(0, _allLetters.length - 1);
            _jumpToLetter(_allLetters[index], listItemHeight);
          }

          return Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => selectAt(details.localPosition),
                onVerticalDragStart: (details) => selectAt(details.localPosition),
                onVerticalDragUpdate: (details) =>
                    selectAt(details.localPosition),
                child: SizedBox(
                  width: barWidth,
                  height: totalHeight,
                  child: Column(
                    children: [
                      for (final letter in _allLetters)
                        SizedBox(
                          width: barWidth,
                          height: itemHeight,
                          child: Center(
                            child: Text(
                              letter,
                              style: AppType.monoXs(color: colors.textSecondary),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
