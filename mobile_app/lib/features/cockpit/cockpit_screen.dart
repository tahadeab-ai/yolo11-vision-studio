import '../../core/services/model_store.dart';
import '../settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/services/camera_permission_service.dart';
import '../../core/services/nihui_native_controller.dart';
import '../../core/theme/design_tokens.dart';
import 'cockpit_media_fence.dart';

enum _ModelPreparationFailure {
  interruptedScratch,
  verification,
  load;

  String message(bool ar) => switch (this) {
    _ModelPreparationFailure.interruptedScratch =>
      ar
          ? 'تعذر تجهيز مساحة التنزيلات المتوقفة بأمان. اختر نموذجًا مثبتًا أو تواصل مع الدعم لاستعادة المساحة دون مسح بيانات التطبيق.'
          : 'Interrupted download storage cannot be admitted safely. Choose an installed model or contact support to recover space without clearing app data.',
    _ModelPreparationFailure.verification =>
      ar
          ? 'تعذر التحقق من ملفات النموذج'
          : 'Model files could not be verified.',
    _ModelPreparationFailure.load =>
      ar
          ? 'تعذر تحميل النموذج. تحقق من الاتصال والمساحة المتاحة.'
          : 'Could not load the model. Check your connection and free space.',
  };
}

class CockpitScreen extends StatefulWidget {
  const CockpitScreen({super.key});

  @override
  State<CockpitScreen> createState() => _CockpitScreenState();
}

