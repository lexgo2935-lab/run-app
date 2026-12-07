import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class GearItem {
  final String category; // '헤어밴드', '러닝 복장', '신발'
  final String name;
  final double accumulatedKm;
  final double maxLifeKm;
  final String registeredDate;
  final Uint8List? photoBytes;

  const GearItem({
    required this.category,
    required this.name,
    this.accumulatedKm = 0.0,
    this.maxLifeKm = 600.0,
    this.registeredDate = '2026.12.01',
    this.photoBytes,
  });

  bool get needsReplacement => category == '신발' && accumulatedKm >= maxLifeKm;
}

/// Figma [장비 버튼 클릭시 나오는 화면] + [사진 찍기 기능] + [장비 등록 화면] 통합 위젯
class GearManagementSheet extends StatefulWidget {
  final double lastWeekKm;
  final double thisWeekKm;

  const GearManagementSheet({
    super.key,
    this.lastWeekKm = 15.0,
    this.thisWeekKm = 19.5,
  });

  @override
  State<GearManagementSheet> createState() => _GearManagementSheetState();
}

class _GearManagementSheetState extends State<GearManagementSheet> {
  String _selectedSlot = '신발';

  final Map<String, GearItem> _equippedGears = {
    '헤어밴드': const GearItem(
      category: '헤어밴드',
      name: '나이키 드라이핏 헤어밴드',
      accumulatedKm: 120.0,
      maxLifeKm: 1000.0,
      registeredDate: '2026.10.15',
    ),
    '러닝 복장': const GearItem(
      category: '러닝 복장',
      name: '에어로스위프트 싱글렛 세트',
      accumulatedKm: 245.0,
      maxLifeKm: 1000.0,
      registeredDate: '2026.09.20',
    ),
    '신발': const GearItem(
      category: '신발',
      name: '나이키 페가수스 41',
      accumulatedKm: 612.4, // 600km 초과 교체 권장 알림 테스트용
      maxLifeKm: 600.0,
      registeredDate: '2026.06.10',
    ),
  };

  /// 1. 하단 '+' 클릭 시: Figma [사진 찍기 기능] 화면 (하단 100x100 Ellipse 2 촬영 버튼)
  Future<void> _openCameraCaptureScreen({String? initialCategory}) async {
    final targetCategory = initialCategory ?? _selectedSlot;
    final currentGear = _equippedGears[targetCategory]!;

    final result = await Navigator.of(context).push<GearItem>(
      MaterialPageRoute(
        builder: (_) => _GearCameraCaptureScreen(
          initialCategory: targetCategory,
          existingGear: currentGear,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedSlot = result.category;
        _equippedGears[result.category] = result;
      });
    }
  }

