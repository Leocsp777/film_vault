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
import '../widgets/glass/ambient_canvas.dart';
import '../widgets/glass/glass_surface.dart';

/// 新建 / 编辑胶卷弹窗：
/// - 宽屏（>=720px）：居中 680px 双栏 Dialog（左栏核心必填区 / 右栏扩展档案区），
///   确保 1440x900 下高频必填项与底部提交按钮一屏可见无需滚动。
/// - 移动端（<720px）：全屏 Sheet，底部固定提交栏，触控热区 >=44dp。
///
/// 全量迁移至 [FilmVaultTokens]，保持 [NewRollSheet.show] 原有签名与全部业务逻辑。
class NewRollSheet extends StatefulWidget {
  final String? initialCameraModel;
  final FilmRoll? roll;

  const NewRollSheet({
    super.key,
    this.initialCameraModel,
    this.roll,
  });

  static const double dialogBreakpoint = 720.0;
  static const double dialogWidth = 680.0;

  static Future<void> show(
    BuildContext context, {
    String? initialCameraModel,
    FilmRoll? roll,
  }) {
    final tokens = FilmVaultTokens.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < dialogBreakpoint;

    if (isCompact) {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: false,
        backgroundColor: Colors.transparent,
        barrierColor: tokens.isLiquidGlass ? tokens.bgScrim : null,
        elevation: 0,
        builder: (context) => NewRollSheet(
          initialCameraModel: initialCameraModel,
          roll: roll,
        ),
      );
    }

    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: FilmVaultTokens.of(context).bgScrim,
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

  // 全球在产在售主流及小众胶卷型号数据库（按名称首字母 A-Z 排序）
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

  /// 冲洗配方快捷标签（点击快速填入/追加到备注）
  static const List<String> _processRecipeTags = [
    'C-41',
    'ECN-2',
    '黑白',
    'E-6',
    '迫冲 +1',
    '迫冲 +2',
    '减冲 -1',
    'D-76',
    'Rodinal 1:50',
  ];

  /// 常见扫描仪快捷预设
  static const List<String> _scannerPresets = [
    'Noritsu HS-1800',
    'Fuji Frontier SP-3000',
    'Epson V850',
    'Nikon Coolscan 5000',
    '数码翻拍',
  ];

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

  String _shortFormatLabel(FilmFormat fmt) {
    switch (fmt.id) {
      case '135_full':
        return '135 全画幅';
      case '135_half':
        return '135 半格';
      case '120_6x6':
        return '6×6';
      case '120_6x7':
        return '6×7';
      case '120_6x45':
        return '6×4.5';
      case '120_6x9':
        return '6×9';
      case 'large_4x5':
        return '4×5';
      default:
        return fmt.displayName;
    }
  }