class _CockpitScreenState extends State<CockpitScreen>
    with WidgetsBindingObserver {
  bool _hasPermission = false;
  bool _isCheckingPermission = true;
  bool _isArabic = false;
  bool _isPaused = false;
  bool _isLoadingModel = false;
  bool _ready = false;
  bool _checkedUpdates = false;
  double? _progress;
  _ModelPreparationFailure? _failure;

  // Mode: Live Camera vs Media Studio
  bool _isMediaStudio = false;
  final _mediaFence = CockpitMediaFence();

  bool get _canDispatchMedia =>
      mounted &&
      _ready &&
      !_isLoadingModel &&
      _isMediaStudio &&
      _mediaFence.canSelectMedia;
  int _selectedSampleIndex = 0;
  String _activeMediaName = 'sample_street.jpg';

  final List<Map<String, String>> _samples = [
    {
      'name': 'Street',
      'nameAr': 'الشارع',
      'path': 'assets/samples/sample_street.jpg',
      'type': 'image',
    },
    {
      'name': 'Workspace',
      'nameAr': 'المكتب',
      'path': 'assets/samples/sample_workspace.jpg',
      'type': 'image',
    },
    {
      'name': 'Retail',
      'nameAr': 'المتجر',
      'path': 'assets/samples/sample_retail.jpg',
      'type': 'image',
    },
  ];

  NihuiTask _selectedTask = NihuiTask.coco;
  NihuiModel _selectedModel = NihuiModel.n320; // Default to n-320
  NihuiBackend _selectedBackend = NihuiBackend.cpu;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isArabic =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'ar';
    _prepare();
  }

  @override
  void dispose() {
    _mediaFence.retire();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_ready) return;
    if (state == AppLifecycleState.resumed) {
      if (!_hasPermission && !_isCheckingPermission) {
        CameraPermissionService.checkPermission().then((granted) {
          if (mounted && granted) setState(() => _hasPermission = true);
        });
      }
      if (!_isPaused) {
        NihuiNativeController.setPaused(false);
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      NihuiNativeController.setPaused(true);
    }
  }

  Future<void> _checkAndRequestCameraPermission() async {
    setState(() => _isCheckingPermission = true);
    final granted = await CameraPermissionService.checkPermission();
    final allowed =
        granted || await CameraPermissionService.requestPermission();
    if (!mounted) return;
    setState(() {
      _hasPermission = allowed;
      _isCheckingPermission = false;
    });
  }

  Future<void> _prepare({bool download = false}) async {
    if (_isLoadingModel || _mediaFence.modePending) return;
    _mediaFence.invalidateSelections();
    setState(() {
      _isLoadingModel = true;
      _failure = null;
      _progress = null;
    });
    try {
      final available = await ModelStore.prepare(
        _selectedTask,
        download: download,
        progress: (value) {
          if (mounted) setState(() => _progress = value);
        },
      );
      if (!mounted) return;
      if (!available) {
        setState(() => _ready = false);
        return;
      }
      final loaded = await NihuiNativeController.reloadModel(
        taskId: _selectedTask.id,
        modelId: _selectedModel.id,
        cpuGpu: _selectedBackend.id,
      );
      if (!mounted) return;
      if (!loaded) throw StateError('NCNN');
      setState(() => _ready = true);
      if (_isCheckingPermission) await _checkAndRequestCameraPermission();
      if (mounted && !_checkedUpdates) {
        _checkedUpdates = true;
        checkUpdates(context, _isArabic);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _ready = false;
          _failure = e is ModelScratchAdmissionException
              ? _ModelPreparationFailure.interruptedScratch
              : e is FormatException
              ? _ModelPreparationFailure.verification
              : _ModelPreparationFailure.load;
        });
      }
    } finally {
      if (mounted) setState(() => _isLoadingModel = false);
    }
  }

  void _onTaskChanged(NihuiTask task) {
    if (_selectedTask == task || _isLoadingModel) return;
    _selectedTask = task;
    _ready = false;
    _prepare();
  }

  void _onModelChanged(NihuiModel model) {
    if (_selectedModel == model || _isLoadingModel) return;
    _selectedModel = model;
    _prepare();
  }

  void _onBackendChanged(NihuiBackend backend) {
    if (_selectedBackend == backend || _isLoadingModel) return;
    _selectedBackend = backend;
    _prepare();
  }

  void _settings() => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => SettingsScreen(_isArabic)),
  );

  Widget _modelPrompt() {
    final ar = _isArabic;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            elevation: 0,
            color: colors.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Icon(
                      _failure == null
                          ? Icons.inventory_2_outlined
                          : Icons.error_outline,
                      size: 36,
                      color: _failure == null ? colors.primary : colors.error,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isLoadingModel
                        ? (ar ? 'جارٍ تجهيز النموذج' : 'Preparing model')
                        : _failure != null
                        ? (ar ? 'تعذر تجهيز النموذج' : 'Model unavailable')
                        : (ar
                              ? 'ملفات النموذج مطلوبة'
                              : 'Model files required'),
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'YOLO11n • ${ar ? _selectedTask.labelAr : _selectedTask.labelEn}',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  if (_isLoadingModel) ...[
                    LinearProgressIndicator(value: _progress),
                    const SizedBox(height: 12),
                    Text(
                      _progress != null
                          ? '${(_progress! * 100).round()}%'
                          : (ar
                                ? 'جارٍ التحقق من الملفات وتحميل المحرك'
                                : 'Checking files and loading the engine…'),
                    ),
                  ] else ...[
                    Text(
                      _failure?.message(ar) ??
                          (ar
                              ? 'نزّل ملفات المهمة المحددة من Hugging Face. يتم التحقق من سلامتها قبل تحميلها محليًا.'
                              : 'Download files for the selected task from Hugging Face. Their integrity is checked before loading locally.'),
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () => _prepare(download: true),
                      icon: const Icon(Icons.download),
                      label: Text(
                        _failure != null
                            ? (ar ? 'إعادة المحاولة' : 'Retry')
                            : (ar ? 'تنزيل النموذج' : 'Download model'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onSwitchMode(bool toMediaStudio) async {
    if (!mounted || !_ready || _isLoadingModel) return;
    final claim = _mediaFence.beginMode(toMediaStudio);
    if (claim == null) return;
    // Keep the last acknowledged mode visible while the native command settles.
    setState(() {});
    final acknowledged = await NihuiNativeController.setMediaMode(
      toMediaStudio,
    );
    final current = _mediaFence.settleMode(claim, acknowledged: acknowledged);
    if (!mounted) return;
    if (!current) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isArabic
                ? 'لم يتم تأكيد تبديل الوضع. اختر الوضع مرة أخرى.'
                : 'Mode change was not confirmed. Choose a mode again.',
          ),
        ),
      );
      return;
    }
    setState(() => _isMediaStudio = toMediaStudio);
    if (toMediaStudio &&
        _canDispatchMedia &&
        _mediaFence.isCurrentSelection(claim.selectionRevision)) {
      await _loadSamplePhoto(_selectedSampleIndex);
    }
  }

  Future<void> _loadSamplePhoto(int index) async {
    if (!_canDispatchMedia || _mediaFence.beginSelection() == null) return;
    _selectedSampleIndex = index;
    final sample = _samples[index];
    setState(() {
      _activeMediaName = _isArabic ? sample['nameAr']! : sample['name']!;
    });
    // No await between admission and dispatch. A dispatched native call cannot
    // be undone by this local fence.
    await NihuiNativeController.feedPhoto(path: sample['path']!, isAsset: true);
  }

  Future<void> _pickGalleryMedia(String type) async {
    final request = CockpitMediaRequest.fromNativeCode(type);
    if (request == null || !_canDispatchMedia) return;
    final claim = _mediaFence.beginPicker();
    if (claim == null) return;
    final res = await NihuiNativeController.pickMedia(request.name);
    final current = _mediaFence.settlePicker(claim);
    if (!current || !_canDispatchMedia) return;
    final selected = CockpitPickedMedia.parse(request, res);
    if (selected == null) return;
    final path = selected.path;
    setState(() {
      _activeMediaName = path.split('/').last.split('\\').last;
    });
    if (selected.kind == CockpitPickedMediaKind.video) {
      await NihuiNativeController.startVideo(path: path, isAsset: false);
    } else {
      await NihuiNativeController.feedPhoto(path: path, isAsset: false);
    }
  }

  Future<void> _onFlipCamera() async {
    if (!_ready || _isLoadingModel || _mediaFence.modePending) return;
    if (!_isMediaStudio && _mediaFence.canSelectLive) {
      await NihuiNativeController.switchCamera();
    } else if (_canDispatchMedia) {
      _showMediaPickerMenu();
    }
  }

  Future<void> _onTogglePause() async {
    final next = !_isPaused;
    setState(() => _isPaused = next);
    await NihuiNativeController.setPaused(next);
  }

  void _onToggleLanguage() {
    setState(() => _isArabic = !_isArabic);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isArabic ? 'استوديو الرؤية' : 'Vision Studio',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          actions: [
            IconButton(
              onPressed: _onToggleLanguage,
              tooltip: _isArabic ? 'English' : 'العربية',
              icon: const Icon(Icons.language_rounded),
            ),
            IconButton(
              onPressed: _settings,
              tooltip: _isArabic ? 'الإعدادات' : 'Settings',
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              // ==========================================
              // ZONE 1: TOP CONTROL HEADER (Fixed Height)
              // ==========================================
              _buildTopControlHeader(),

              // ==========================================
              // ZONE 2: CENTER 3:4 VIEWPORT CARD (Expanded)
              // ==========================================
              if (!_ready)
                Expanded(child: _modelPrompt())
              else
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: AspectRatio(
                        aspectRatio: 3.0 / 4.0,
                        child: Container(
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A0C10),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppTokens.hairline.withValues(alpha: 0.7),
                              width: 1.5,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black87,
                                blurRadius: 12,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Native SurfaceView platform view
                              if (_hasPermission || _isMediaStudio)
                                const AndroidView(
                                  viewType: 'nihui_camera_surface',
                                  creationParamsCodec: StandardMessageCodec(),
                                )
                              else if (_isCheckingPermission)
                                _buildLoadingView()
                              else
                                SingleChildScrollView(
                                  child: _buildPermissionPromptView(),
                                ),

                              // Model Loading Indicator
                              if (_isLoadingModel) _buildModelLoadingOverlay(),

                              // Active Media Mode Badge
                              if (_isMediaStudio && _mediaFence.canSelectMedia)
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black87.withValues(
                                        alpha: 0.8,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppTokens.accent.withValues(
                                          alpha: 0.6,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.photo_library_rounded,
                                          size: 12,
                                          color: AppTokens.accent,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _activeMediaName,
                                          style: const TextStyle(
                                            fontFamily: AppTokens.fontMono,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: AppTokens.accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              // ==========================================
              // ZONE 3: BOTTOM STUDIO BAR (Fixed Height)
              // ==========================================
              if (_ready) _buildBottomStudioBar(),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // ZONE 1: TOP CONTROL HEADER
  // -------------------------------------------------------------
  Widget _buildTopControlHeader() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ar = _isArabic;
    final summary =
        '${ar ? _selectedTask.labelAr : _selectedTask.labelEn} · ${_selectedModel.label} · ${_selectedBackend.labelEn}';
    final status = _isLoadingModel
        ? (ar ? 'جارٍ التجهيز' : 'Preparing')
        : _ready
        ? (ar ? 'تم تحميل النموذج' : 'Model loaded')
        : (ar ? 'لم يتم التحميل' : 'Not loaded');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Align(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: OutlinedButton(
            key: const ValueKey('vision-configuration'),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.onSurface,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: _isLoadingModel || _mediaFence.modePending
                ? null
                : _chooseConfiguration,
            child: Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  color: colors.onSurfaceVariant,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ar ? 'إعدادات الرؤية' : 'Vision configuration',
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(summary, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 2),
                      Text(
                        status,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _chooseConfiguration() async {
    if (_isLoadingModel || _mediaFence.modePending) return;
    final ar = _isArabic;
    final choice = await showModalBottomSheet<Object>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        Widget heading(String label) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(label, style: theme.textTheme.titleMedium),
        );
        Widget option(
          Object value,
          String label,
          bool selected,
          IconData icon,
        ) => ListTile(
          key: ValueKey('vision-option-$value'),
          selected: selected,
          leading: Icon(icon),
          title: Text(label),
          trailing: selected ? const Icon(Icons.check_rounded) : null,
          onTap: () => Navigator.pop(sheetContext, value),
        );
        return Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
          child: FractionallySizedBox(
            heightFactor: 0.85,
            child: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                children: [
                  heading(ar ? 'إعدادات الرؤية' : 'Vision configuration'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      ar
                          ? 'اختر خيارًا واحدًا لتجهيزه. لن يتم تنزيل الملفات دون موافقتك.'
                          : 'Choose one setting to prepare. Files are not downloaded without your approval.',
                    ),
                  ),
                  heading(ar ? 'المهمة' : 'Task'),
                  for (final task in NihuiTask.values)
                    option(
                      task,
                      ar ? task.labelAr : task.labelEn,
                      task == _selectedTask,
                      switch (task) {
                        NihuiTask.coco => Icons.crop_free_rounded,
                        NihuiTask.seg => Icons.brush_rounded,
                        NihuiTask.pose => Icons.accessibility_new_rounded,
                        NihuiTask.cls => Icons.category_rounded,
                        NihuiTask.obb => Icons.rotate_90_degrees_ccw_rounded,
                      },
                    ),
                  const Divider(),
                  heading(ar ? 'دقة الإدخال' : 'Input resolution'),
                  for (final model in NihuiModel.values)
                    option(
                      model,
                      model.label,
                      model == _selectedModel,
                      Icons.memory_outlined,
                    ),
                  const Divider(),
                  heading(ar ? 'المعالج المطلوب' : 'Requested backend'),
                  for (final backend in NihuiBackend.values)
                    option(
                      backend,
                      ar ? backend.labelAr : backend.labelEn,
                      backend == _selectedBackend,
                      Icons.developer_board_outlined,
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      ar
                          ? 'السرعة ودعم GPU يعتمدان على الجهاز.'
                          : 'Speed and GPU support depend on the device.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (!mounted || _isLoadingModel || _mediaFence.modePending) return;
    if (choice is NihuiTask) {
      _onTaskChanged(choice);
    } else if (choice is NihuiModel) {
      _onModelChanged(choice);
    } else if (choice is NihuiBackend) {
      _onBackendChanged(choice);
    }
  }

  // -------------------------------------------------------------
  // ZONE 3: BOTTOM STUDIO BAR
  // -------------------------------------------------------------
  Widget _buildBottomStudioBar() {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Sub-row 1: Mode Switcher Tabs
          Container(
            height: 36,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: colors.surfaceContainer,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Row(
              children: [
                // Live Camera Tab
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _mediaFence.modePending || _isLoadingModel
                        ? null
                        : () => _onSwitchMode(false),
                    child: Container(
                      decoration: BoxDecoration(
                        color: !_isMediaStudio
                            ? colors.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.videocam_rounded,
                            size: 16,
                            color: !_isMediaStudio
                                ? colors.onPrimary
                                : colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _isArabic ? 'الكاميرا الحية' : 'Live Camera',
                            style: TextStyle(
                              fontFamily: AppTokens.fontCairo,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: !_isMediaStudio
                                  ? colors.onPrimary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Media Studio Tab
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _mediaFence.modePending || _isLoadingModel
                        ? null
                        : () => _onSwitchMode(true),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _isMediaStudio
                            ? colors.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.auto_awesome_motion_rounded,
                            size: 16,
                            color: _isMediaStudio
                                ? colors.onPrimary
                                : colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _isArabic ? 'مختبر الصور والفيديو' : 'Media Studio',
                            style: TextStyle(
                              fontFamily: AppTokens.fontCairo,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: _isMediaStudio
                                  ? colors.onPrimary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (_mediaFence.modePending)
            Text(_isArabic ? 'جارٍ تبديل الوضع…' : 'Switching mode…'),

          // Sub-row 1b (Media Studio Sample & Source Strip)
          if (_isMediaStudio && _mediaFence.canSelectMedia) ...[
            const SizedBox(height: 5),
            Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    ...List.generate(_samples.length, (i) {
                      final sample = _samples[i];
                      final isSel = i == _selectedSampleIndex;
                      final name = _isArabic
                          ? sample['nameAr']!
                          : sample['name']!;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _loadSamplePhoto(i),
                        child: Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isSel
                                ? colors.primary.withValues(alpha: 0.3)
                                : colors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSel
                                  ? colors.primary
                                  : colors.outlineVariant,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.image_outlined,
                                size: 12,
                                color: isSel
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                name,
                                style: TextStyle(
                                  fontFamily: AppTokens.fontCairo,
                                  fontSize: 11,
                                  fontWeight: isSel
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: isSel
                                      ? colors.primary
                                      : colors.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _pickGalleryMedia('image'),
                      child: Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 12,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _isArabic ? 'صورة من المعرض' : 'Gallery Photo',
                              style: TextStyle(
                                fontFamily: AppTokens.fontCairo,
                                fontSize: 11,
                                color: colors.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _pickGalleryMedia('video'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.video_library_outlined,
                              size: 12,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _isArabic ? 'فيديو من المعرض' : 'Gallery Video',
                              style: TextStyle(
                                fontFamily: AppTokens.fontCairo,
                                fontSize: 11,
                                color: colors.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 5),

          // Sub-row 2: Context Controls (Language, Flip/Pick, Pause/Resume, Info)
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: colors.surfaceContainer,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                // Flip Camera (Live) OR Pick Media (Studio)
                IconButton(
                  tooltip: _isMediaStudio
                      ? (_isArabic ? 'اختيار وسائط' : 'Pick Media')
                      : (_isArabic ? 'تبديل الكاميرا' : 'Flip Camera'),
                  icon: Icon(
                    _isMediaStudio
                        ? Icons.add_photo_alternate_rounded
                        : Icons.flip_camera_ios_outlined,
                    color: colors.onSurface,
                    size: 20,
                  ),
                  onPressed: _onFlipCamera,
                ),

                // Pause / Play Stream
                IconButton(
                  tooltip: _isPaused
                      ? (_isArabic ? 'استئناف' : 'Resume')
                      : (_isArabic ? 'إيقاف مؤقت' : 'Pause'),
                  icon: Icon(
                    _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    color: _isPaused ? colors.error : colors.primary,
                    size: 24,
                  ),
                  onPressed: _onTogglePause,
                ),

                // Info Dialog
                IconButton(
                  tooltip: _isArabic ? 'معلومات المحرك' : 'Engine information',
                  icon: Icon(
                    Icons.info_outline_rounded,
                    color: colors.onSurface,
                    size: 20,
                  ),
                  onPressed: _showInfoDialog,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showMediaPickerMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161922),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_rounded,
                  color: AppTokens.accent,
                ),
                title: Text(
                  _isArabic ? 'التقاط صورة بالكاميرا' : 'Take Camera Snapshot',
                  style: const TextStyle(
                    fontFamily: AppTokens.fontCairo,
                    color: Colors.white,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _pickGalleryMedia('camera');
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_rounded,
                  color: AppTokens.accent,
                ),
                title: Text(
                  _isArabic
                      ? 'اختيار صورة من المعرض'
                      : 'Pick Photo from Gallery',
                  style: const TextStyle(
                    fontFamily: AppTokens.fontCairo,
                    color: Colors.white,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _pickGalleryMedia('image');
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.video_library_rounded,
                  color: AppTokens.accent,
                ),
                title: Text(
                  _isArabic
                      ? 'اختيار فيديو من المعرض'
                      : 'Pick Video from Gallery',
                  style: const TextStyle(
                    fontFamily: AppTokens.fontCairo,
                    color: Colors.white,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _pickGalleryMedia('video');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModelLoadingOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTokens.accent, width: 1.0),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTokens.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  _isArabic ? 'جاري تحميل النموذج...' : 'Switching Model...',
                  style: const TextStyle(
                    fontFamily: AppTokens.fontCairo,
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF161922),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTokens.hairline),
          ),
          title: Text(
            _isArabic ? 'معلومات محرك YOLO11 NCNN' : 'YOLO11 NCNN Engine Info',
            style: const TextStyle(
              fontFamily: AppTokens.fontCairo,
              color: AppTokens.accent,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _infoRow(
                _isArabic ? 'الوضع النشط:' : 'Active Mode:',
                _isMediaStudio ? 'Media Studio Lab' : 'Live Camera',
              ),
              _infoRow(
                _isArabic ? 'المهمة الحالية:' : 'Active Task:',
                '${_selectedTask.id}: ${_selectedTask.labelEn}',
              ),
              _infoRow(
                _isArabic ? 'النموذج المحدد:' : 'Selected model:',
                _selectedModel.label,
              ),
              _infoRow(
                _isArabic ? 'المعالج المطلوب:' : 'Requested backend:',
                _selectedBackend.labelEn,
              ),
              const Divider(color: AppTokens.hairline, height: 20),
              Text(
                _isArabic
                    ? 'يستخدم التطبيق محرك NCNN عبر SurfaceView. الأداء ودقة العرض يعتمدان على الجهاز والوسائط.'
                    : 'The app uses the NCNN engine through SurfaceView. Performance and display depend on the device and media.',
                style: const TextStyle(
                  fontFamily: AppTokens.fontCairo,
                  color: AppTokens.muted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                _isArabic ? 'إغلاق' : 'Close',
                style: const TextStyle(
                  fontFamily: AppTokens.fontCairo,
                  color: AppTokens.accent,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: AppTokens.fontCairo,
              color: AppTokens.muted,
              fontSize: 12,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: AppTokens.fontMono,
              color: AppTokens.text,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingView() {
    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppTokens.accent),
            const SizedBox(height: 16),
            Text(
              _isArabic
                  ? 'جاري التحقق من الصلاحيات...'
                  : 'Checking camera permission...',
              style: const TextStyle(
                fontFamily: AppTokens.fontCairo,
                color: AppTokens.muted,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionPromptView() {
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_off_outlined,
              size: 64,
              color: AppTokens.warn,
            ),
            const SizedBox(height: 16),
            Text(
              _isArabic ? 'إذن الكاميرا مطلوب' : 'Camera Permission Required',
              style: const TextStyle(
                fontFamily: AppTokens.fontCairo,
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _isArabic
                  ? 'يتطلب التطبيق الوصول إلى الكاميرا لتشغيل الكشف الحي والمباشر.'
                  : 'The app requires camera access for live real-time YOLO detection.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppTokens.fontCairo,
                color: AppTokens.muted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _checkAndRequestCameraPermission,
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: Text(
                _isArabic ? 'منح الإذن' : 'Grant Permission',
                style: const TextStyle(
                  fontFamily: AppTokens.fontCairo,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTokens.accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
            TextButton(
              onPressed: CameraPermissionService.openAppSettings,
              child: Text(
                _isArabic ? 'إعدادات الأذونات' : 'Open permission settings',
                style: const TextStyle(color: AppTokens.accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