  /// 2. [장비 등록 및 기록 시작] 클릭 시: Figma [장비 등록 화면] (기록된 장비 사진 + 날짜/거리 표시)
  void _openRegisteredGearListScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _RegisteredGearListScreen(
          gears: _equippedGears.values.toList(),
          lastWeekKm: widget.lastWeekKm,
          thisWeekKm: widget.thisWeekKm,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedGear = _equippedGears[_selectedSlot]!;
    final shoe = _equippedGears['신발']!;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.92,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 상단 좌측 원형 [뒤로가기 버튼] + 우측 600km 초과 알림 배지
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: Color(0xFFD9D9D9),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 16,
                      color: Colors.black87,
                    ),
                  ),
                ),
                if (shoe.needsReplacement)
                  GestureDetector(
                    onTap: _openRegisteredGearListScreen,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.redAccent),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              size: 15, color: Colors.red),
                          SizedBox(width: 4),
                          Text(
                            '신발 600km 초과 · 교체 알림',
                            style: TextStyle(
                              color: Colors.red,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // 중앙 연두색 영역 [사람 형상의 캐릭터 그림] + 3개 원형 슬롯 & 지시선
            Expanded(
              flex: 6,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = constraints.maxHeight;

                  final cardLeft = w * 0.14;
                  final cardWidth = w * 0.72;
                  const circleSize = 58.0;

                  final headbandCenter = Offset(cardLeft + 10, h * 0.13);
                  final outfitCenter = Offset(cardLeft + 10, h * 0.44);
                  final shoeCenter = Offset(cardLeft + cardWidth - 10, h * 0.87);

                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // 중앙 연두색 컨테이너
                      Positioned(
                        left: cardLeft,
                        top: 0,
                        width: cardWidth,
                        height: h * 0.94,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFA2F59B),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (selectedGear.photoBytes != null)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.memory(
                                    selectedGear.photoBytes!,
                                    width: 130,
                                    height: 130,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              else
                                Icon(
                                  Icons.directions_run_rounded,
                                  size: 150,
                                  color: const Color(0xFF2E6B27).withValues(alpha: 0.35),
                                ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${selectedGear.category}: ${selectedGear.name}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF1F471B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Vector 1, 2, 3 지시선
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _GearVectorLinePainter(
                              headbandStart: headbandCenter,
                              headbandEnd: Offset(cardLeft + cardWidth * 0.42, h * 0.21),
                              outfitStart: outfitCenter,
                              outfitEnd: Offset(cardLeft + cardWidth * 0.40, h * 0.39),
                              shoeStart: shoeCenter,
                              shoeEnd: Offset(cardLeft + cardWidth * 0.56, h * 0.73),
                            ),
                          ),
                        ),
                      ),

                      // 헤어밴드 슬롯
                      _GearCircleSlot(
                        center: headbandCenter,
                        size: circleSize,
                        label: '헤어밴드',
                        icon: Icons.face_retouching_natural,
                        photoBytes: _equippedGears['헤어밴드']?.photoBytes,
                        isSelected: _selectedSlot == '헤어밴드',
                        onTap: () => setState(() => _selectedSlot = '헤어밴드'),
                        onDoubleTap: () =>
                            _openCameraCaptureScreen(initialCategory: '헤어밴드'),
                      ),

                      // 러닝 복장 슬롯
                      _GearCircleSlot(
                        center: outfitCenter,
                        size: circleSize,
                        label: '러닝 복장',
                        icon: Icons.checkroom_rounded,
                        photoBytes: _equippedGears['러닝 복장']?.photoBytes,
                        isSelected: _selectedSlot == '러닝 복장',
                        onTap: () => setState(() => _selectedSlot = '러닝 복장'),
                        onDoubleTap: () =>
                            _openCameraCaptureScreen(initialCategory: '러닝 복장'),
                      ),

                      // 신발 슬롯
                      _GearCircleSlot(
                        center: shoeCenter,
                        size: circleSize,
                        label: '신발',
                        icon: Icons.ice_skating_rounded,
                        photoBytes: _equippedGears['신발']?.photoBytes,
                        isSelected: _selectedSlot == '신발',
                        hasWarning: shoe.needsReplacement,
                        onTap: () => setState(() => _selectedSlot = '신발'),
                        onDoubleTap: () =>
                            _openCameraCaptureScreen(initialCategory: '신발'),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 8),

            // 중단 좌측 버튼: [장비 등록 및 기록 시작] -> [장비 등록 화면]으로 이동
            Padding(
              padding: EdgeInsets.only(
                left: MediaQuery.of(context).size.width * 0.10,
              ),
              child: InkWell(
                onTap: _openRegisteredGearListScreen,
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9D9D9),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    '장비 등록 및 기록 시작',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 하단 회색 영역: '+' 클릭 시 -> Figma [사진 찍기 기능] 화면으로 이동
            Expanded(
              flex: 2,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: MediaQuery.of(context).size.width * 0.10,
                ),
                child: InkWell(
                  onTap: () => _openCameraCaptureScreen(),
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD9D9D9),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.add_rounded,
                          size: 36,
                          color: Colors.black,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$_selectedSlot 사진 찍기 및 등록 (${selectedGear.accumulatedKm.toStringAsFixed(1)}km)',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ============================================================================
/// Figma 화면 1: [사진 찍기 기능] (하단 중앙 100x100 원형 촬영 버튼 Ellipse 2)
/// ============================================================================
class _GearCameraCaptureScreen extends StatefulWidget {
  final String initialCategory;
  final GearItem existingGear;

  const _GearCameraCaptureScreen({
    required this.initialCategory,
    required this.existingGear,
  });

  @override
  State<_GearCameraCaptureScreen> createState() => _GearCameraCaptureScreenState();
}

class _GearCameraCaptureScreenState extends State<_GearCameraCaptureScreen> {
  late String _category;
  late TextEditingController _nameController;
  late TextEditingController _kmController;
  Uint8List? _capturedBytes;
  bool _isCapturing = false;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    _nameController = TextEditingController(text: widget.existingGear.name);
    _kmController = TextEditingController(
      text: widget.existingGear.accumulatedKm.toStringAsFixed(1),
    );
    _capturedBytes = widget.existingGear.photoBytes;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _kmController.dispose();
    super.dispose();
  }

  /// 하단 100x100 동그라미(Ellipse 2) 클릭 시 카메라/앨범에서 장비 사진 촬영
  Future<void> _onShutterPressed() async {
    if (_isCapturing) return;
    setState(() => _isCapturing = true);

    try {
      final picker = ImagePicker();
      // 모바일은 카메라 우선, 웹/데스크톱 환경은 자동으로 파일 선택창 연결
      final picked = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );

      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (mounted) {
          setState(() => _capturedBytes = bytes);
        }
      }
    } catch (_) {
      // 카메라가 없는 PC/웹 브라우저일 경우 갤러리 선택으로 자동 폴백
      try {
        final picker = ImagePicker();
        final picked = await picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 85,
        );
        if (picked != null) {
          final bytes = await picked.readAsBytes();
          if (mounted) {
            setState(() => _capturedBytes = bytes);
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('사진을 불러오지 못했습니다: $e')),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  void _saveAndReturn() {
    final now = DateTime.now();
    final formattedDate =
        '${now.year}.${now.month.toString().padLeft(2, '0')}.${now.day.toString().padLeft(2, '0')}';

    final item = GearItem(
      category: _category,
      name: _nameController.text.trim().isEmpty
          ? '새 $_category'
          : _nameController.text.trim(),
      accumulatedKm: double.tryParse(_kmController.text.trim()) ?? 0.0,
      maxLifeKm: _category == '신발' ? 600.0 : 1000.0,
      registeredDate: formattedDate,
      photoBytes: _capturedBytes,
    );

    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 상단 뒤로가기 + 저장 완료
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD9D9D9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 16,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  const Text(
                    '장비 사진 찍기',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                  TextButton(
                    onPressed: _saveAndReturn,
                    child: const Text(
                      '등록 완료',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF4A6B22),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 장비 부위 선택 + 모델명/거리 입력
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: '헤어밴드', label: Text('헤어밴드')),
                  ButtonSegment(value: '러닝 복장', label: Text('러닝 복장')),
                  ButtonSegment(value: '신발', label: Text('신발')),
                ],
                selected: {_category},
                onSelectionChanged: (val) => setState(() => _category = val.first),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: '장비 모델명',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _kmController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: '거리(km)',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 중앙 카메라 뷰파인더 / 촬영된 장비 사진 프리뷰 영역
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F3F3),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFD9D9D9), width: 2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _capturedBytes != null
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.memory(_capturedBytes!, fit: BoxFit.cover),
                            Positioned(
                              top: 12,
                              right: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  '촬영 완료 · 하단 버튼으로 재촬영',
                                  style: TextStyle(color: Colors.white, fontSize: 11),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.camera_alt_outlined,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '아래 동그라미 버튼을 눌러\n$_category 사진을 촬영하세요',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade600,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 22),

              // Figma: 하단 중앙 100x100 원형 촬영 버튼 (Ellipse 2)
              Center(
                child: GestureDetector(
                  onTap: _onShutterPressed,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD9D9D9),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black26, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.10),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: _isCapturing
                          ? const CircularProgressIndicator(color: Colors.black54)
                          : const Icon(
                              Icons.camera_alt_rounded,
                              size: 38,
                              color: Colors.black87,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ============================================================================
/// Figma 화면 2: [장비 등록 화면] (기록된 장비 사진 + 기록된 날짜와 달린 거리 표시)
/// ============================================================================
class _RegisteredGearListScreen extends StatelessWidget {
  final List<GearItem> gears;
  final double lastWeekKm;
  final double thisWeekKm;

  const _RegisteredGearListScreen({
    required this.gears,
    required this.lastWeekKm,
    required this.thisWeekKm,
  });

  @override
  Widget build(BuildContext context) {
    final double weeklyIncreaseRate = lastWeekKm > 0
        ? ((thisWeekKm - lastWeekKm) / lastWeekKm) * 100
        : 0.0;
    final bool showKneeTapingGuide = weeklyIncreaseRate >= 20.0;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 상단 뒤로가기 바
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD9D9D9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 16,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    '등록된 장비 및 주행 기록',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Figma 레이어 구조 반복: [기록된 장비 사진] + [기록된 날짜와 달린 거리 표시]
              Expanded(
                child: ListView(
                  children: [
                    ...gears.map(
                      (gear) => Padding(
                        padding: const EdgeInsets.only(bottom: 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. 큰 회색 박스: [기록된 장비 사진]
                            Container(
                              height: 170,
                              decoration: BoxDecoration(
                                color: const Color(0xFFD9D9D9),
                                borderRadius: BorderRadius.circular(4),
                                border: gear.needsReplacement
                                    ? Border.all(color: Colors.redAccent, width: 2)
                                    : null,
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: gear.photoBytes != null
                                  ? Image.memory(gear.photoBytes!, fit: BoxFit.cover)
                                  : Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          gear.category == '신발'
                                              ? Icons.ice_skating_rounded
                                              : (gear.category == '러닝 복장'
                                                  ? Icons.checkroom_rounded
                                                  : Icons.face_retouching_natural),
                                          size: 52,
                                          color: Colors.black45,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '[${gear.category}] ${gear.name}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                            const SizedBox(height: 12),

                            // 2. 하단 회색 가로 바: [기록된 날짜와 달린 거리 표시]
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: gear.needsReplacement
                                    ? Colors.red.shade50
                                    : const Color(0xFFD9D9D9),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '등록일: ${gear.registeredDate}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  Text(
                                    gear.category == '신발'
                                        ? '${gear.accumulatedKm.toStringAsFixed(1)} / 600.0 km'
                                        : '${gear.accumulatedKm.toStringAsFixed(1)} km',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: gear.needsReplacement
                                          ? Colors.red
                                          : Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (gear.needsReplacement) ...[
                              const SizedBox(height: 6),
                              const Text(
                                '※ 누적 거리 600km 초과: 미드솔 쿠션 수명 만료로 새 러닝화 교체를 권장합니다.',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // REQ-MY-07: 주간 거리 20% 급증 시 무릎 테이핑 가이드
                    if (showKneeTapingGuide)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF8E1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amber.shade700),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '주간 거리 +${weeklyIncreaseRate.toStringAsFixed(0)}% 급증 · 무릎 테이핑 가이드',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                                color: Colors.deepOrange,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              '• 무릎을 30도 굽힌 상태에서 슬개골 아래 I자 테이프 가로 부착\n'
                              '• 허벅지 외측(장경인대)에서 무릎 바깥쪽까지 Y자 테이프 부착',
                              style: TextStyle(fontSize: 11, height: 1.5),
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
    );
  }
}

class _GearCircleSlot extends StatelessWidget {
  final Offset center;
  final double size;
  final String label;
  final IconData icon;
  final Uint8List? photoBytes;
  final bool isSelected;
  final bool hasWarning;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;

  const _GearCircleSlot({
    required this.center,
    required this.size,
    required this.label,
    required this.icon,
    this.photoBytes,
    required this.isSelected,
    this.hasWarning = false,
    required this.onTap,
    required this.onDoubleTap,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: center.dx - size / 2,
      top: center.dy - size / 2,
      child: GestureDetector(
        onTap: onTap,
        onDoubleTap: onDoubleTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFFD9D9D9),
            shape: BoxShape.circle,
            border: Border.all(
              color: hasWarning
                  ? Colors.redAccent
                  : (isSelected ? const Color(0xFF2D4214) : Colors.white),
              width: isSelected || hasWarning ? 2.5 : 1.5,
            ),
            image: photoBytes != null
                ? DecorationImage(
                    image: MemoryImage(photoBytes!),
                    fit: BoxFit.cover,
                  )
                : null,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: photoBytes != null
              ? null
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 20,
                      color: hasWarning ? Colors.red : Colors.black87,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _GearVectorLinePainter extends CustomPainter {
  final Offset headbandStart;
  final Offset headbandEnd;
  final Offset outfitStart;
  final Offset outfitEnd;
  final Offset shoeStart;
  final Offset shoeEnd;

  _GearVectorLinePainter({
    required this.headbandStart,
    required this.headbandEnd,
    required this.outfitStart,
    required this.outfitEnd,
    required this.shoeStart,
    required this.shoeEnd,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black87
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    canvas.drawLine(headbandStart, headbandEnd, paint);
    canvas.drawLine(outfitStart, outfitEnd, paint);
    canvas.drawLine(shoeStart, shoeEnd, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}