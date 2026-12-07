import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

enum _RunPhase {
  idle, // 0. 시작 전 포켓몬 GO 필드 맵 화면
  running, // 1. 러닝 진행 중 (주황 화면)
  paused, // 2. 일시정지 (상단 지도 + 중단 수치 + 종료/재개 버튼)
  finished, // 3. 러닝 종료 결과 요약 화면
}

class RunningScreen extends ConsumerStatefulWidget {
  const RunningScreen({super.key});

  @override
  ConsumerState<RunningScreen> createState() => _RunningScreenState();
}

class _RunningScreenState extends ConsumerState<RunningScreen> {
  // =========================================================================
  // [TEMP_TEST_START] 배포 시 false로 바꾸거나 아래 임시 테스트 블록을 삭제하세요.
  // =========================================================================
  static const bool _enableTestSimControls = true;
  bool _isAutoSimulating = false;
  int _simRouteIndex = 0;

  static const List<LatLng> _simTrackPoints = [
    LatLng(35.1578, 129.0591),
    LatLng(35.1589, 129.0601),
    LatLng(35.1602, 129.0612),
    LatLng(35.1616, 129.0604),
    LatLng(35.1625, 129.0588),
    LatLng(35.1620, 129.0570),
    LatLng(35.1608, 129.0558),
    LatLng(35.1593, 129.0555),
    LatLng(35.1581, 129.0569),
    LatLng(35.1578, 129.0591),
  ];
  // =========================================================================
  // [TEMP_TEST_END]
  static const _brandOrange = Color(0xFFE85D2A);
  static const _brandOrangeLight = Color(0xFFE69143);
  // =========================================================================

  final Completer<GoogleMapController> _idleMapController = Completer();
  final Map<String, BitmapDescriptor> _pogoNodeIcons = {};
  bool _isBuildingNodeIcons = false;

  _RunPhase _phase = _RunPhase.idle;
  Timer? _clockTimer;
  StreamSubscription<Position>? _positionSub;

  // 실제 GPS 측정 데이터
  int _elapsedSeconds = 0;
  double _distanceMeters = 0.0;
  double _elevationGainMeters = 0.0;
  double? _lastAltitude;
  LatLng? _lastPosition;

  int _bpm = 0;
  int _cadence = 0;
  String _runTitle = '수요일 오후 러닝';
  DateTime _startedAt = DateTime.now();

  // 실제 이동한 GPS 경로 좌표
  final List<LatLng> _recordedRoute = [];

  static const LatLng _initialCenter = LatLng(35.1578, 129.0591);

  @override
  void initState() {
    super.initState();
    _ensurePogoNodeIcons();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _positionSub?.cancel();
    super.dispose();
  }

  Future<void> _ensurePogoNodeIcons() async {
    if (_isBuildingNodeIcons || _pogoNodeIcons.isNotEmpty) return;
    _isBuildingNodeIcons = true;

    try {
      final blueIcon = await _createPogoRingMarkerIcon(
        ringColor: const Color(0xFF1E88E5),
        glowColor: const Color(0xFF64B5F6),
        isGymTower: false,
      );
      final purpleIcon = await _createPogoRingMarkerIcon(
        ringColor: const Color(0xFF7E57C2),
        glowColor: const Color(0xFFB39DDB),
        isGymTower: false,
      );
      final raidIcon = await _createPogoRingMarkerIcon(
        ringColor: const Color(0xFFE53935),
        glowColor: const Color(0xFFFF8A80),
        isGymTower: true,
      );

      if (!mounted) return;
      setState(() {
        _pogoNodeIcons['blue'] = blueIcon;
        _pogoNodeIcons['purple'] = purpleIcon;
        _pogoNodeIcons['raid'] = raidIcon;
      });
    } catch (_) {
    } finally {
      _isBuildingNodeIcons = false;
    }
  }

