import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../services/raid_socket_service.dart';

class RaidRoom {
  final String id;
  final String bossName;
  final DateTime startTime;
  final int durationMinutes;
  final double targetHpKm;
  final List<String> participantTiers;
  final bool hasFirstTimeRunner;

  const RaidRoom({
    required this.id,
    required this.bossName,
    required this.startTime,
    required this.durationMinutes,
    required this.targetHpKm,
    this.participantTiers = const ['SILVER II', 'GOLD III', 'SILVER I'],
    this.hasFirstTimeRunner = false,
  });

  String get calculatedDifficulty {
    if (hasFirstTimeRunner) {
      return '하급 (Tier 2 보정 적용 · 입문자 포함)';
    }
    if (targetHpKm >= 25.0) return '상급 (Tier 4 · 정예 토벌)';
    if (targetHpKm >= 15.0) return '중급 (Tier 3 · 표준 레이드)';
    return '하급 (Tier 2 · 협동 입문)';
  }

  String get remainingTimeBadgeText {
    final diff = startTime.difference(DateTime.now());
    if (diff.isNegative) return '입장 가능 · 진행중';
    final mins = diff.inMinutes;
    final secs = diff.inSeconds % 60;
    return '대기 ${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}

class RaidLobbyParticipant {
  final String userId;
  final String nickname;
  final String tier;
  final double totalDistanceKm;
  final int raidClearCount;
  final String mainShoe;

  const RaidLobbyParticipant({
    required this.userId,
    required this.nickname,
    required this.tier,
    required this.totalDistanceKm,
    required this.raidClearCount,
    required this.mainShoe,
  });
}

class RaidParticipantRank {
  final String nickname;
  final double distanceKm;
  final String pace;
  final bool isMe;

  const RaidParticipantRank({
    required this.nickname,
    required this.distanceKm,
    required this.pace,
    this.isMe = false,
  });
}

class RaidBattleState {
  final List<RaidRoom> rooms;
  final RaidRoom? activeRoom;
  final bool isInBattle;
  final bool isMockMode;
  final bool isSocketConnected;
  final double bossMaxHp;
  final double bossRemainingHp;
  final double myDistanceKm;
  final double mySpeedKmh;
  final int mySpm;
  final int elapsedSeconds;
  final List<RaidParticipantRank> rankings;
  final List<String> combatLogs;
  final String? cheatWarningMessage;
  final bool isCompleted;

  // 대기실 채팅, 참여자 프로필, 퇴장/이탈 보정 상태
  final List<RaidLobbyParticipant> lobbyParticipants;
  final List<RaidChatMessageEvent> chatMessages;
  final String? kickedReasonMessage;
  final String? toastNoticeMessage;

  const RaidBattleState({
    this.rooms = const [],
    this.activeRoom,
    this.isInBattle = false,
    this.isMockMode = true,
    this.isSocketConnected = false,
    this.bossMaxHp = 15.0,
    this.bossRemainingHp = 15.0,
    this.myDistanceKm = 0.0,
    this.mySpeedKmh = 0.0,
    this.mySpm = 0,
    this.elapsedSeconds = 0,
    this.rankings = const [],
    this.combatLogs = const [],
    this.cheatWarningMessage,
    this.isCompleted = false,
    this.lobbyParticipants = const [],
    this.chatMessages = const [],
    this.kickedReasonMessage,
    this.toastNoticeMessage,
  });

  String get myPaceFormatted {
    if (myDistanceKm < 0.01 || elapsedSeconds == 0) return '--\'--"';
    final secPerKm = (elapsedSeconds / myDistanceKm).round();
    final min = secPerKm ~/ 60;
    final sec = secPerKm % 60;
    return "$min'${sec.toString().padLeft(2, '0')}\"";
  }

  RaidBattleState copyWith({
    List<RaidRoom>? rooms,
    RaidRoom? activeRoom,
    bool? isInBattle,
    bool? isMockMode,
    bool? isSocketConnected,
    double? bossMaxHp,
    double? bossRemainingHp,
    double? myDistanceKm,
    double? mySpeedKmh,
    int? mySpm,
    int? elapsedSeconds,
    List<RaidParticipantRank>? rankings,
    List<String>? combatLogs,
    String? cheatWarningMessage,
    bool clearCheatWarning = false,
    bool? isCompleted,
    List<RaidLobbyParticipant>? lobbyParticipants,
    List<RaidChatMessageEvent>? chatMessages,
    String? kickedReasonMessage,
    bool clearKickedReason = false,
    String? toastNoticeMessage,
    bool clearToastNotice = false,
  }) {
    return RaidBattleState(
      rooms: rooms ?? this.rooms,
      activeRoom: activeRoom ?? this.activeRoom,
      isInBattle: isInBattle ?? this.isInBattle,
      isMockMode: isMockMode ?? this.isMockMode,
      isSocketConnected: isSocketConnected ?? this.isSocketConnected,
      bossMaxHp: bossMaxHp ?? this.bossMaxHp,
      bossRemainingHp: bossRemainingHp ?? this.bossRemainingHp,
      myDistanceKm: myDistanceKm ?? this.myDistanceKm,
      mySpeedKmh: mySpeedKmh ?? this.mySpeedKmh,
      mySpm: mySpm ?? this.mySpm,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      rankings: rankings ?? this.rankings,
      combatLogs: combatLogs ?? this.combatLogs,
      cheatWarningMessage: clearCheatWarning
          ? null
          : (cheatWarningMessage ?? this.cheatWarningMessage),
      isCompleted: isCompleted ?? this.isCompleted,
      lobbyParticipants: lobbyParticipants ?? this.lobbyParticipants,
      chatMessages: chatMessages ?? this.chatMessages,
      kickedReasonMessage: clearKickedReason
          ? null
          : (kickedReasonMessage ?? this.kickedReasonMessage),
      toastNoticeMessage: clearToastNotice
          ? null
          : (toastNoticeMessage ?? this.toastNoticeMessage),
    );
  }
}

class RaidNotifier extends Notifier<RaidBattleState> {
  Timer? _lobbyCountdownTimer;
  Timer? _battleSecondTimer;
  Timer? _delta10SecTimer;
  StreamSubscription? _hpSub;
  StreamSubscription? _cheatSub;
  StreamSubscription? _chatSub;
  StreamSubscription? _kickedSub;
  StreamSubscription? _playerLeftSub;
  StreamSubscription? _connSub;

  double _pendingDeltaKm = 0.0;
  int _pendingStepCount = 0;
  String _currentUserId = 'user_local';
  String _currentNickname = '러너';

  /// REQ-RAID-08: 클라이언트 1차 비속어 필터링 금칙어 목록
  static const List<String> _profanityWords = [
    '시발',
    '씨발',
    '병신',
    '새끼',
    '개새끼',
    '존나',
    '미친놈',
    '닥쳐',
    '꺼져',
    'fuck',
    'shit',
  ];

  Dio get _dio => ref.read(dioProvider);
  RaidSocketService get _socketService => ref.read(raidSocketServiceProvider);

  @override
  RaidBattleState build() {
    // 대기실 실시간 채팅 스트림 구독 연결
    _chatSub?.cancel();
    _chatSub = _socketService.chatStream.listen((msgEvent) {
      final alreadyExists = state.chatMessages.any((m) => m.id == msgEvent.id);
      if (!alreadyExists) {
        state = state.copyWith(chatMessages: [...state.chatMessages, msgEvent]);
      }
    });

    ref.onDispose(() {
      _lobbyCountdownTimer?.cancel();
      _battleSecondTimer?.cancel();
      _delta10SecTimer?.cancel();
      _hpSub?.cancel();
      _cheatSub?.cancel();
      _chatSub?.cancel();
      _kickedSub?.cancel();
      _playerLeftSub?.cancel();
      _connSub?.cancel();
    });

    _lobbyCountdownTimer?.cancel();
    _lobbyCountdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!state.isInBattle) {
        state = state.copyWith(rooms: [...state.rooms]);
      }
    });

