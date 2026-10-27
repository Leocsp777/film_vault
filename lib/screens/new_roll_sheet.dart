import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/film_format.dart';
import '../models/film_roll.dart';
import '../models/user_camera.dart';
import '../providers/film_vault_provider.dart';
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
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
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

  List<PopupMenuEntry<String>> _buildIndexedMenuItems() {
    return [
      _FilmStockIndexedMenuEntry(
        filmStocks: _mainstreamFilmStocks,
        onSelect: (val) {
          setState(() {
            _filmStockController.text = val;
          });
        },
      ),
    ];
  }

  @override
  void initState() {
    super.initState();
    if (widget.roll != null) {
      final roll = widget.roll!;
      _filmStockController.text = roll.filmStock;
      _selectedFormatId = roll.formatId;
      _startDate = roll.startDate;
      _cameraController.text = roll.cameraModel;
      _locationController.text = roll.endLocation;
      _scannerController.text = roll.scanner;
      _filmLabController.text = roll.filmLab;
      _notesController.text = roll.notes;
    } else if (widget.initialCameraModel != null && widget.initialCameraModel!.isNotEmpty) {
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
      final provider = context.read<FilmVaultProvider>();
      if (widget.roll != null) {
        final updatedRoll = widget.roll!.copyWith(
          filmStock: _filmStockController.text.trim(),
          formatId: _selectedFormatId,
          startDate: _startDate,
          endLocation: _locationController.text.trim(),
          cameraModel: _cameraController.text.trim(),
          scanner: _scannerController.text.trim(),
          filmLab: _filmLabController.text.trim(),
          notes: _notesController.text.trim(),
        );
        await provider.updateRoll(updatedRoll);

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.darkSurfaceVariant,
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: AppTheme.amberGold, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '已更新胶卷档案: 【${updatedRoll.filmStock}】',
                      style: const TextStyle(color: AppTheme.textPrimary),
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
          notes: _notesController.text.trim(),
        );

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTheme.darkSurfaceVariant,
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: AppTheme.amberGold, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '已开启新卷: 【${newRoll.filmStock}】，照片将安全复制入底片库',
                      style: const TextStyle(color: AppTheme.textPrimary),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(widget.roll != null ? '更新胶卷失败: $e' : '创建新卷失败: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final dateDisplay = DateFormat('yyyy年MM月dd日').format(_startDate);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: AppTheme.darkSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppTheme.darkBorder, width: 1.5),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 顶部手柄
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: AppTheme.textMuted.withOpacity(0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // 标题栏
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppTheme.amberGold.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    widget.roll != null ? Icons.edit_note : Icons.camera_roll,
                    color: AppTheme.amberGold,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.roll != null ? '编辑胶卷档案' : '打开新卷',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),

          const Divider(color: AppTheme.darkBorder, height: 1),

          // 表单内容区域
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. 胶卷型号 (Film Stock)
                    _buildSectionHeader('胶卷型号 *', '可直接输入型号，或点击右侧下拉箭头选取胶卷'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _filmStockController,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      decoration: InputDecoration(
                        hintText: '点击输入胶卷型号',
                        prefixIcon: const FilmNegativeIcon(size: 22, color: AppTheme.amberGold),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_filmStockController.text.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.clear, size: 18, color: AppTheme.textMuted),
                                onPressed: () => setState(() => _filmStockController.clear()),
                              ),
                            Theme(
                              data: Theme.of(context).copyWith(
                                scrollbarTheme: ScrollbarThemeData(
                                  thumbVisibility: MaterialStateProperty.all(false),
                                  trackVisibility: MaterialStateProperty.all(false),
                                  thickness: MaterialStateProperty.all(0),
                                ),
                              ),
                              child: ScrollConfiguration(
                                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                                child: PopupMenuButton<String>(
                                  icon: const Icon(Icons.arrow_drop_down, color: AppTheme.amberGold, size: 28),
                                  tooltip: '',
                                  color: AppTheme.darkSurfaceVariant,
                                  elevation: 8,
                                  padding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: const BorderSide(color: AppTheme.darkBorder),
                                  ),
                                  constraints: const BoxConstraints(maxHeight: 382, maxWidth: 304),
                                  itemBuilder: (context) => _buildIndexedMenuItems(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return '请输入或选择胶卷型号';
                        return null;
                      },
                    ),

                    const SizedBox(height: 18),

                    // 2. 画幅规格 (Format)
                    _buildSectionHeader('画幅规格 *', '选择本次装卷的画幅尺寸'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: FilmFormat.presets.map((fmt) {
                        final isSelected = fmt.id == _selectedFormatId;
                        final String chipLabel =
                            (fmt.id == '135_full' || fmt.id == '135_half')
                                ? fmt.displayName
                                : '${fmt.displayName} (${fmt.defaultFrames}张)';
                        return ChoiceChip(
                          selected: isSelected,
                          label: Text(chipLabel),
                          selectedColor: AppTheme.amberGold,
                          backgroundColor: AppTheme.darkSurfaceVariant,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.black : AppTheme.textPrimary,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            fontSize: 12,
                          ),
                          side: BorderSide(
                            color: isSelected ? AppTheme.amberGold : AppTheme.darkBorder,
                          ),
                          onSelected: (val) {
                            if (val) setState(() => _selectedFormatId = fmt.id);
                          },
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 18),

                    // 3. 开始拍摄时间 (Start Date)
                    _buildSectionHeader('开始拍摄时间 *', '记录开拍的日期'),
                    const SizedBox(height: 8),
                    TextFormField(
                      key: ValueKey(_startDate),
                      initialValue: dateDisplay,
                      readOnly: true,
                      showCursor: false,
                      mouseCursor: SystemMouseCursors.click,
                      onTap: _pickDate,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.calendar_today_outlined, color: AppTheme.amberGold, size: 22),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.arrow_drop_down, color: AppTheme.amberGold, size: 28),
                          tooltip: '',
                          onPressed: _pickDate,
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 4. 相机型号 (Camera Model)
                    _buildSectionHeader('相机型号 *', '快捷标签仅显示您添加过的相机，点击即可填入'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _cameraController,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      decoration: InputDecoration(
                        hintText: '如: Leica M6, Olympus OM-1, 宾得 67',
                        prefixIcon: const Icon(Icons.camera_alt_outlined, color: AppTheme.amberGold, size: 22),
                        suffixIcon: _cameraController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18, color: AppTheme.textMuted),
                                onPressed: () => setState(() => _cameraController.clear()),
                              )
                            : null,
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return '请选择或输入相机型号';
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    // 仅显示用户添加过的相机快捷标签
                    Consumer<FilmVaultProvider>(
                      builder: (context, provider, _) {
                        final userCameras = provider.cameras;
                        if (userCameras.isEmpty) {
                          return Row(
                            children: [
                              const Icon(Icons.info_outline, size: 14, color: AppTheme.textMuted),
                              const SizedBox(width: 6),
                              const Text(
                                '暂无已添加的相机',
                                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                              ),
                              const SizedBox(width: 8),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () async {
                                  final newCam = await AddCameraDialog.show(context);
                                  if (newCam != null && mounted) {
                                    setState(() => _cameraController.text = newCam.name);
                                  }
                                },
                                icon: const Icon(Icons.add, size: 14, color: AppTheme.amberGold),
                                label: const Text('添加我的相机', style: TextStyle(color: AppTheme.amberGold, fontSize: 12)),
                              ),
                            ],
                          );
                        }

                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ...userCameras.map((cam) {
                              final currentText = _cameraController.text.trim().toLowerCase();
                              final isSelected = currentText == cam.name.trim().toLowerCase() ||
                                                 currentText == cam.fullName.trim().toLowerCase();
                              return FilterChip(
                                selected: isSelected,
                                avatar: Icon(
                                  Icons.camera_alt,
                                  size: 13,
                                  color: isSelected ? Colors.black : AppTheme.amberGold,
                                ),
                                label: Text(cam.fullName, style: const TextStyle(fontSize: 11)),
                                selectedColor: AppTheme.amberGold,
                                labelStyle: TextStyle(
                                  color: isSelected ? Colors.black : AppTheme.textPrimary,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                ),
                                backgroundColor: AppTheme.darkSurfaceVariant,
                                side: BorderSide(
                                  color: isSelected ? AppTheme.amberGold : AppTheme.darkBorder,
                                ),
                                onSelected: (_) {
                                  setState(() => _cameraController.text = cam.name);
                                },
                              );
                            }),
                            ActionChip(
                              avatar: const Icon(Icons.add, size: 13, color: AppTheme.amberGold),
                              label: const Text('添加相机', style: TextStyle(fontSize: 11, color: AppTheme.amberGold)),
                              backgroundColor: AppTheme.darkSurfaceVariant,
                              side: const BorderSide(color: AppTheme.darkBorder),
                              onPressed: () async {
                                final newCam = await AddCameraDialog.show(context);
                                if (newCam != null && mounted) {
                                  setState(() => _cameraController.text = newCam.name);
                                }
                              },
                            ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 18),

                    // 5. 拍摄地点 (Location)
                    _buildSectionHeader('拍摄地点', '记录本卷拍摄的城市、景点或旅程地点'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _locationController,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      decoration: InputDecoration(
                        hintText: '如: 上海·外滩 / 京都·鸭川 / 冰岛环岛',
                        prefixIcon: const Icon(Icons.place_outlined, color: AppTheme.amberGold, size: 22),
                        suffixIcon: _locationController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18, color: AppTheme.textMuted),
                                onPressed: () => setState(() => _locationController.clear()),
                              )
                            : null,
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 6. 扫描仪 (Scanner)
                    _buildSectionHeader('扫描仪', '记录本卷胶卷扫描所使用的扫描仪型号（如 Noritsu HS-1800、SP-3000）'),
                    const SizedBox(height: 8),
                    // 常用扫描仪快捷点选标签
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _scannerPresets.map((scanner) {
                        final isSelected = _scannerController.text.trim() == scanner;
                        return ActionChip(
                          avatar: Icon(
                            Icons.scanner_outlined,
                            size: 13,
                            color: isSelected ? Colors.black : AppTheme.amberGold,
                          ),
                          label: Text(
                            scanner,
                            style: TextStyle(
                              fontSize: 11,
                              color: isSelected ? Colors.black : AppTheme.textPrimary,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          backgroundColor: isSelected ? AppTheme.amberGold : AppTheme.darkSurfaceVariant,
                          side: BorderSide(color: isSelected ? AppTheme.amberGold : AppTheme.darkBorder),
                          onPressed: () {
                            setState(() {
                              if (isSelected) {
                                _scannerController.clear();
                              } else {
                                _scannerController.text = scanner;
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _scannerController,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      decoration: InputDecoration(
                        hintText: '如: Noritsu HS-1800 / Fuji Frontier SP-3000 / Epson V850',
                        prefixIcon: const Icon(Icons.scanner_outlined, color: AppTheme.amberGold, size: 22),
                        suffixIcon: _scannerController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18, color: AppTheme.textMuted),
                                onPressed: () => setState(() => _scannerController.clear()),
                              )
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),

                    const SizedBox(height: 18),

                    // 7. 冲洗店 (Film Lab)
                    _buildSectionHeader('冲洗店', '记录本卷胶卷送洗冲印的暗房或冲洗店名称'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _filmLabController,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      decoration: InputDecoration(
                        hintText: '如: 白塔暗房、凡人摄影、菲林实验室等',
                        prefixIcon: const Icon(Icons.storefront_outlined, color: AppTheme.amberGold, size: 22),
                        suffixIcon: _filmLabController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18, color: AppTheme.textMuted),
                                onPressed: () => setState(() => _filmLabController.clear()),
                              )
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),

                    const SizedBox(height: 18),

                    // 8. 备注栏 (Notes)
                    _buildSectionHeader('备注栏', '点击下方标签可一键追加拍摄与冲洗参数，亦可自由编辑多行文字'),
                    const SizedBox(height: 8),
                    // 常用参数追加标签
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _notesPresets.map((tag) {
                        return ActionChip(
                          avatar: const Icon(Icons.add, size: 13, color: AppTheme.amberGold),
                          label: Text(tag, style: const TextStyle(fontSize: 11)),
                          backgroundColor: AppTheme.darkSurfaceVariant,
                          side: const BorderSide(color: AppTheme.darkBorder),
                          onPressed: () => _appendNoteTag(tag),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _notesController,
                      maxLines: 3,
                      style: const TextStyle(color: AppTheme.textPrimary),
                      decoration: const InputDecoration(
                        hintText: '记录冲洗配方、曝光补偿、配用镜头或这卷底片的特殊记忆...',
                        alignLabelWithHint: true,
                      ),
                    ),

                    const SizedBox(height: 24),

                    // 确认开启 / 保存修改 按钮
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isSubmitting ? null : _submit,
                        icon: _isSubmitting
                            ? const SizedBox.shrink()
                            : Icon(widget.roll != null ? Icons.check : Icons.camera_roll, size: 20),
                        label: _isSubmitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                              )
                            : Text(
                                widget.roll != null ? '保存修改' : '确认开启新卷',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
        ),
      ],
    );
  }
}

/// 带右侧垂直字母索引的胶卷选择下拉菜单项
class _FilmStockIndexedMenuEntry extends PopupMenuEntry<String> {
  const _FilmStockIndexedMenuEntry({
    super.key,
    required this.filmStocks,
    required this.onSelect,
  });

  final List<String> filmStocks;
  final ValueChanged<String> onSelect;

  @override
  double get height => 380.0;

  @override
  bool represents(String? value) => false;

  @override
  State<_FilmStockIndexedMenuEntry> createState() => _FilmStockIndexedMenuEntryState();
}

class _FilmStockIndexedMenuEntryState extends State<_FilmStockIndexedMenuEntry> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _letterKeys = {};
  late final List<String> _letters;
  String? _hoveredStock;
  String? _hoveredLetter;

  @override
  void initState() {
    super.initState();
    final Set<String> letterSet = {};
    for (final s in widget.filmStocks) {
      if (s.isNotEmpty) {
        letterSet.add(s[0].toUpperCase());
      }
    }
    _letters = letterSet.toList()..sort();
    for (final l in _letters) {
      _letterKeys[l] = GlobalKey();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToLetter(String letter) {
    final targetContext = _letterKeys[letter]?.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        alignment: 0.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _handleIndexDrag(double localY, double topOffset, double itemHeight) {
    if (_letters.isEmpty || itemHeight <= 0) return;
    final relativeY = localY - topOffset;
    final index = (relativeY / itemHeight).floor().clamp(0, _letters.length - 1);
    final letter = _letters[index];
    if (_hoveredLetter != letter) {
      setState(() => _hoveredLetter = letter);
      _scrollToLetter(letter);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> listChildren = [];
    String currentLetter = '';

    for (final stock in widget.filmStocks) {
      final letter = stock[0].toUpperCase();
      if (letter != currentLetter) {
        currentLetter = letter;
        if (listChildren.isNotEmpty) {
          listChildren.add(
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Divider(height: 8, thickness: 0.5, color: AppTheme.darkBorder),
            ),
          );
        }
        listChildren.add(
          Padding(
            key: _letterKeys[letter],
            padding: const EdgeInsets.only(left: 10, top: 6, bottom: 4),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.amberGold.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    letter,
                    style: const TextStyle(
                      color: AppTheme.amberGold,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      final isHovered = _hoveredStock == stock;
      listChildren.add(
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hoveredStock = stock),
          onExit: (_) {
            if (_hoveredStock == stock) {
              setState(() => _hoveredStock = null);
            }
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Navigator.of(context).pop();
              widget.onSelect(stock);
            },
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: isHovered ? AppTheme.amberGold.withOpacity(0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                stock,
                style: TextStyle(
                  color: isHovered ? AppTheme.amberGold : AppTheme.textPrimary,
                  fontSize: 13,
                  fontWeight: isHovered ? FontWeight.w500 : FontWeight.normal,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 380,
      width: 298,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 左侧：可滚动的胶卷型号列表 (彻底移除右侧原生滚动条)
          Expanded(
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: listChildren,
                ),
              ),
            ),
          ),

          // 细分隔线
          Container(
            width: 1,
            color: AppTheme.darkBorder.withOpacity(0.35),
            margin: const EdgeInsets.symmetric(vertical: 8),
          ),

          // 右侧：紧凑垂直居中的字母索引栏 (无重叠滑动条，宽度缩窄，字母紧凑居中)
          LayoutBuilder(
            builder: (context, constraints) {
              final totalHeight = constraints.maxHeight;
              const double itemHeight = 18.0;
              final double columnHeight = _letters.length * itemHeight;
              final double topOffset = (totalHeight - columnHeight) / 2;

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragDown: (d) => _handleIndexDrag(d.localPosition.dy, topOffset, itemHeight),
                onVerticalDragUpdate: (d) => _handleIndexDrag(d.localPosition.dy, topOffset, itemHeight),
                onVerticalDragEnd: (_) => setState(() => _hoveredLetter = null),
                child: Container(
                  width: 18,
                  color: Colors.transparent,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: _letters.map((letter) {
                      final isHovered = _hoveredLetter == letter;
                      return MouseRegion(
                        cursor: SystemMouseCursors.click,
                        onEnter: (_) => setState(() => _hoveredLetter = letter),
                        onExit: (_) {
                          if (_hoveredLetter == letter) {
                            setState(() => _hoveredLetter = null);
                          }
                        },
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _scrollToLetter(letter),
                          child: Container(
                            width: 15,
                            height: 15,
                            margin: const EdgeInsets.symmetric(vertical: 1.5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isHovered ? AppTheme.amberGold.withOpacity(0.25) : Colors.transparent,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              letter,
                              style: TextStyle(
                                color: isHovered ? AppTheme.amberGold : AppTheme.textMuted,
                                fontSize: 9.0,
                                fontWeight: FontWeight.bold,
                                height: 1.0,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