  Future<BitmapDescriptor> _createPogoRingMarkerIcon({
    required Color ringColor,
    required Color glowColor,
    required bool isGymTower,
  }) async {
    const double width = 128;
    const double height = 136;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    final ringCenter = Offset(width / 2, height * 0.72);
    canvas.save();
    canvas.translate(ringCenter.dx, ringCenter.dy);
    canvas.scale(1.0, 0.45);

    final outerRingPaint = Paint()
      ..color = glowColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset.zero, 44, outerRingPaint);

    final ringStrokePaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawCircle(Offset.zero, 36, ringStrokePaint);
    canvas.restore();

    final stemPaint = Paint()
      ..color = ringColor
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(width / 2, ringCenter.dy),
      Offset(width / 2, isGymTower ? 36 : 56),
      stemPaint,
    );

    if (isGymTower) {
      final diamondPath = Path()
        ..moveTo(width / 2, 12)
        ..lineTo(width / 2 + 20, 32)
        ..lineTo(width / 2, 52)
        ..lineTo(width / 2 - 20, 32)
        ..close();
      canvas.drawPath(diamondPath, Paint()..color = const Color(0xFFE53935));
      canvas.drawPath(
        diamondPath,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    } else {
      final boxRect = Rect.fromCenter(
        center: const Offset(width / 2, 46),
        width: 24,
        height: 24,
      );
      final rrect = RRect.fromRectAndRadius(boxRect, const Radius.circular(5));
      canvas.drawRRect(rrect, Paint()..color = ringColor);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), height.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.fromBytes(bytes!.buffer.asUint8List());
  }

  /// 위치 권한 확인 및 요청
  Future<bool> _ensureLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return false;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  /// 실제 GPS 위치 스트림 구독 시작
  Future<void> _startGpsTracking() async {
    await _positionSub?.cancel();
    final hasPermission = await _ensureLocationPermission();
    if (!hasPermission) return;

    try {
      final initialPos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
        ),
      );
      if (mounted && _phase == _RunPhase.running) {
        final startLatLng = LatLng(initialPos.latitude, initialPos.longitude);
        setState(() {
          _lastPosition = startLatLng;
          _lastAltitude = initialPos.altitude;
          if (_recordedRoute.isEmpty) {
            _recordedRoute.add(startLatLng);
          }
        });
      }
    } catch (_) {}

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 3,
    );

    _positionSub =
        Geolocator.getPositionStream(locationSettings: locationSettings)
            .listen((Position pos) {
              if (!mounted || _phase != _RunPhase.running) return;

              final newPoint = LatLng(pos.latitude, pos.longitude);
              setState(() {
                if (_lastPosition != null) {
                  final deltaMeters = Geolocator.distanceBetween(
                    _lastPosition!.latitude,
                    _lastPosition!.longitude,
                    newPoint.latitude,
                    newPoint.longitude,
                  );
                  if (deltaMeters > 0.5 && deltaMeters < 100.0) {
                    _distanceMeters += deltaMeters;
                    _recordedRoute.add(newPoint);
                    _updateLiveBiometrics(pos.speed);
                  }
                } else {
                  _recordedRoute.add(newPoint);
                }

                if (_lastAltitude != null && pos.altitude > _lastAltitude!) {
                  final altDiff = pos.altitude - _lastAltitude!;
                  if (altDiff < 20.0) {
                    _elevationGainMeters += altDiff;
                  }
                }

                _lastPosition = newPoint;
                _lastAltitude = pos.altitude;
              });
            }, onError: (_) {});
  }

  void _updateLiveBiometrics(double speedMps) {
    if (speedMps > 0.5) {
      _bpm = (132 + (speedMps * 8)).clamp(120, 188).round();
      _cadence = (156 + (speedMps * 5)).clamp(150, 192).round();
    }
  }

  void _startNewRun() {
    _clockTimer?.cancel();
    _positionSub?.cancel();

    setState(() {
      _phase = _RunPhase.running;
      _elapsedSeconds = 0;
      _distanceMeters = 0.0;
      _elevationGainMeters = 0.0;
      _lastAltitude = null;
      _lastPosition = null;
      _bpm = 0;
      _cadence = 0;
      _isAutoSimulating = false;
      _simRouteIndex = 0;
      _startedAt = DateTime.now();
      _runTitle = _defaultSessionTitle(_startedAt);
      _recordedRoute.clear();
    });

    _resumeTimersAndTracking();
  }

  void _resumeTimersAndTracking() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _phase != _RunPhase.running) return;
      setState(() {
        _elapsedSeconds += 1;

        // [TEMP_TEST_START]
        if (_enableTestSimControls && _isAutoSimulating) {
          _simulateRunStep(metersToAdd: 3.3, secondsToAdd: 0);
        }
        // [TEMP_TEST_END]
      });
    });

    _startGpsTracking();
  }

  void _pauseRun() {
    _clockTimer?.cancel();
    _positionSub?.cancel();
    setState(() => _phase = _RunPhase.paused);
  }

  void _resumeRun() {
    setState(() => _phase = _RunPhase.running);
    _resumeTimersAndTracking();
  }

  void _finishRun() {
    _clockTimer?.cancel();
    _positionSub?.cancel();
    setState(() {
      _isAutoSimulating = false;
      _phase = _RunPhase.finished;
    });
  }

  void _resetToIdleMap() {
    _clockTimer?.cancel();
    _positionSub?.cancel();
    setState(() {
      _phase = _RunPhase.idle;
      _elapsedSeconds = 0;
      _distanceMeters = 0.0;
      _elevationGainMeters = 0.0;
      _isAutoSimulating = false;
      _recordedRoute.clear();
    });
  }

  // =========================================================================
  // [TEMP_TEST_START] 임시 주행 시뮬레이션 헬퍼
  // =========================================================================
  void _simulateRunStep({required double metersToAdd, int secondsToAdd = 0}) {
    setState(() {
      _distanceMeters += metersToAdd;
      _elapsedSeconds += secondsToAdd;
      _elevationGainMeters += metersToAdd * 0.004;
      _bpm = 152 + (_elapsedSeconds % 8);
      _cadence = 172 + (_elapsedSeconds % 4);

      if (_recordedRoute.isEmpty) {
        _recordedRoute.add(_simTrackPoints.first);
      }
      final targetPointsCount = ((_distanceMeters / 120).floor() + 2).clamp(
        2,
        60,
      );
      while (_recordedRoute.length < targetPointsCount) {
        _simRouteIndex = (_simRouteIndex + 1) % _simTrackPoints.length;
        _recordedRoute.add(_simTrackPoints[_simRouteIndex]);
      }
    });
  }
  // =========================================================================
  // [TEMP_TEST_END]
  // =========================================================================

  double get _distanceKm => _distanceMeters / 1000.0;

  String _defaultSessionTitle(DateTime dt) {
    const weekdays = ['월요일', '화요일', '수요일', '목요일', '금요일', '토요일', '일요일'];
    final dayName = weekdays[dt.weekday - 1];
    final period = dt.hour < 12
        ? '오전'
        : dt.hour < 18
        ? '오후'
        : '야간';
    return '$dayName $period 러닝';
  }

  String get _formattedDuration {
    final hours = _elapsedSeconds ~/ 3600;
    final mins = (_elapsedSeconds % 3600) ~/ 60;
    final secs = _elapsedSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String get _formattedPace {
    if (_distanceKm < 0.01 || _elapsedSeconds < 2) return '-\'--\'\'';
    final secPerKm = (_elapsedSeconds / _distanceKm).round();
    final min = secPerKm ~/ 60;
    final sec = secPerKm % 60;
    return '$min\'${sec.toString().padLeft(2, '0')}\'\'';
  }

  int get _calories => (_distanceKm * 65).round();

  String get _formattedDateHeader {
    final y = _startedAt.year;
    final m = _startedAt.month;
    final d = _startedAt.day;
    final ampm = _startedAt.hour < 12 ? '오전' : '오후';
    final h = _startedAt.hour % 12 == 0 ? 12 : _startedAt.hour % 12;
    final min = _startedAt.minute.toString().padLeft(2, '0');
    return '$y. $m. $d. - $ampm $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    switch (_phase) {
      case _RunPhase.idle:
        return _buildIdleMapView(context);
      case _RunPhase.running:
        return _buildRunningOrangeView(context);
      case _RunPhase.paused:
        return _buildPausedView(context);
      case _RunPhase.finished:
        return _buildFinishedSummaryView(context);
    }
  }

  Set<Marker> _buildFieldRaidMarkers() {
    final center = _lastPosition ?? _initialCenter;

    return {
      Marker(
        markerId: const MarkerId('raid_spot_fire'),
        position: LatLng(center.latitude + 0.0015, center.longitude + 0.0012),
        icon:
            _pogoNodeIcons['raid'] ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: const InfoWindow(
          title: '화염 골렘 레이드 (48분 남음)',
          snippet: '탭하여 레이드 화면으로 이동',
        ),
        onTap: () => context.go('/raid'),
      ),
      Marker(
        markerId: const MarkerId('raid_spot_wind'),
        position: LatLng(center.latitude - 0.0007, center.longitude + 0.0011),
        icon:
            _pogoNodeIcons['blue'] ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
        infoWindow: const InfoWindow(
          title: '바람 스프라이트 레이드 (23분 남음)',
          snippet: '탭하여 레이드 화면으로 이동',
        ),
        onTap: () => context.go('/raid'),
      ),
      Marker(
        markerId: const MarkerId('raid_spot_purple'),
        position: LatLng(center.latitude - 0.0010, center.longitude - 0.0009),
        icon:
            _pogoNodeIcons['purple'] ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
        infoWindow: const InfoWindow(
          title: '어둠 러너 스팟',
          snippet: '탭하여 레이드 화면으로 이동',
        ),
        onTap: () => context.go('/raid'),
      ),
    };
  }

  Set<Circle> _buildFieldRadarCircles() {
    return {
      Circle(
        circleId: const CircleId('field_radar_ring'),
        center: _lastPosition ?? _initialCenter,
        radius: 130,
        fillColor: Colors.white.withValues(alpha: 0.08),
        strokeColor: Colors.white.withValues(alpha: 0.85),
        strokeWidth: 2,
      ),
    };
  }

  /// 0. 시작 전 포켓몬 GO 필드 맵 화면
  Widget _buildIdleMapView(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: const Color(0xFF9BE39B),
      body: SizedBox(
        width: screenSize.width,
        height: screenSize.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GoogleMap(
              initialCameraPosition: const CameraPosition(
                target: _initialCenter,
                zoom: 16.4,
                tilt: 48,
                bearing: -12,
              ),
              markers: _buildFieldRaidMarkers(),
              circles: _buildFieldRadarCircles(),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              compassEnabled: false,
              mapToolbarEnabled: false,
              onMapCreated: (controller) {
                if (!_idleMapController.isCompleted) {
                  _idleMapController.complete(controller);
                }
              },
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _MapCircleButton(
                        icon: Icons.arrow_back_rounded,
                        onTap: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/home');
                          }
                        },
                      ),
                      Row(
                        children: [
                          _RaidQuickChip(onTap: () => context.go('/raid')),
                          const SizedBox(width: 8),
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.92),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.16),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.explore_rounded,
                              color: Color(0xFFE53935),
                              size: 24,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 74,
                            height: 74,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF16212B),
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.25),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.face_rounded,
                              color: Colors.white,
                              size: 42,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'LV.14 · Runner_G',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF10253B),
                              shadows: [
                                Shadow(color: Colors.white, blurRadius: 4),
                              ],
                            ),
                          ),
                          const SizedBox(height: 3),
                          SizedBox(
                            width: 84,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: const LinearProgressIndicator(
                                value: 0.68,
                                minHeight: 6,
                                backgroundColor: Color(0xFF284642),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF38E8B0),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: _startNewRun,
                        child: Container(
                          width: 82,
                          height: 82,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [_brandOrangeLight, _brandOrange],
                            ),
                            border: Border.all(color: Colors.white, width: 4),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.28),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 30,
                              ),
                              Text(
                                'RUN',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => context.go('/raid'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.16),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.bolt_rounded,
                                size: 18,
                                color: Color(0xFFE85D2A),
                              ),
                              SizedBox(width: 4),
                              Icon(
                                Icons.shield_rounded,
                                size: 18,
                                color: Color(0xFF2B79B9),
                              ),
                              SizedBox(width: 4),
                              Icon(
                                Icons.whatshot_rounded,
                                size: 22,
                                color: Color(0xFF10253B),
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
          ],
        ),
      ),
    );
  }

  /// 1. 러닝 진행 중 UI
  Widget _buildRunningOrangeView(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final currentPos = _recordedRoute.isNotEmpty
        ? _recordedRoute.last
        : _initialCenter;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F1EC),
      body: Stack(
        children: [
          SizedBox(
            height: screenHeight,
            width: double.infinity,
            child: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: currentPos,
                    zoom: 15.8,
                  ),
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  compassEnabled: false,
                  mapToolbarEnabled: false,
                  polylines: {
                    if (_recordedRoute.length >= 2)
                      Polyline(
                        polylineId: const PolylineId('running_route'),
                        points: _recordedRoute,
                        color: const Color(0xFF16212B),
                        width: 6,
                      ),
                  },
                ),
                IgnorePointer(
                  child: Container(
                    color: const Color(0xFFE85D2A).withValues(alpha: 0.42),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF16212B).withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFF38E8B0).withValues(alpha: 0.8),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.directions_run_rounded,
                          color: Color(0xFF38E8B0),
                          size: 18,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'LIVE FIELD',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFF16212B).withValues(alpha: 0.15),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Text(
                      '$_formattedDuration · ${_bpm > 0 ? '$_bpm BPM' : '-- BPM'}',
                      style: const TextStyle(
                        color: Color(0xFF16212B),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF9F5).withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formattedPace,
                      style: const TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        height: 1.05,
                        color: Color(0xFF16212B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '평균 페이스',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE85D2A).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0xFFE85D2A)
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        '${_distanceKm.toStringAsFixed(2)} km',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFE85D2A),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16212B).withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                '[임시 테스트] 자동 주행',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF16212B),
                                ),
                              ),
                              Switch(
                                value: _isAutoSimulating,
                                activeTrackColor: const Color(0xFFE85D2A),
                                onChanged: (v) =>
                                    setState(() => _isAutoSimulating = v),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _simulateRunStep(
                                    metersToAdd: 250,
                                    secondsToAdd: 80,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF16212B),
                                    side: BorderSide(
                                      color: const Color(0xFF16212B)
                                          .withValues(alpha: 0.25),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    '+0.25km 뜀',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _simulateRunStep(
                                    metersToAdd: 1000,
                                    secondsToAdd: 315,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFE85D2A),
                                    side: BorderSide(
                                      color: const Color(0xFFE85D2A)
                                          .withValues(alpha: 0.45),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    '+1.00km 뜀',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: _pauseRun,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: const Color(0xFF16212B),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.pause_rounded,
                            color: Colors.white,
                            size: 34,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'PAUSE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _PageDot(active: true),
                        SizedBox(width: 8),
                        _PageDot(active: false),
                        SizedBox(width: 8),
                        _PageDot(active: false),
                      ],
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

  /// 2. 일시정지 UI
  Widget _buildPausedView(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final currentPos = _recordedRoute.isNotEmpty
        ? _recordedRoute.last
        : _initialCenter;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F1EC),
      body: Stack(
        children: [
          SizedBox(
            height: screenHeight * 0.58,
            width: double.infinity,
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: currentPos,
                zoom: 15.8,
              ),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              compassEnabled: false,
              mapToolbarEnabled: false,
              polylines: {
                if (_recordedRoute.length >= 2)
                  Polyline(
                    polylineId: const PolylineId('paused_route'),
                    points: _recordedRoute,
                    color: const Color(0xFFE85D2A),
                    width: 6,
                  ),
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF16212B).withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFF38E8B0).withValues(alpha: 0.75),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.radar, color: Color(0xFF38E8B0), size: 18),
                        SizedBox(width: 6),
                        Text(
                          'FIELD PAUSED',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFFE85D2A).withValues(alpha: 0.45),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Text(
                      '${_distanceKm.toStringAsFixed(2)} KM · $_formattedPace',
                      style: const TextStyle(
                        color: Color(0xFF16212B),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: screenHeight * 0.47,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFFAF9F5),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                ),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 22,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                  child: Column(
                    children: [
                      Container(
                        width: 42,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16212B)
                              .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFF16212B)
                                .withValues(alpha: 0.08),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _PausedStatTile(
                                    value: _distanceKm.toStringAsFixed(2),
                                    label: '킬로미터',
                                    accentColor: const Color(0xFFE85D2A),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _PausedStatTile(
                                    value: _formattedPace,
                                    label: '평균 페이스',
                                    accentColor: const Color(0xFF1D9BF0),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _PausedStatTile(
                                    value: _formattedDuration,
                                    label: '시간',
                                    accentColor: const Color(0xFF16212B),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _PausedStatTile(
                                    value: '$_calories',
                                    label: '칼로리',
                                    accentColor: const Color(0xFFE85D2A),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _PausedStatTile(
                                    value: '${_elevationGainMeters.round()}m',
                                    label: '고도',
                                    accentColor: const Color(0xFF16A34A),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _PausedStatTile(
                                    value: _bpm > 0 ? '$_bpm' : '--',
                                    label: 'BPM',
                                    accentColor: const Color(0xFFDC2626),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GestureDetector(
                                onTap: _finishRun,
                                child: Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF16212B),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.2,
                                        ),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: const Center(
                                    child: Icon(
                                      Icons.stop_rounded,
                                      color: Colors.white,
                                      size: 30,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              const Text(
                                'FINISH',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  color: Color(0xFF16212B),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 44),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GestureDetector(
                                onTap: _resumeRun,
                                child: Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE85D2A),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFE85D2A)
                                            .withValues(alpha: 0.35),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: const Center(
                                    child: Padding(
                                      padding: EdgeInsets.only(left: 3),
                                      child: Icon(
                                        Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 36,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              const Text(
                                'RESUME',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  color: Color(0xFFE85D2A),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _PageDot(active: false),
                          SizedBox(width: 8),
                          _PageDot(active: true),
                          SizedBox(width: 8),
                          _PageDot(active: false),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 3. 러닝 종료 요약 UI
  Widget _buildFinishedSummaryView(BuildContext context) {
    final hasRoute = _recordedRoute.length >= 2;
    final routePoints = hasRoute
        ? _recordedRoute
        : [_lastPosition ?? _initialCenter, _lastPosition ?? _initialCenter];

    final kmMilestoneCount = _distanceKm.floor();
    final Set<Marker> kmMarkers = {};

    if (hasRoute) {
      for (int i = 1; i <= kmMilestoneCount; i++) {
        final ratio = (i / _distanceKm).clamp(0.0, 1.0);
        final idx = (ratio * (routePoints.length - 1)).round();
        kmMarkers.add(
          Marker(
            markerId: MarkerId('km_$i'),
            position: routePoints[idx],
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueGreen,
            ),
            infoWindow: InfoWindow(title: '$i km'),
          ),
        );
      }
      kmMarkers.add(
        Marker(
          markerId: const MarkerId('finish_point'),
          position: routePoints.last,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: InfoWindow(
            title: '완주 지점',
            snippet: '${_distanceKm.toStringAsFixed(2)} km',
          ),
        ),
      );
    }

    final centerIndex = math.max(
      0,
      math.min(routePoints.length - 1, routePoints.length ~/ 2),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: _resetToIdleMap,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                      color: Colors.black87,
                    ),
                  ),
                  TextButton(
                    onPressed: _resetToIdleMap,
                    child: const Text(
                      '완료',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFE85D2A),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _formattedDateHeader,
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.black54,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _runTitle,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _showEditTitleDialog(context),
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
              const Divider(height: 20, color: Color(0xFFEEEEEE)),
              Text(
                _distanceKm.toStringAsFixed(2),
                style: const TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF111111),
                  height: 1.05,
                  letterSpacing: -1.5,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '킬로미터',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.black54,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: _SummaryStatBlock(
                      value: _formattedPace,
                      label: '평균 페이스',
                    ),
                  ),
                  Expanded(
                    child: _SummaryStatBlock(
                      value: _formattedDuration,
                      label: '시간',
                    ),
                  ),
                  Expanded(
                    child: _SummaryStatBlock(value: '$_calories', label: '칼로리'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _SummaryStatBlock(
                      value: '${_elevationGainMeters.round()} m',
                      label: '고도 상승',
                    ),
                  ),
                  Expanded(
                    child: _SummaryStatBlock(
                      value: _bpm > 0 ? '$_bpm' : '--',
                      label: '평균 심박수',
                      trailingIcon: Icons.favorite_border_rounded,
                    ),
                  ),
                  Expanded(
                    child: _SummaryStatBlock(
                      value: _cadence > 0 ? '$_cadence' : '--',
                      label: '케이던스',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 230,
                  width: double.infinity,
                  child: GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: routePoints[centerIndex],
                      zoom: 14.8,
                    ),
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    compassEnabled: false,
                    mapToolbarEnabled: false,
                    markers: kmMarkers,
                    polylines: {
                      if (hasRoute)
                        Polyline(
                          polylineId: const PolylineId('finished_route'),
                          points: routePoints,
                          color: const Color(0xFF7CB342),
                          width: 6,
                        ),
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditTitleDialog(BuildContext context) {
    final controller = TextEditingController(text: _runTitle);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '러닝 제목 수정',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '예: 일요일 야간 러닝'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () {
              final next = controller.text.trim();
              if (next.isNotEmpty) {
                setState(() => _runTitle = next);
              }
              Navigator.pop(ctx);
            },
            child: const Text('저장'),
          ),
        ],
      ),
    );
  }
}

class _SummaryStatBlock extends StatelessWidget {
  final String value;
  final String label;
  final IconData? trailingIcon;

  const _SummaryStatBlock({
    required this.value,
    required this.label,
    this.trailingIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: Color(0xFF111111),
              ),
            ),
            if (trailingIcon != null) ...[
              const SizedBox(width: 4),
              Icon(trailingIcon, size: 15, color: Colors.black45),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black54,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _PageDot extends StatelessWidget {
  final bool active;

  const _PageDot({required this.active});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? const Color(0xFF111111) : Colors.black26,
      ),
    );
  }
}

class _MapCircleButton extends StatelessWidget {
  const _MapCircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.94),
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black26,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, size: 20, color: Colors.black87),
        ),
      ),
    );
  }
}

class _RaidQuickChip extends StatelessWidget {
  const _RaidQuickChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF7CB342), Color(0xFF4A6B22)],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt_rounded, color: Colors.white, size: 16),
            SizedBox(width: 4),
            Text(
              'RAID',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PausedStatTile extends StatelessWidget {
  const _PausedStatTile({
    required this.value,
    required this.label,
    required this.accentColor,
  });

  final String value;
  final String label;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F6F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.22)),
      ),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }
}