  Color _statusFg(FilmVaultTokens tokens, RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return tokens.statusShooting;
      case RollStatus.developed:
        return tokens.statusDeveloped;
    }
  }

  Color _statusBg(FilmVaultTokens tokens, RollStatus status) {
    switch (status) {
      case RollStatus.shooting:
        return tokens.statusShootingBg;
      case RollStatus.developed:
        return tokens.statusDevelopedBg;
    }
  }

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

  Future<void> _pickDate() async {
    final picked = await FilmDatePickerDialog.show(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(1900, 1, 1),
      lastDate: DateTime(2099, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _startDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  void _appendRecipeTag(String tag) {
    final current = _notesController.text.trim();
    if (current.isEmpty) {
      _notesController.text = tag;
    } else if (!current.contains(tag)) {
      _notesController.text = '$current · $tag';
    }
    setState(() {});
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      final provider = context.read<VaultProvider>();
      final tokens = FilmVaultTokens.of(context);
      final messenger = ScaffoldMessenger.of(context);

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
          messenger.hideCurrentSnackBar();
          messenger.showSnackBar(
            _buildSnackBar(
              tokens,
              '已更新胶卷档案：「${updatedRoll.filmStock}」',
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
          messenger.hideCurrentSnackBar();
          messenger.showSnackBar(
            _buildSnackBar(
              tokens,
              '已开启新卷：「${newRoll.filmStock}」',
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        final tokens = FilmVaultTokens.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          _buildSnackBar(
            tokens,
            widget.roll != null ? '更新胶卷失败: $e' : '创建新卷失败: $e',
            isError: true,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  SnackBar _buildSnackBar(
    FilmVaultTokens tokens,
    String message, {
    bool isError = false,
  }) {
    return SnackBar(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: isError ? tokens.danger : tokens.bgSurfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: FilmVaultRadii.mdAll,
        side: isError
            ? BorderSide.none
            : BorderSide(color: tokens.borderDefault, width: 1),
      ),
      content: Row(
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            color: isError ? tokens.textOnAccent : tokens.statusShooting,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: FilmVaultType.body(
                desktop: true,
                color: isError ? tokens.textOnAccent : tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldError(BuildContext context, String errorText) {
    final tokens = FilmVaultTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, size: 12, color: tokens.danger),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              errorText,
              style: FilmVaultType.caption(color: tokens.danger)
                  .copyWith(fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final liquid = tokens.isLiquidGlass;
    final screenSize = MediaQuery.sizeOf(context);
    final isCompact = screenSize.width < NewRollSheet.dialogBreakpoint;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEditing = widget.roll != null;

    final content = Column(
      mainAxisSize: isCompact ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(tokens, isEditing: isEditing, isCompact: isCompact),
        Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
        Flexible(
          fit: isCompact ? FlexFit.tight : FlexFit.loose,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isCompact ? 16 : 22,
              isCompact ? 16 : 18,
              isCompact ? 16 : 22,
              isCompact ? 20 : 18,
            ),
            child: Form(
              key: _formKey,
              child: isCompact
                  ? _buildCompactBody(tokens)
                  : _buildDesktopTwoColumnBody(tokens),
            ),
          ),
        ),
        Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
        _buildFooter(tokens, isEditing: isEditing, isCompact: isCompact),
      ],
    );

    if (isCompact) {
      final sheet = Container(
        key: const ValueKey('new_roll_fullscreen_sheet'),
        height: screenSize.height,
        padding: EdgeInsets.only(bottom: bottomInset),
        color: liquid ? Colors.transparent : tokens.bgSurfaceElevated,
        child: SafeArea(
          top: true,
          bottom: false,
          child: Material(
            type: MaterialType.transparency,
            child: content,
          ),
        ),
      );
      // Liquid Glass：全屏 Sheet 外层包裹静态冷银盐 AmbientCanvas(1.0)
      if (liquid) {
        return AmbientCanvas(intensity: 1.0, child: sheet);
      }
      return sheet;
    }

    final modalRadius = BorderRadius.circular(tokens.glass.radiusModal);
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: NewRollSheet.dialogWidth,
          maxHeight: screenSize.height * 0.90,
        ),
        child: liquid
            ? GlassSurface(
                key: const ValueKey('new_roll_dialog'),
                tier: GlassTier.modal,
                borderRadius: modalRadius,
                child: SizedBox(
                  width: NewRollSheet.dialogWidth,
                  child: Material(
                    type: MaterialType.transparency,
                    child: content,
                  ),
                ),
              )
            : Container(
                key: const ValueKey('new_roll_dialog'),
                width: NewRollSheet.dialogWidth,
                decoration: BoxDecoration(
                  color: tokens.bgSurfaceElevated,
                  borderRadius: FilmVaultRadii.lgAll,
                  border: Border.all(color: tokens.borderDefault, width: 1),
                  boxShadow: tokens.modalShadow,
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

  Widget _buildHeader(
    FilmVaultTokens tokens, {
    required bool isEditing,
    required bool isCompact,
  }) {
    return Container(
      constraints: BoxConstraints(minHeight: isCompact ? 56 : 54),
      padding: EdgeInsets.fromLTRB(isCompact ? 16 : 22, 8, 8, 8),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tokens.accentSoft,
              borderRadius: FilmVaultRadii.xsAll,
            ),
            child: Icon(
              isEditing ? Icons.edit_note_rounded : Icons.camera_roll_outlined,
              color: tokens.accentText,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isEditing ? '编辑胶卷档案' : '打开新卷',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FilmVaultType.pageTitle(
                    desktop: !isCompact,
                    color: tokens.textPrimary,
                  ),
                ),
                if (!isCompact)
                  Text(
                    isEditing ? '修改档案元数据并实时保存' : '左侧填写核心参数，右侧补充冲洗与扫描记录',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FilmVaultType.caption(color: tokens.textTertiary)
                        .copyWith(fontSize: 11.5, fontWeight: FontWeight.w400),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: '关闭',
            style: IconButton.styleFrom(
              minimumSize: const Size.square(FilmVaultSpacing.minTouch),
              maximumSize: const Size.square(FilmVaultSpacing.minTouch),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(
              Icons.close_rounded,
              color: tokens.textSecondary,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTwoColumnBody(FilmVaultTokens tokens) {
    return IntrinsicHeight(
      child: Row(
        key: const ValueKey('new_roll_two_column'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 左栏：高频必填核心区
          Expanded(
            flex: 11,
            child: Column(
              key: const ValueKey('new_roll_left_column'),
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildFilmStockField(tokens, isCompact: false),
                const SizedBox(height: 14),
                _buildFormatField(tokens, isCompact: false),
                const SizedBox(height: 14),
                _buildStatusField(tokens, isCompact: false),
                const SizedBox(height: 14),
                _buildDateField(tokens, isCompact: false),
                const SizedBox(height: 14),
                _buildCameraField(tokens, isCompact: false),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: VerticalDivider(
              width: 1,
              thickness: 1,
              color: tokens.borderSubtle,
            ),
          ),
          // 右栏：扩展档案区
          Expanded(
            flex: 10,
            child: Column(
              key: const ValueKey('new_roll_right_column'),
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildLocationField(tokens, isCompact: false),
                const SizedBox(height: 14),
                _buildFilmLabAndRecipeField(tokens, isCompact: false),
                const SizedBox(height: 14),
                _buildScannerField(tokens, isCompact: false),
                const SizedBox(height: 14),
                _buildNotesField(tokens, isCompact: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactBody(FilmVaultTokens tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildFilmStockField(tokens, isCompact: true),
        const SizedBox(height: 16),
        _buildFormatField(tokens, isCompact: true),
        const SizedBox(height: 16),
        _buildStatusField(tokens, isCompact: true),
        const SizedBox(height: 16),
        _buildDateField(tokens, isCompact: true),
        const SizedBox(height: 16),
        _buildCameraField(tokens, isCompact: true),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
        ),
        _buildLocationField(tokens, isCompact: true),
        const SizedBox(height: 16),
        _buildFilmLabAndRecipeField(tokens, isCompact: true),
        const SizedBox(height: 16),
        _buildScannerField(tokens, isCompact: true),
        const SizedBox(height: 16),
        _buildNotesField(tokens, isCompact: true),
      ],
    );
  }

  Widget _buildLabel(
    FilmVaultTokens tokens,
    String title, {
    String? trailing,
  }) {
    return Row(
      children: [
        Text(
          title,
          style: FilmVaultType.caption(color: tokens.textSecondary).copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              trailing,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FilmVaultType.microMono(color: tokens.textTertiary),
            ),
          ),
        ],
      ],
    );
  }

  InputDecoration _inputDecoration(
    FilmVaultTokens tokens, {
    required bool isCompact,
    String? hint,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: FilmVaultType.body(
        desktop: !isCompact,
        color: tokens.textTertiary,
      ).copyWith(fontSize: 13),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: tokens.bgSurfaceSubtle,
      isDense: true,
      contentPadding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: isCompact ? 12 : 9,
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

  Widget _buildFilmStockField(FilmVaultTokens tokens, {required bool isCompact}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '胶卷型号 *', trailing: '手输或从库搜索'),
        const SizedBox(height: 6),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _filmStockController,
          builder: (context, value, _) {
            final emulsionColor = value.text.trim().isNotEmpty
                ? tokens.emulsionColor(value.text)
                : tokens.textTertiary;
            return TextFormField(
              key: const ValueKey('new_roll_stock_input'),
              controller: _filmStockController,
              style: FilmVaultType.body(
                desktop: !isCompact,
                color: tokens.textPrimary,
              ),
              decoration: _inputDecoration(
                tokens,
                isCompact: isCompact,
                hint: '输入型号或点右侧搜索胶卷库',
                prefixIcon: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (value.text.trim().isNotEmpty) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: emulsionColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ] else
                        FilmNegativeIcon(
                          size: 18,
                          color: tokens.textTertiary,
                        ),
                    ],
                  ),
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (value.text.isNotEmpty)
                      IconButton(
                        icon: Icon(
                          Icons.clear_rounded,
                          size: 16,
                          color: tokens.textTertiary,
                        ),
                        tooltip: '清空胶卷型号',
                        style: IconButton.styleFrom(
                          minimumSize: Size.square(
                            isCompact ? FilmVaultSpacing.minTouch : 32,
                          ),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _filmStockController.clear(),
                      ),
                    IconButton(
                      key: const ValueKey('new_roll_open_stock_picker'),
                      icon: Icon(
                        Icons.manage_search_rounded,
                        color: tokens.accentText,
                        size: 20,
                      ),
                      tooltip: '从胶卷库搜索选取',
                      style: IconButton.styleFrom(
                        minimumSize: Size.square(
                          isCompact ? FilmVaultSpacing.minTouch : 36,
                        ),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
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
      ],
    );
  }

  Widget _buildFormatField(FilmVaultTokens tokens, {required bool isCompact}) {
    final currentFmt = FilmFormat.findById(_selectedFormatId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(
          tokens,
          '画幅规格 *',
          trailing: '${currentFmt.displayName} · ${currentFmt.defaultFrames} 张',
        ),
        const SizedBox(height: 6),
        Wrap(
          key: const ValueKey('new_roll_format_wrap'),
          spacing: 6,
          runSpacing: 6,
          children: FilmFormat.presets.map((fmt) {
            final isSelected = fmt.id == _selectedFormatId;
            return Tooltip(
              message: '${fmt.displayName}（${fmt.defaultFrames} 张）',
              child: _PillOption(
                key: ValueKey('format_pill_${fmt.id}'),
                label: _shortFormatLabel(fmt),
                selected: isSelected,
                compact: isCompact,
                tokens: tokens,
                horizontalPadding: isCompact ? 11 : 8,
                onTap: () => setState(() => _selectedFormatId = fmt.id),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildStatusField(FilmVaultTokens tokens, {required bool isCompact}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '胶卷状态'),
        const SizedBox(height: 6),
        Container(
          key: const ValueKey('new_roll_status_segment'),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: tokens.bgSurfaceSubtle,
            borderRadius: BorderRadius.circular(tokens.glass.radiusControl),
            border: Border.all(color: tokens.borderSubtle, width: 1),
          ),
          child: Row(
            children: [
              for (final status in RollStatus.values) ...[
                if (status != RollStatus.values.first) const SizedBox(width: 2),
                Expanded(
                  child: Builder(
                    builder: (_) {
                      final selected = _selectedStatus == status;
                      final fg = _statusFg(tokens, status);
                      final bg = _statusBg(tokens, status);
                      final itemRadius = tokens.isLiquidGlass
                          ? BorderRadius.circular(tokens.glass.radiusControl - 3)
                          : FilmVaultRadii.xsAll;
                      return Semantics(
                        selected: selected,
                        button: true,
                        child: Material(
                          key: ValueKey('new_roll_status_${status.name}'),
                          color: selected ? bg : Colors.transparent,
                          borderRadius: itemRadius,
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () =>
                                setState(() => _selectedStatus = status),
                            borderRadius: itemRadius,
                            hoverColor: tokens.bgSurfaceHover,
                            child: SizedBox(
                              height: isCompact ? 40 : 30,
                              child: Center(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? fg
                                            : tokens.textTertiary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        status.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          height: 1.2,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: selected
                                              ? fg
                                              : tokens.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDateField(FilmVaultTokens tokens, {required bool isCompact}) {
    final dateDisplay = DateFormat('yyyy年MM月dd日').format(_startDate);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '开始拍摄时间 *'),
        const SizedBox(height: 6),
        TextFormField(
          key: ValueKey('new_roll_date_${_startDate.toIso8601String()}'),
          initialValue: dateDisplay,
          readOnly: true,
          showCursor: false,
          mouseCursor: SystemMouseCursors.click,
          onTap: _pickDate,
          style: FilmVaultType.mono(
            fontSize: isCompact ? 13.5 : 13,
            fontWeight: FontWeight.w500,
            color: tokens.textPrimary,
          ),
          decoration: _inputDecoration(
            tokens,
            isCompact: isCompact,
            prefixIcon: Icon(
              Icons.calendar_today_outlined,
              color: tokens.accentText,
              size: 17,
            ),
            suffixIcon: IconButton(
              icon: Icon(
                Icons.arrow_drop_down_rounded,
                color: tokens.accentText,
                size: 22,
              ),
              tooltip: '选择日期',
              style: IconButton.styleFrom(
                minimumSize: Size.square(
                  isCompact ? FilmVaultSpacing.minTouch : 34,
                ),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _pickDate,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCameraField(FilmVaultTokens tokens, {required bool isCompact}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '相机型号 *'),
        const SizedBox(height: 6),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _cameraController,
          builder: (context, camValue, _) {
            final currentText = camValue.text.trim().toLowerCase();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  key: const ValueKey('new_roll_camera_input'),
                  controller: _cameraController,
                  style: FilmVaultType.body(
                    desktop: !isCompact,
                    color: tokens.textPrimary,
                  ),
                  decoration: _inputDecoration(
                    tokens,
                    isCompact: isCompact,
                    hint: '如：Leica M6、Nikon FM2n',
                    prefixIcon: Icon(
                      Icons.camera_alt_outlined,
                      color: tokens.textSecondary,
                      size: 17,
                    ),
                    suffixIcon: camValue.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.clear_rounded,
                              size: 16,
                              color: tokens.textTertiary,
                            ),
                            tooltip: '清空相机型号',
                            style: IconButton.styleFrom(
                              minimumSize: Size.square(
                                isCompact ? FilmVaultSpacing.minTouch : 32,
                              ),
                              padding: EdgeInsets.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => _cameraController.clear(),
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
                const SizedBox(height: 8),
                Consumer<VaultProvider>(
                  builder: (context, provider, _) {
                    final userCameras = provider.cameras;
                    return Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ...userCameras.map((cam) {
                          final isSelected =
                              currentText == cam.name.trim().toLowerCase() ||
                                  currentText ==
                                      cam.fullName.trim().toLowerCase();
                          return _PillOption(
                            label: cam.fullName,
                            icon: Icons.camera_alt_outlined,
                            selected: isSelected,
                            compact: isCompact,
                            tokens: tokens,
                            onTap: () => _cameraController.text = cam.name,
                          );
                        }),
                        _PillOption(
                          label: userCameras.isEmpty ? '添加我的相机' : '添加相机',
                          icon: Icons.add_rounded,
                          selected: false,
                          compact: isCompact,
                          tokens: tokens,
                          accentText: true,
                          onTap: () async {
                            final newCam = await AddCameraDialog.show(context);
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
      ],
    );
  }

  Widget _buildLocationField(FilmVaultTokens tokens, {required bool isCompact}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '拍摄地点'),
        const SizedBox(height: 6),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _locationController,
          builder: (context, locValue, _) {
            return TextFormField(
              key: const ValueKey('new_roll_location_input'),
              controller: _locationController,
              style: FilmVaultType.body(
                desktop: !isCompact,
                color: tokens.textPrimary,
              ),
              decoration: _inputDecoration(
                tokens,
                isCompact: isCompact,
                hint: '如：东京 · 代官山 / 上海外滩',
                prefixIcon: Icon(
                  Icons.place_outlined,
                  color: tokens.textSecondary,
                  size: 17,
                ),
                suffixIcon: locValue.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.clear_rounded,
                          size: 16,
                          color: tokens.textTertiary,
                        ),
                        tooltip: '清空拍摄地点',
                        style: IconButton.styleFrom(
                          minimumSize: Size.square(
                            isCompact ? FilmVaultSpacing.minTouch : 32,
                          ),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _locationController.clear(),
                      )
                    : null,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildFilmLabAndRecipeField(
    FilmVaultTokens tokens, {
    required bool isCompact,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '冲洗店', trailing: '点击配方快速追加至备注'),
        const SizedBox(height: 6),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _filmLabController,
          builder: (context, labValue, _) {
            return TextFormField(
              key: const ValueKey('new_roll_lab_input'),
              controller: _filmLabController,
              style: FilmVaultType.body(
                desktop: !isCompact,
                color: tokens.textPrimary,
              ),
              decoration: _inputDecoration(
                tokens,
                isCompact: isCompact,
                hint: '如：白塔暗房、菲林实验室',
                prefixIcon: Icon(
                  Icons.storefront_outlined,
                  color: tokens.textSecondary,
                  size: 17,
                ),
                suffixIcon: labValue.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.clear_rounded,
                          size: 16,
                          color: tokens.textTertiary,
                        ),
                        tooltip: '清空冲洗店',
                        style: IconButton.styleFrom(
                          minimumSize: Size.square(
                            isCompact ? FilmVaultSpacing.minTouch : 32,
                          ),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _filmLabController.clear(),
                      )
                    : null,
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          key: const ValueKey('new_roll_recipe_tags'),
          spacing: 6,
          runSpacing: 6,
          children: _processRecipeTags.map((tag) {
            final active = _notesController.text.contains(tag);
            return _PillOption(
              key: ValueKey('recipe_tag_$tag'),
              label: tag,
              icon: active ? Icons.check_rounded : Icons.add_rounded,
              selected: active,
              compact: isCompact,
              tokens: tokens,
              horizontalPadding: 8,
              onTap: () => _appendRecipeTag(tag),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildScannerField(FilmVaultTokens tokens, {required bool isCompact}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '扫描仪'),
        const SizedBox(height: 6),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _scannerController,
          builder: (context, scannerValue, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  key: const ValueKey('new_roll_scanner_input'),
                  controller: _scannerController,
                  style: FilmVaultType.body(
                    desktop: !isCompact,
                    color: tokens.textPrimary,
                  ),
                  decoration: _inputDecoration(
                    tokens,
                    isCompact: isCompact,
                    hint: '如：Noritsu HS-1800 / SP-3000',
                    prefixIcon: Icon(
                      Icons.scanner_outlined,
                      color: tokens.textSecondary,
                      size: 17,
                    ),
                    suffixIcon: scannerValue.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.clear_rounded,
                              size: 16,
                              color: tokens.textTertiary,
                            ),
                            tooltip: '清空扫描仪',
                            style: IconButton.styleFrom(
                              minimumSize: Size.square(
                                isCompact ? FilmVaultSpacing.minTouch : 32,
                              ),
                              padding: EdgeInsets.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => _scannerController.clear(),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _scannerPresets.map((scanner) {
                    final isSelected = scannerValue.text.trim() == scanner;
                    return _PillOption(
                      label: scanner,
                      selected: isSelected,
                      compact: isCompact,
                      tokens: tokens,
                      horizontalPadding: 8,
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
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildNotesField(FilmVaultTokens tokens, {required bool isCompact}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(tokens, '备注栏'),
        const SizedBox(height: 6),
        TextFormField(
          key: const ValueKey('new_roll_notes_input'),
          controller: _notesController,
          onChanged: (_) => setState(() {}),
          maxLines: isCompact ? 3 : 2,
          style: FilmVaultType.body(
            desktop: !isCompact,
            color: tokens.textPrimary,
          ),
          decoration: _inputDecoration(
            tokens,
            isCompact: isCompact,
            hint: '记录冲洗配方、曝光补偿、配用镜头…',
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(
    FilmVaultTokens tokens, {
    required bool isEditing,
    required bool isCompact,
  }) {
    final buttonHeight = isCompact ? FilmVaultSpacing.minTouch : 38.0;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          isCompact ? 16 : 22,
          12,
          isCompact ? 16 : 22,
          isCompact ? 16 : 14,
        ),
        child: isCompact
            ? SizedBox(
                width: double.infinity,
                height: buttonHeight,
                child: _buildSubmitButton(
                  tokens,
                  isEditing: isEditing,
                  height: buttonHeight,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed:
                        _isSubmitting ? null : () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      minimumSize: Size(0, buttonHeight),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      foregroundColor: tokens.textSecondary,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(tokens.glass.radiusControl),
                      ),
                    ),
                    child: Text(
                      '取消',
                      style: FilmVaultType.body(
                        desktop: true,
                        color: tokens.textSecondary,
                      ).copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _buildSubmitButton(
                    tokens,
                    isEditing: isEditing,
                    height: buttonHeight,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildSubmitButton(
    FilmVaultTokens tokens, {
    required bool isEditing,
    required double height,
  }) {
    return ElevatedButton.icon(
      key: const ValueKey('new_roll_submit_button'),
      onPressed: _isSubmitting ? null : _submit,
      style: ElevatedButton.styleFrom(
        backgroundColor: tokens.accentBg,
        foregroundColor: tokens.textOnAccent,
        disabledBackgroundColor: tokens.accentBg.withValues(alpha: 0.5),
        disabledForegroundColor: tokens.textOnAccent,
        elevation: 0,
        shadowColor: Colors.transparent,
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.glass.radiusControl),
        ),
        textStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      ),
      icon: _isSubmitting
          ? const SizedBox.shrink()
          : Icon(
              isEditing ? Icons.check_rounded : Icons.camera_roll_outlined,
              size: 17,
            ),
      label: _isSubmitting
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                color: tokens.textOnAccent,
                strokeWidth: 2,
              ),
            )
          : Text(isEditing ? '保存修改' : '确认开启新卷'),
    );
  }
}

/// 紧凑单选/快捷胶囊（宽屏 28–30px 高，移动热区 >=44dp）
class _PillOption extends StatelessWidget {
  final String label;
  final bool selected;
  final bool compact;
  final FilmVaultTokens tokens;
  final IconData? icon;
  final double horizontalPadding;
  final bool accentText;
  final VoidCallback onTap;

  const _PillOption({
    super.key,
    required this.label,
    required this.selected,
    required this.compact,
    required this.tokens,
    this.icon,
    this.horizontalPadding = 10,
    this.accentText = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected || accentText ? tokens.accentText : tokens.textSecondary;
    final bg = selected ? tokens.accentSoft : tokens.bgSurfaceSubtle;
    final borderColor = selected ? tokens.accentBg : tokens.borderSubtle;
    final minH = compact ? FilmVaultSpacing.minTouch : 28.0;
    final radius = BorderRadius.circular(tokens.glass.radiusControl);

    return Material(
      color: bg,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        hoverColor: tokens.bgSurfaceHover,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minH),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: borderColor,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 13, color: fg),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: fg,
                      fontFeatures: FilmVaultType.tabularFigures,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 带实时搜索、A–Z 字母索引及乳剂色点的胶卷库选择器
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
    final tokens = FilmVaultTokens.of(context);
    final isCompact =
        MediaQuery.sizeOf(context).width < NewRollSheet.dialogBreakpoint;

    if (isCompact) {
      return showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: tokens.isLiquidGlass ? tokens.bgScrim : null,
        elevation: 0,
        builder: (_) => _FilmStockPickerSheet(
          filmStocks: filmStocks,
          initialQuery: initialQuery,
        ),
      );
    }

    return showDialog<String>(
      context: context,
      barrierColor: tokens.bgScrim,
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

  static const double _headerHeight = 30.0;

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
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = FilmVaultTokens.of(context);
    final screenSize = MediaQuery.sizeOf(context);
    final isCompact = screenSize.width < NewRollSheet.dialogBreakpoint;
    final listItemHeight = isCompact ? FilmVaultSpacing.minTouch : 38.0;
    final hPad = isCompact ? 16.0 : 20.0;

    final content = Column(
      children: [
        if (isCompact)
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 2),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: tokens.borderDefault,
              borderRadius: FilmVaultRadii.fullAll,
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 10, 8, 6),
          child: Row(
            children: [
              Icon(
                Icons.manage_search_rounded,
                color: tokens.accentText,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '选择胶卷型号（共 $_matchedCount 款）',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FilmVaultType.sectionTitle(color: tokens.textPrimary),
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  color: tokens.textSecondary,
                  size: 20,
                ),
                tooltip: '关闭',
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(FilmVaultSpacing.minTouch),
                  maximumSize: const Size.square(FilmVaultSpacing.minTouch),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 12),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchController,
            builder: (context, val, _) {
              return TextField(
                key: const ValueKey('stock_picker_search_input'),
                controller: _searchController,
                autofocus: true,
                style: FilmVaultType.body(
                  desktop: !isCompact,
                  color: tokens.textPrimary,
                ),
                onChanged: (text) {
                  setState(() => _rebuildEntries(text));
                  if (_scrollController.hasClients) {
                    _scrollController.jumpTo(0);
                  }
                },
                decoration: InputDecoration(
                  hintText: '搜索品牌、型号或电影卷代号（如 Portra、5207、HP5）',
                  hintStyle: FilmVaultType.caption(color: tokens.textTertiary),
                  filled: true,
                  fillColor: tokens.bgSurfaceSubtle,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: tokens.accentText,
                    size: 18,
                  ),
                  suffixIcon: val.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear_rounded,
                            size: 16,
                            color: tokens.textTertiary,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _rebuildEntries(''));
                          },
                        )
                      : null,
                  enabledBorder: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(tokens.glass.radiusControl),
                    borderSide: BorderSide(color: tokens.borderSubtle, width: 1),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(tokens.glass.radiusControl),
                    borderSide: BorderSide(color: tokens.accentBg, width: 1.5),
                  ),
                ),
              );
            },
          ),
        ),
        Divider(height: 1, thickness: 1, color: tokens.borderSubtle),
        Expanded(
          child: _buildListArea(
            tokens,
            isCompact: isCompact,
            listItemHeight: listItemHeight,
          ),
        ),
      ],
    );

    if (isCompact) {
      final sheetChild = SizedBox(
        height: screenSize.height * 0.80,
        child: Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: Material(type: MaterialType.transparency, child: content),
        ),
      );
      if (tokens.isLiquidGlass) {
        return GlassSurface(
          key: const ValueKey('stock_picker_sheet'),
          tier: GlassTier.modal,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(tokens.glass.radiusModal),
          ),
          child: sheetChild,
        );
      }
      return Container(
        key: const ValueKey('stock_picker_sheet'),
        height: screenSize.height * 0.80,
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        decoration: BoxDecoration(
          color: tokens.bgSurfaceElevated,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(FilmVaultRadii.rLg),
          ),
          border: Border(
            top: BorderSide(color: tokens.borderDefault, width: 1),
          ),
        ),
        child: Material(type: MaterialType.transparency, child: content),
      );
    }

    final modalRadius = BorderRadius.circular(tokens.glass.radiusModal);
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: screenSize.height * 0.78,
        ),
        child: tokens.isLiquidGlass
            ? GlassSurface(
                key: const ValueKey('stock_picker_dialog'),
                tier: GlassTier.modal,
                borderRadius: modalRadius,
                child: SizedBox(
                  width: 460,
                  height: screenSize.height * 0.78,
                  child: Material(type: MaterialType.transparency, child: content),
                ),
              )
            : Container(
                key: const ValueKey('stock_picker_dialog'),
                height: screenSize.height * 0.78,
                decoration: BoxDecoration(
                  color: tokens.bgSurfaceElevated,
                  borderRadius: FilmVaultRadii.lgAll,
                  border: Border.all(color: tokens.borderDefault, width: 1),
                  boxShadow: tokens.modalShadow,
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(type: MaterialType.transparency, child: content),
              ),
      ),
    );
  }

  Widget _buildListArea(
    FilmVaultTokens tokens, {
    required bool isCompact,
    required double listItemHeight,
  }) {
    if (_entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 36,
                color: tokens.textTertiary,
              ),
              const SizedBox(height: 12),
              Text(
                '未找到匹配的预设胶卷，可直接自定义型号',
                textAlign: TextAlign.center,
                style: FilmVaultType.body(
                  desktop: !isCompact,
                  color: tokens.textSecondary,
                ),
              ),
              if (_searchController.text.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tokens.accentBg,
                    foregroundColor: tokens.textOnAccent,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(tokens.glass.radiusControl),
                    ),
                  ),
                  onPressed: () =>
                      Navigator.of(context).pop(_searchController.text.trim()),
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: _entries.length,
            itemBuilder: (context, index) {
              final entry = _entries[index];
              if (entry is _StockHeaderEntry) {
                return SizedBox(
                  height: _headerHeight,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Text(
                        entry.letter,
                        style: FilmVaultType.microMono(
                          color: tokens.accentText,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                );
              }

              final stock = (entry as _StockItemEntry).stock;
              final dotColor = tokens.emulsionColor(stock);
              final isCurrent =
                  stock.toLowerCase() == widget.initialQuery.toLowerCase();
              final listRadius = BorderRadius.circular(tokens.glass.radiusControl);
              return SizedBox(
                height: listItemHeight,
                child: Material(
                  color: isCurrent ? tokens.accentSoft : Colors.transparent,
                  borderRadius: listRadius,
                  child: InkWell(
                    borderRadius: listRadius,
                    hoverColor: tokens.bgSurfaceSubtle,
                    onTap: () => Navigator.of(context).pop(stock),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          Container(
                            key: ValueKey('stock_dot_$stock'),
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              stock,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FilmVaultType.body(
                                desktop: !isCompact,
                                color: isCurrent
                                    ? tokens.accentText
                                    : tokens.textPrimary,
                              ).copyWith(
                                fontWeight: isCurrent
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                          if (isCurrent)
                            Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: tokens.accentText,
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
          VerticalDivider(width: 1, thickness: 1, color: tokens.borderSubtle),
          _buildLetterIndexBar(
            tokens,
            isCompact: isCompact,
            listItemHeight: listItemHeight,
          ),
        ],
      ],
    );
  }

  Widget _buildLetterIndexBar(
    FilmVaultTokens tokens, {
    required bool isCompact,
    required double listItemHeight,
  }) {
    final barWidth = isCompact ? 44.0 : 32.0;
    final preferredItemHeight = isCompact ? 30.0 : 26.0;

    return SizedBox(
      key: const ValueKey('stock_letter_index_bar'),
      width: barWidth,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxHeight = constraints.maxHeight - 16;
          final totalPreferred = _allLetters.length * preferredItemHeight;
          final itemHeight =
              totalPreferred > maxHeight && _allLetters.isNotEmpty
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
              padding: const EdgeInsets.symmetric(vertical: 8),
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
                          key: ValueKey('stock_index_letter_$letter'),
                          width: barWidth,
                          height: itemHeight,
                          child: Center(
                            child: Text(
                              letter,
                              style: FilmVaultType.microMono(
                                color: tokens.textSecondary,
                              ),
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