    return RaidBattleState(
      rooms: [
        RaidRoom(
          id: 'raid_01',
          bossName: '화염 골렘 이그니스',
          startTime: DateTime.now().add(
            const Duration(minutes: 14, seconds: 30),
          ),
          durationMinutes: 45,
          targetHpKm: 15.0,
          participantTiers: const ['SILVER II', 'BRONZE I', 'SILVER I'],
          hasFirstTimeRunner: true,
        ),
        RaidRoom(
          id: 'raid_02',
          bossName: '서리 와이번 글라시아',
          startTime: DateTime.now().add(
            const Duration(minutes: 28, seconds: 10),
          ),
          durationMinutes: 60,
          targetHpKm: 20.0,
          participantTiers: const ['GOLD III', 'SILVER I', 'GOLD II'],
          hasFirstTimeRunner: false,
        ),
        RaidRoom(
          id: 'raid_03',
          bossName: '심연의 히드라',
          startTime: DateTime.now().add(
            const Duration(minutes: 55, seconds: 0),
          ),
          durationMinutes: 90,
          targetHpKm: 30.0,
          participantTiers: const ['PLATINUM IV', 'GOLD I', 'GOLD II'],
          hasFirstTimeRunner: false,
        ),
      ],
      lobbyParticipants: const [
        RaidLobbyParticipant(
          userId: 'user_minsu',
          nickname: '파티원_민수',
          tier: 'GOLD III',
          totalDistanceKm: 148.2,
          raidClearCount: 19,
          mainShoe: '아식스 노바블라스트 4',
        ),
        RaidLobbyParticipant(
          userId: 'user_jieun',
          nickname: '파티원_지은',
          tier: 'SILVER I',
          totalDistanceKm: 84.5,
          raidClearCount: 11,
          mainShoe: '나이키 페가수스 41',
        ),
        RaidLobbyParticipant(
          userId: 'user_junho',
          nickname: '파티원_준호',
          tier: 'BRONZE I',
          totalDistanceKm: 22.0,
          raidClearCount: 2,
          mainShoe: '뉴발란스 1080 v13',
        ),
      ],
      chatMessages: [
        RaidChatMessageEvent(
          id: 'sys_welcome',
          senderId: 'system',
          nickname: 'SYSTEM',
          text: '대기실 채팅에 입장했습니다. 서로 존중하는 러닝 매너를 지켜주세요!',
          timestamp: DateTime.now().subtract(const Duration(minutes: 2)),
          isSystem: true,
        ),
        RaidChatMessageEvent(
          id: 'msg_1',
          senderId: 'user_minsu',
          nickname: '파티원_민수',
          tier: 'GOLD III',
          text: '안녕하세요! 오늘 화염 골렘 5분 초반 페이스로 같이 깨보죠 🔥',
          timestamp: DateTime.now().subtract(const Duration(minutes: 1)),
        ),
        RaidChatMessageEvent(
          id: 'msg_2',
          senderId: 'user_jieun',
          nickname: '파티원_지은',
          tier: 'SILVER I',
          text: '좋습니다! 스트레칭 끝내고 출발 대기 중입니다~',
          timestamp: DateTime.now().subtract(const Duration(seconds: 30)),
        ),
      ],
    );
  }

  /// 관리자(ADMIN) 전용 레이드 개설 -> POST /api/admin/raids
  Future<void> createAdminRaid({
    required String bossName,
    required DateTime startTime,
    required int durationMinutes,
    required double targetHpKm,
  }) async {
    try {
      await _dio.post(
        '/admin/raids',
        data: {
          'bossName': bossName,
          'startTime': startTime.toIso8601String(),
          'durationMinutes': durationMinutes,
          'targetDistanceKm': targetHpKm,
        },
      );
    } catch (_) {}

    final newRoom = RaidRoom(
      id: 'raid_${DateTime.now().millisecondsSinceEpoch}',
      bossName: bossName,
      startTime: startTime,
      durationMinutes: durationMinutes,
      targetHpKm: targetHpKm,
      participantTiers: const ['SILVER II'],
      hasFirstTimeRunner: true,
    );

    state = state.copyWith(rooms: [newRoom, ...state.rooms]);
  }

  /// REQ-RAID-07 & REQ-RAID-08: 대기실 채팅 전송 + 클라이언트 1차 비속어 필터링
  String? sendLobbyChat({
    required String userId,
    required String nickname,
    required String rawText,
  }) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return null;

    final lower = trimmed.toLowerCase();
    final hasProfanity = _profanityWords.any((word) => lower.contains(word));
    if (hasProfanity) {
      return '비속어 및 부적절한 표현이 감지되어 메시지 전송이 차단되었습니다.';
    }

    final roomId = state.rooms.isNotEmpty ? state.rooms.first.id : 'raid_01';
    _socketService.sendChatMessage(
      raidId: roomId,
      senderId: userId,
      nickname: nickname,
      tier: 'SILVER II',
      text: trimmed,
    );

    final newMsg = RaidChatMessageEvent(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      senderId: userId,
      nickname: nickname,
      tier: 'SILVER II',
      text: trimmed,
      timestamp: DateTime.now(),
    );

    state = state.copyWith(chatMessages: [...state.chatMessages, newMsg]);
    return null;
  }

  /// REQ-RAID-08: 채팅 신고 및 퇴장 처리 시뮬레이션/소켓 송신
  void reportAndKickParticipant({
    required RaidChatMessageEvent targetMessage,
    required String reason,
  }) {
    final roomId = state.rooms.isNotEmpty ? state.rooms.first.id : 'raid_01';
    _socketService.reportUser(
      raidId: roomId,
      targetUserId: targetMessage.senderId,
      targetNickname: targetMessage.nickname,
      reason: reason,
    );

    final updatedParticipants = state.lobbyParticipants
        .where((p) => p.userId != targetMessage.senderId)
        .toList();

    final systemMsg = RaidChatMessageEvent(
      id: 'kick_${DateTime.now().millisecondsSinceEpoch}',
      senderId: 'system',
      nickname: 'SYSTEM',
      text:
          '🚨 신고 접수로 [${targetMessage.nickname}] 님이 대기실에서 퇴장 처리되었습니다. (사유: $reason)',
      timestamp: DateTime.now(),
      isSystem: true,
    );

    state = state.copyWith(
      lobbyParticipants: updatedParticipants,
      chatMessages: [...state.chatMessages, systemMsg],
      toastNoticeMessage:
          '${targetMessage.nickname} 님에 대한 신고 및 퇴장 조치가 완료되었습니다.',
    );
  }

  /// 대기실 입장 및 소켓 join_raid 송신 + 보스 전투 시작
  Future<void> enterRaidBattle({
    required RaidRoom room,
    required String userId,
    required String nickname,
  }) async {
    _currentUserId = userId;
    _currentNickname = nickname;
    _pendingDeltaKm = 0.0;
    _pendingStepCount = 0;

    _socketService.connectAndJoin(raidId: room.id, nickname: nickname);

    _connSub?.cancel();
    _connSub = _socketService.connectionStream.listen((connected) {
      state = state.copyWith(
        isSocketConnected: connected,
        toastNoticeMessage: connected
            ? '실시간 레이드 서버와 연결되었습니다.'
            : '네트워크 불안정 감지 · 오프라인 버퍼링 및 자동 재연결 중...',
      );
    });

    _hpSub?.cancel();
    _hpSub = _socketService.hpStream.listen((event) {
      final updatedLogs = [
        '⚔️ ${event.lastAttacker}의 타격! -${event.damage.toStringAsFixed(2)}km',
        ...state.combatLogs,
      ].take(6).toList();

      state = state.copyWith(
        bossRemainingHp: event.remainingHp.clamp(0.0, state.bossMaxHp),
        combatLogs: updatedLogs,
        isCompleted: event.remainingHp <= 0,
      );
    });

    _cheatSub?.cancel();
    _cheatSub = _socketService.cheatWarningStream.listen((msg) {
      state = state.copyWith(cheatWarningMessage: msg);
    });

    _kickedSub?.cancel();
    _kickedSub = _socketService.kickedStream.listen((reason) {
      state = state.copyWith(kickedReasonMessage: reason);
    });

    _playerLeftSub?.cancel();
    _playerLeftSub = _socketService.playerLeftStream.listen((event) {
      _applyPlayerLeftScaleDown(event.nickname);
    });

    final initialRanks = [
      RaidParticipantRank(
        nickname: nickname,
        distanceKm: 0.0,
        pace: '--\'--"',
        isMe: true,
      ),
      const RaidParticipantRank(
        nickname: '파티원_민수',
        distanceKm: 1.42,
        pace: "5'15\"",
      ),
      const RaidParticipantRank(
        nickname: '파티원_지은',
        distanceKm: 1.18,
        pace: "5'28\"",
      ),
    ];

    final startHp = (room.targetHpKm - 2.60).clamp(1.0, room.targetHpKm);

    state = state.copyWith(
      activeRoom: room,
      isInBattle: true,
      bossMaxHp: room.targetHpKm,
      bossRemainingHp: startHp,
      myDistanceKm: 0.0,
      mySpeedKmh: 0.0,
      mySpm: 0,
      elapsedSeconds: 0,
      rankings: initialRanks,
      combatLogs: ['🔥 [${room.bossName}] 레이드 전투에 입장했습니다!'],
      clearCheatWarning: true,
      clearToastNotice: true,
      isCompleted: false,
    );

    _battleSecondTimer?.cancel();
    _battleSecondTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.isInBattle && !state.isCompleted) {
        state = state.copyWith(elapsedSeconds: state.elapsedSeconds + 1);
      }
    });

    _delta10SecTimer?.cancel();
    _delta10SecTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (state.isInBattle && !state.isCompleted && state.activeRoom != null) {
        _socketService.sendRunDelta(
          raidId: state.activeRoom!.id,
          userId: _currentUserId,
          deltaKm: _pendingDeltaKm,
          speedKmh: state.mySpeedKmh,
          stepCount: _pendingStepCount,
          spm: state.mySpm,
        );
        _pendingDeltaKm = 0.0;
        _pendingStepCount = 0;
      }
    });
  }

  /// REQ-RAID-09: 파티원 중도 이탈 시 남은 인원 비율에 맞춰 보스 목표 HP 보정
  void simulatePartyMemberAbandon() {
    if (!state.isInBattle || state.rankings.length <= 1) return;
    final leavingMember = state.rankings.firstWhere(
      (r) => !r.isMe,
      orElse: () => state.rankings.last,
    );
    _applyPlayerLeftScaleDown(leavingMember.nickname);
  }

  void _applyPlayerLeftScaleDown(String leftNickname) {
    final beforeCount = state.rankings.length;
    if (beforeCount <= 1) return;

    final remainingRanks = state.rankings
        .where((r) => r.nickname != leftNickname)
        .toList();
    final afterCount = remainingRanks.length;
    final ratio = afterCount / beforeCount;

    final adjustedMaxHp = double.parse(
      (state.bossMaxHp * ratio).toStringAsFixed(2),
    );
    final adjustedRemainingHp = double.parse(
      (state.bossRemainingHp * ratio).toStringAsFixed(2),
    );

    state = state.copyWith(
      bossMaxHp: adjustedMaxHp,
      bossRemainingHp: adjustedRemainingHp,
      rankings: remainingRanks,
      toastNoticeMessage:
          '⚠️ [$leftNickname] 중도 이탈! 남은 $afterCount인 기준으로 목표 거리가 ${adjustedMaxHp.toStringAsFixed(1)}km로 보정되었습니다.',
      combatLogs: [
        '⚠️ [$leftNickname] 중도 이탈 → 남은 인원($afterCount명) 기준 목표 HP 하향 보정 완료',
        ...state.combatLogs,
      ].take(6).toList(),
    );
  }

  void toggleMockMode(bool enabled) {
    state = state.copyWith(isMockMode: enabled);
  }

  void triggerMockNormalRun() {
    if (!state.isInBattle || state.isCompleted) return;

    const deltaKm = 0.15;
    const speedKmh = 10.8;
    const spm = 160;
    const steps = 140;

    _pendingDeltaKm += deltaKm;
    _pendingStepCount += steps;

    final nextMyDist = state.myDistanceKm + deltaKm;
    final nextHp = (state.bossRemainingHp - deltaKm).clamp(
      0.0,
      state.bossMaxHp,
    );
    final nextElapsed = state.elapsedSeconds == 0 ? 50 : state.elapsedSeconds;

    final updatedRanks = state.rankings.map((r) {
      if (r.isMe) {
        return RaidParticipantRank(
          nickname: _currentNickname,
          distanceKm: nextMyDist,
          pace: "5'33\"",
          isMe: true,
        );
      }
      return r;
    }).toList()..sort((a, b) => b.distanceKm.compareTo(a.distanceKm));

    final logs = [
      '⚔️ $_currentNickname 타격! -${deltaKm.toStringAsFixed(2)}km ($spm SPM)',
      ...state.combatLogs,
    ].take(6).toList();

    state = state.copyWith(
      myDistanceKm: nextMyDist,
      mySpeedKmh: speedKmh,
      mySpm: spm,
      elapsedSeconds: nextElapsed,
      bossRemainingHp: nextHp,
      rankings: updatedRanks,
      combatLogs: logs,
      isCompleted: nextHp <= 0,
    );
  }

  void triggerMockVehicleCheat() {
    if (!state.isInBattle) return;

    if (state.activeRoom != null) {
      _socketService.sendRunDelta(
        raidId: state.activeRoom!.id,
        userId: _currentUserId,
        deltaKm: 0.50,
        speedKmh: 45.0,
        stepCount: 0,
        spm: 0,
      );
    }

    state = state.copyWith(
      cheatWarningMessage: '100m 이상 이동 중 보행 수 0 (0 SPM) 및 비정상 속도(45.0km/h)가 감지되어 보스 타격이 무효화되었습니다.',
      combatLogs: [
        '🚫 [치팅 감지] $_currentNickname의 비정상 이동(0 SPM) 공격 무효화!',
        ...state.combatLogs,
      ].take(6).toList(),
    );
  }

  void dismissCheatWarning() {
    state = state.copyWith(clearCheatWarning: true);
  }

  void dismissKickedReason() {
    state = state.copyWith(clearKickedReason: true);
  }

  void clearToastNotice() {
    state = state.copyWith(clearToastNotice: true);
  }

  void finishRaidAndShowResult() {
    _battleSecondTimer?.cancel();
    _delta10SecTimer?.cancel();
    state = state.copyWith(isCompleted: true);
  }

  /// REQ-RAID-09: 본인 무단 이탈 패널티 확정 처리
  Future<void> abandonRaidWithPenalty() async {
    if (state.activeRoom != null) {
      _socketService.emitAbandonPenalty(
        raidId: state.activeRoom!.id,
        userId: _currentUserId,
        nickname: _currentNickname,
      );
    }
    await exitRaidBattle(
      toastMessage: '🚫 레이드 무단 이탈 패널티(-15 RP · 30분 매칭 제한)가 적용되었습니다.',
    );
  }

  Future<void> exitRaidBattle({String? toastMessage}) async {
    _battleSecondTimer?.cancel();
    _delta10SecTimer?.cancel();
    _socketService.disconnect();

    state = state.copyWith(
      isInBattle: false,
      activeRoom: null,
      isCompleted: false,
      clearCheatWarning: true,
      toastNoticeMessage: toastMessage,
    );
  }
}

final raidProvider = NotifierProvider<RaidNotifier, RaidBattleState>(() {
  return RaidNotifier();
});
