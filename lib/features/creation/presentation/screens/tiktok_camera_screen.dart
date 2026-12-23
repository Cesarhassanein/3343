import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import 'media_edit_screen.dart';

class TikTokCameraScreen extends StatefulWidget {
  final bool isStoryMode;
  final bool? initialDarkMode;

  const TikTokCameraScreen({
    super.key,
    this.isStoryMode = false,
    this.initialDarkMode,
  });

  @override
  State<TikTokCameraScreen> createState() => _TikTokCameraScreenState();
}

class _TikTokCameraScreenState extends State<TikTokCameraScreen>
    with SingleTickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();

  late bool _isDarkMode;
  bool _isFrontCamera = false;
  String _flashMode = 'off'; // 'off', 'on', 'auto'
  int _timerSeconds = 0; // 0 = off, 1-10
  double _speed = 1.0;
  final String _selectedSound = "الصوت الأصلي • ودق";

  // Duration selector
  late List<String> _durationOptions;
  late int _selectedDurationIndex;

  // Recording state
  bool _isRecording = false;
  int _recordingProgressMs = 0;
  Timer? _recordingTimer;
  Timer? _countdownTimer;
  int _currentCountdown = 0;

  // Animation controller for camera flip
  late AnimationController _flipController;

  // Real-time camera filters
  String _activeFilterName = 'طبيعي';
  ColorFilter? _activeColorFilter;

  // Live CameraController
  List<CameraDescription> _cameras = [];
  CameraController? _cameraController;
  bool _cameraReady = false;
  bool _cameraError = false;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    // Support URL param ?theme=light or ?theme=dark
    final themeParam = Uri.base.queryParameters['theme'];
    if (widget.initialDarkMode != null) {
      _isDarkMode = widget.initialDarkMode!;
    } else if (themeParam == 'light') {
      _isDarkMode = false;
    } else if (themeParam == 'dark') {
      _isDarkMode = true;
    } else {
      _isDarkMode = AuthSessionTheme.isDarkMode;
    }

    if (widget.isStoryMode) {
      _durationOptions = ["15 ثانية", "30 ثانية", "60 ثانية"];
      _selectedDurationIndex = 1; // 30 ثانية selected by default in Story mode as in mockups
    } else {
      // In RTL order: rightmost is first element in the list:
      _durationOptions = ["15 ثانية", "60 ثانية", "3 دقائق", "10 دقائق"];
      _selectedDurationIndex = 0; // 15 ثانية selected by default in Reel mode as in mockups
    }
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      if (!kIsWeb) {
        await <Permission>[Permission.camera, Permission.microphone].request();
      }
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        if (mounted) setState(() => _cameraError = true);
        return;
      }

      final desiredLens = _isFrontCamera
          ? CameraLensDirection.front
          : CameraLensDirection.back;
      final selected = _cameras.firstWhere(
        (c) => c.lensDirection == desiredLens,
        orElse: () => _cameras.first,
      );

      final prev = _cameraController;
      _cameraController = null;
      _cameraReady = false;
      if (mounted) setState(() {});
      await prev?.dispose();

      final controller = CameraController(
        selected,
        ResolutionPreset.high,
        enableAudio: !widget.isStoryMode,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _cameraController = controller;
      _cameraReady = true;
      _cameraError = false;
      setState(() {});
    } catch (_) {
      if (mounted) {
        setState(() {
          _cameraReady = false;
          _cameraError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _countdownTimer?.cancel();
    _cameraController?.dispose();
    _flipController.dispose();
    super.dispose();
  }

  int get _maxDurationMs {
    if (widget.isStoryMode) {
      if (_selectedDurationIndex == 0) return 15000;
      if (_selectedDurationIndex == 1) return 30000;
      return 60000;
    } else {
      if (_selectedDurationIndex == 0) return 15000;
      if (_selectedDurationIndex == 1) return 60000;
      if (_selectedDurationIndex == 2) return 180000;
      return 600000;
    }
  }

  void _toggleCameraFlip() {
    setState(() {
      _isFrontCamera = !_isFrontCamera;
    });
    _flipController.forward(from: 0.0);
    _initCamera();
  }

  void _cycleFlash() {
    setState(() {
      if (_flashMode == 'off') {
        _flashMode = 'on';
      } else if (_flashMode == 'on') {
        _flashMode = 'auto';
      } else {
        _flashMode = 'off';
      }
    });
    final ctrl = _cameraController;
    if (ctrl != null && _cameraReady) {
      final mode = _flashMode == 'on'
          ? FlashMode.torch
          : (_flashMode == 'auto' ? FlashMode.auto : FlashMode.off);
      ctrl.setFlashMode(mode).catchError((_) {});
    }
  }

  void _showCameraFiltersSheet() {
    final filters = [
      {'name': 'طبيعي', 'filter': null},
      {
        'name': 'سينمائي',
        'filter': const ColorFilter.matrix([
          1.2, 0, 0, 0, 10,
          0, 1.1, 0, 0, 5,
          0, 0, 0.9, 0, -10,
          0, 0, 0, 1, 0,
        ]),
      },
      {
        'name': 'دافئ',
        'filter': const ColorFilter.matrix([
          1.3, 0, 0, 0, 20,
          0, 1.1, 0, 0, 10,
          0, 0, 0.8, 0, -20,
          0, 0, 0, 1, 0,
        ]),
      },
      {
        'name': 'أبيض وأسود',
        'filter': const ColorFilter.matrix([
          0.33, 0.59, 0.11, 0, 0,
          0.33, 0.59, 0.11, 0, 0,
          0.33, 0.59, 0.11, 0, 0,
          0, 0, 0, 1, 0,
        ]),
      },
      {
        'name': 'نيون',
        'filter': const ColorFilter.matrix([
          0.8, 0, 0, 0, 0,
          0, 1.4, 0, 0, 30,
          0, 0, 1.5, 0, 40,
          0, 0, 0, 1, 0,
        ]),
      },
      {
        'name': 'فينتاج',
        'filter': const ColorFilter.matrix([
          0.9, 0, 0, 0, 20,
          0, 0.9, 0, 0, 15,
          0, 0, 0.7, 0, 10,
          0, 0, 0, 1, 0,
        ]),
      },
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: _isDarkMode ? const Color(0xFF0D171E) : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "اختر فلتر الكاميرا (مؤثرات بصرية)",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _isDarkMode ? Colors.white : const Color(0xFF1B2820),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 90,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: filters.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, idx) {
                    final f = filters[idx];
                    final name = f['name'] as String;
                    final isSel = _activeFilterName == name;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _activeFilterName = name;
                          _activeColorFilter = f['filter'] as ColorFilter?;
                        });
                        Navigator.pop(ctx);
                      },
                      child: Column(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSel
                                  ? (_isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E))
                                  : (_isDarkMode ? const Color(0xFF1E2B23) : const Color(0xFFE4ECE6)),
                              border: Border.all(
                                color: isSel
                                    ? (_isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E))
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              color: isSel ? Colors.black : (_isDarkMode ? Colors.white70 : const Color(0xFF587661)),
                              size: 24,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name,
                            style: TextStyle(
                              color: isSel
                                  ? (_isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF2D4033))
                                  : (_isDarkMode ? Colors.white70 : const Color(0xFF587661)),
                              fontSize: 11,
                              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showTimerDialog() {
    int tempSeconds = _timerSeconds == 0 ? 3 : _timerSeconds;
    showModalBottomSheet(
      context: context,
      backgroundColor: _isDarkMode ? const Color(0xFF0D171E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final activeColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E);
            final textColor = _isDarkMode ? Colors.white : const Color(0xFF1B2820);
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "مؤقت العد التنازلي للتصوير",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: Icon(Icons.close, color: _isDarkMode ? Colors.white54 : Colors.black45),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "اختر مهلة العد التنازلي قبل بدء التسجيل (من 1 إلى 10 ثوانٍ):",
                    style: TextStyle(color: _isDarkMode ? Colors.white70 : Colors.black54, fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Text(
                      "$tempSeconds ثوانٍ",
                      style: TextStyle(
                        color: activeColor,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Slider(
                    value: tempSeconds.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    activeColor: activeColor,
                    inactiveColor: _isDarkMode ? const Color(0xFF24362B) : const Color(0xFFD6E3D8),
                    label: "$tempSeconds ثوانٍ",
                    onChanged: (val) {
                      setModalState(() {
                        tempSeconds = val.round();
                      });
                    },
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setState(() => _timerSeconds = 0);
                            Navigator.pop(ctx);
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _isDarkMode ? Colors.white70 : const Color(0xFF587661),
                            side: BorderSide(color: _isDarkMode ? const Color(0xFF27382D) : const Color(0xFFCBD9CF)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text("تعطيل المؤقت"),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() => _timerSeconds = tempSeconds);
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: activeColor,
                            foregroundColor: _isDarkMode ? Colors.black : Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text("تفعيل المؤقت", style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _captureFromDeviceCamera({bool video = true}) async {
    try {
      if (video) {
        final XFile? recorded = await _picker.pickVideo(
          source: ImageSource.camera,
          maxDuration: Duration(milliseconds: _maxDurationMs),
        );
        if (recorded != null && mounted) {
          final bytes = await recorded.readAsBytes();
          _navigateToEditScreen(
            filePath: recorded.path,
            mediaBytes: bytes,
            isVideo: true,
          );
        }
      } else {
        final XFile? photo = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 92,
        );
        if (photo != null && mounted) {
          final bytes = await photo.readAsBytes();
          _navigateToEditScreen(
            filePath: photo.path,
            mediaBytes: bytes,
            isVideo: false,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("تعذر تشغيل الكاميرا: $e"), backgroundColor: WadiqColors.alert),
        );
      }
    }
  }

  Future<void> _takeLivePhoto() async {
    final ctrl = _cameraController;
    if (ctrl != null && _cameraReady && ctrl.value.isInitialized) {
      try {
        final XFile photo = await ctrl.takePicture();
        final bytes = await photo.readAsBytes();
        if (!mounted) return;
        _navigateToEditScreen(
          filePath: photo.path,
          mediaBytes: bytes,
          isVideo: false,
        );
        return;
      } catch (_) {}
    }
    await _captureFromDeviceCamera(video: false);
  }

  Future<void> _pickFromGallery() async {
    try {
      if (!kIsWeb) {
        await Permission.photos.request();
      }
      final XFile? media = widget.isStoryMode
          ? await _picker.pickImage(source: ImageSource.gallery, imageQuality: 92)
          : await _picker.pickVideo(source: ImageSource.gallery);
      if (media != null && mounted) {
        final bytes = await media.readAsBytes();
        _navigateToEditScreen(
          filePath: media.path,
          mediaBytes: bytes,
          isVideo: !widget.isStoryMode ||
              media.name.toLowerCase().endsWith('.mp4') ||
              media.name.toLowerCase().endsWith('.mov'),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("تعذر فتح المعرض: $e"), backgroundColor: WadiqColors.alert),
        );
      }
    }
  }

  void _onRecordButtonPressed() {
    if (_timerSeconds > 0) {
      _startCountdown();
      return;
    }
    if (widget.isStoryMode) {
      _takeLivePhoto();
    } else {
      _startRecording();
    }
  }

  void _startCountdown() {
    setState(() {
      _currentCountdown = _timerSeconds;
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        _currentCountdown--;
      });

      if (_currentCountdown <= 0) {
        timer.cancel();
        if (widget.isStoryMode) {
          _takeLivePhoto();
        } else {
          _startRecording();
        }
      }
    });
  }

  Future<void> _startRecording() async {
    final ctrl = _cameraController;
    if (ctrl == null || !_cameraReady || !ctrl.value.isInitialized) {
      await _captureFromDeviceCamera(video: true);
      return;
    }

    try {
      await ctrl.startVideoRecording();
      if (!mounted) return;
      setState(() {
        _isRecording = true;
        _recordingProgressMs = 0;
      });

      const stepMs = 100;
      _recordingTimer = Timer.periodic(const Duration(milliseconds: stepMs), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        setState(() {
          _recordingProgressMs += stepMs;
        });

        if (_recordingProgressMs >= _maxDurationMs) {
          _stopRecording();
        }
      });
    } catch (_) {
      await _captureFromDeviceCamera(video: true);
    }
  }

  Future<void> _stopRecording() async {
    _recordingTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _isRecording = false;
    });

    final ctrl = _cameraController;
    if (ctrl != null && ctrl.value.isRecordingVideo) {
      try {
        final XFile recorded = await ctrl.stopVideoRecording();
        final bytes = await recorded.readAsBytes();
        if (!mounted) return;
        _navigateToEditScreen(
          filePath: recorded.path,
          mediaBytes: bytes,
          isVideo: true,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("تعذر حفظ الفيديو: $e"), backgroundColor: WadiqColors.alert),
          );
        }
      }
    }
  }

  void _navigateToEditScreen({
    required String filePath,
    required bool isVideo,
    dynamic mediaBytes,
    String? soundTitle,
  }) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => MediaEditScreen(
          mediaPath: filePath,
          mediaBytes: mediaBytes,
          isVideo: isVideo,
          soundTitle: soundTitle ?? _selectedSound,
          isStoryInitial: widget.isStoryMode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progressFactor = (_recordingProgressMs / _maxDurationMs).clamp(0.0, 1.0);

    // Color definitions based on Dark / Light Mode to 100% match user mockups
    final Color bgColor = _isDarkMode ? const Color(0xFF070E17) : const Color(0xFFF6F8F6);
    final Color gridLineColor = _isDarkMode ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03);

    // Top Bar colors
    final Color closeIconColor = _isDarkMode ? Colors.white : const Color(0xFF2D4033);
    final Color modeBadgeBg = _isDarkMode ? const Color(0xFF0E1A14) : const Color(0xFFE8ECE8);
    final Color modeBadgeBorder = _isDarkMode ? const Color(0xFF27382D) : Colors.transparent;
    final Color modeBadgeText = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF587661);

    // Right Tool Button colors
    final Color sideBtnBg = _isDarkMode ? Colors.transparent : const Color(0xFFCFDDD3);
    final Color sideBtnBorder = _isDarkMode ? const Color(0xFF384B3E) : Colors.transparent;
    final Color sideBtnIcon = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF2D4033);
    final Color sideBtnLabel = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF2D4033);

    // Duration Selector colors (for Reel mode)
    final Color durationActiveBg = _isDarkMode ? const Color(0xFF132219) : const Color(0xFF75967E);
    final Color durationActiveBorder = _isDarkMode ? const Color(0xFF8AA890) : Colors.transparent;
    final Color durationActiveText = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF1D2821);
    final Color durationInactiveBg = _isDarkMode ? Colors.transparent : const Color(0xFFD8E5DC);
    final Color durationInactiveBorder = _isDarkMode ? const Color(0xFF27382D) : Colors.transparent;
    final Color durationInactiveText = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF2D4033);

    // Bottom Action colors
    final Color bottomBoxBg = _isDarkMode ? const Color(0xFF121C16) : const Color(0xFFCFDDD3);
    final Color bottomBoxBorder = _isDarkMode ? const Color(0xFF2D4233) : Colors.transparent;
    final Color bottomBoxIcon = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF2D4033);
    final Color bottomBoxLabel = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF2D4033);
    final Color badgeBg = _isDarkMode ? const Color(0xFF1E2E23) : const Color(0xFFD6E3D8);
    final Color badgeBorder = _isDarkMode ? const Color(0xFF334B3B) : Colors.transparent;
    final Color badgeText = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF587661);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Viewfinder background + camera viewport simulation
            AnimatedBuilder(
              animation: _flipController,
              builder: (context, child) {
                final angle = _flipController.value * 3.14159;
                return Transform(
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..rotateY(angle),
                  alignment: Alignment.center,
                  child: child,
                );
              },
              child: ColorFiltered(
                colorFilter: _activeColorFilter ?? const ColorFilter.mode(Colors.transparent, BlendMode.multiply),
                child: Container(
                  color: bgColor,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_cameraController != null &&
                          _cameraReady &&
                          _cameraController!.value.isInitialized)
                        Positioned.fill(
                          child: FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width: _cameraController!.value.previewSize?.height ?? 1080,
                              height: _cameraController!.value.previewSize?.width ?? 1920,
                              child: CameraPreview(_cameraController!),
                            ),
                          ),
                        )
                      else if (_cameraError)
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.videocam_off_rounded, color: Colors.white54, size: 48),
                              const SizedBox(height: 10),
                              const Text(
                                "تعذر الوصول إلى الكاميرا المباشرة",
                                style: TextStyle(color: Colors.white70, fontSize: 13),
                              ),
                              const SizedBox(height: 10),
                              TextButton.icon(
                                onPressed: _initCamera,
                                icon: const Icon(Icons.refresh, color: Color(0xFF1EE37E)),
                                label: const Text("إعادة المحاولة", style: TextStyle(color: Color(0xFF1EE37E))),
                              ),
                            ],
                          ),
                        )
                      else
                        const Center(
                          child: CircularProgressIndicator(color: Color(0xFF1EE37E), strokeWidth: 2.5),
                        ),

                      // Grid helper lines
                      Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Divider(color: gridLineColor, height: 1),
                          Divider(color: gridLineColor, height: 1),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          VerticalDivider(color: gridLineColor, width: 1),
                          VerticalDivider(color: gridLineColor, width: 1),
                        ],
                      ),

                      // Flash overlay if on
                      if (_flashMode == 'on')
                        Container(
                          color: Colors.white.withOpacity(0.08),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // Top Bar
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Right in RTL: Close button (Only in Reels mode; empty in Story mode as in mockups)
                      if (!widget.isStoryMode)
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: closeIconColor, size: 28),
                          onPressed: () {
                            if (Navigator.canPop(context)) {
                              Navigator.pop(context);
                            }
                          },
                        )
                      else
                        const SizedBox(width: 48),

                      // Top Bar: Close + Mode Badge (Sound pill removed per user request)
                      const SizedBox(width: 48),

                      // Left in RTL: Mode Badge (قصة (60ث) or ريلز) - also taps to toggle dark/light theme
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _isDarkMode = !_isDarkMode;
                            AuthSessionTheme.isDarkMode = _isDarkMode;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                          decoration: BoxDecoration(
                            color: modeBadgeBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: modeBadgeBorder, width: 1),
                          ),
                          child: Text(
                            widget.isStoryMode ? "قصة (60ث)" : "ريلز",
                            style: TextStyle(
                              color: modeBadgeText,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Right Vertical Toolbar (5 items top-to-bottom: قلب, فلاش, المؤقت, 1x, فلاتر)
            SafeArea(
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 1. Flip Camera (قلب)
                      _buildSideToolItem(
                        icon: Icons.flip_camera_ios_rounded,
                        label: "قلب",
                        bgColor: sideBtnBg,
                        borderColor: sideBtnBorder,
                        iconColor: sideBtnIcon,
                        labelColor: sideBtnLabel,
                        onTap: _toggleCameraFlip,
                      ),
                      const SizedBox(height: 16),

                      // 2. Flash (فلاش)
                      _buildSideToolItem(
                        icon: _flashMode == 'on'
                            ? Icons.flash_on_rounded
                            : (_flashMode == 'auto' ? Icons.flash_auto_rounded : Icons.flash_off_rounded),
                        label: "فلاش",
                        bgColor: sideBtnBg,
                        borderColor: sideBtnBorder,
                        iconColor: sideBtnIcon,
                        labelColor: sideBtnLabel,
                        onTap: _cycleFlash,
                      ),
                      const SizedBox(height: 16),

                      // 3. Timer (المؤقت)
                      _buildSideToolItem(
                        icon: Icons.timer_outlined,
                        label: "المؤقت",
                        bgColor: sideBtnBg,
                        borderColor: sideBtnBorder,
                        iconColor: sideBtnIcon,
                        labelColor: sideBtnLabel,
                        onTap: _showTimerDialog,
                      ),
                      const SizedBox(height: 16),

                      // 4. Speed (1x)
                      _buildSideToolItem(
                        icon: Icons.speed_rounded,
                        label: "${_speed.toString().replaceAll('.0', '')}x",
                        bgColor: sideBtnBg,
                        borderColor: sideBtnBorder,
                        iconColor: sideBtnIcon,
                        labelColor: sideBtnLabel,
                        onTap: () {
                          setState(() {
                            if (_speed == 1.0) {
                              _speed = 2.0;
                            } else if (_speed == 2.0) {
                              _speed = 0.5;
                            } else {
                              _speed = 1.0;
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 16),

                      // 5. Filters (فلاتر)
                      _buildSideToolItem(
                        icon: Icons.auto_awesome_rounded,
                        label: "فلاتر",
                        bgColor: sideBtnBg,
                        borderColor: sideBtnBorder,
                        iconColor: sideBtnIcon,
                        labelColor: sideBtnLabel,
                        onTap: _showCameraFiltersSheet,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Big Countdown Overlay
            if (_currentCountdown > 0)
              Center(
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF8AA890), width: 3),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    "$_currentCountdown",
                    style: const TextStyle(
                      color: Color(0xFF8AA890),
                      fontSize: 64,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

            // Bottom Controls Area
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Recording progress line indicator
                    if (_isRecording)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progressFactor,
                            minHeight: 5,
                            backgroundColor: _isDarkMode ? Colors.white24 : Colors.black12,
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF4848)),
                          ),
                        ),
                      ),

                    // Duration Selector
                    if (!_isRecording)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(_durationOptions.length, (index) {
                            final isSelected = _selectedDurationIndex == index;
                            if (widget.isStoryMode) {
                              // Story Mode style (15 ثانية | 30 ثانية | 60 ثانية)
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedDurationIndex = index;
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? (_isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E))
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      _durationOptions[index],
                                      style: TextStyle(
                                        color: isSelected
                                            ? (_isDarkMode ? const Color(0xFF0F1E16) : const Color(0xFF1D2821))
                                            : (_isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF2D4033)),
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }
                            // Reels Mode style
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 5),
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _selectedDurationIndex = index;
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: isSelected ? durationActiveBg : durationInactiveBg,
                                    borderRadius: BorderRadius.circular(16),
                                    border: isSelected
                                        ? Border.all(color: durationActiveBorder, width: 1.2)
                                        : Border.all(color: durationInactiveBorder, width: 1),
                                  ),
                                  child: Text(
                                    _durationOptions[index],
                                    style: TextStyle(
                                      color: isSelected ? durationActiveText : durationInactiveText,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),

                    // Main Row: المونتاج (Right in RTL) + Record Button (Center) + المعرض (Left in RTL)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 0, 28, 18),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // 1. Right in RTL: المونتاج (مع شارة قريباً في الزاوية العلوية)
                          GestureDetector(
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("أداة المونتاج المتقدم والمؤثرات ستكون متاحة قريباً! 🎬"),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 52,
                                      height: 52,
                                      decoration: BoxDecoration(
                                        color: bottomBoxBg,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: bottomBoxBorder, width: 1),
                                      ),
                                      child: Icon(
                                        Icons.movie_creation_outlined,
                                        color: bottomBoxIcon,
                                        size: 24,
                                      ),
                                    ),
                                    Positioned(
                                      top: -5,
                                      right: -4,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                        decoration: BoxDecoration(
                                          color: badgeBg,
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: badgeBorder, width: 0.8),
                                        ),
                                        child: Text(
                                          "قريباً",
                                          style: TextStyle(
                                            color: badgeText,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  "المونتاج",
                                  style: TextStyle(
                                    color: bottomBoxLabel,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // 2. Center: Main Record / Shutter Button (Red circle with white outer ring)
                          GestureDetector(
                            onTap: () {
                              if (_isRecording) {
                                _stopRecording();
                              } else {
                                _onRecordButtonPressed();
                              }
                            },
                            child: Container(
                              width: 74,
                              height: 74,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _isRecording ? const Color(0xFFFF4848) : Colors.white,
                                  width: 3.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(_isDarkMode ? 0.3 : 0.1),
                                    blurRadius: 6,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(4),
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: _isRecording ? BoxShape.rectangle : BoxShape.circle,
                                  borderRadius: _isRecording ? BorderRadius.circular(10) : null,
                                  color: const Color(0xFFFF4848),
                                ),
                                child: _isRecording
                                    ? const Icon(Icons.stop_rounded, color: Colors.white, size: 30)
                                    : null,
                              ),
                            ),
                          ),

                          // 3. Left in RTL: المعرض (Gallery)
                          GestureDetector(
                            onTap: _pickFromGallery,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: bottomBoxBg,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: bottomBoxBorder, width: 1),
                                  ),
                                  child: Icon(
                                    Icons.crop_original_outlined,
                                    color: bottomBoxIcon,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  "المعرض",
                                  style: TextStyle(
                                    color: bottomBoxLabel,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSideToolItem({
    required IconData icon,
    required String label,
    required Color borderColor,
    required Color iconColor,
    required Color labelColor,
    required VoidCallback onTap,
    Color bgColor = Colors.transparent,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
              border: Border.all(color: borderColor, width: 1.2),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: labelColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
