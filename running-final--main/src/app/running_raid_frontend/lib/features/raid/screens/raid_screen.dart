import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/providers/auth_provider.dart';
import '../providers/raid_provider.dart';
import '../services/raid_socket_service.dart';

class RaidScreen extends ConsumerWidget {
  const RaidScreen({super.key});

  /// 관리자(ADMIN) 전용 레이드 개설 다이얼로그 -> POST /api/admin/raids
  void _showCreateRaidDialog(BuildContext context, WidgetRef ref) {
    final bossNameController = TextEditingController(text: 'Iron Golem');
    final durationController = TextEditingController(text: '45');
    final targetHpController = TextEditingController(text: '15.0');
    int startAfterMinutes = 15;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Row(
                    children: [
                      Icon(Icons.shield_rounded, color: Color(0xFFE05A36)),
                      SizedBox(width: 8),
                      Text(
                        'ADMIN · 신규 보스 레이드 개설',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF10253B),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: bossNameController,
                    decoration: InputDecoration(
                      labelText: '보스 이름',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: durationController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: '진행 시간 (분)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: targetHpController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: '목표 거리 / 보스 HP (km)',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: startAfterMinutes,
                    decoration: InputDecoration(
                      labelText: '레이드 시작 시간 설정',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('즉시 시작 (테스트용)')),
                      DropdownMenuItem(
                        value: 15,
                        child: Text('15분 후 시작 (30분 전 대기실)'),
                      ),
                      DropdownMenuItem(
                        value: 30,
                        child: Text('30분 후 시작 (정규 대기실)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setModalState(() => startAfterMinutes = v);
                    },
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () async {
                      final bossName = bossNameController.text.trim().isEmpty
                          ? 'Iron Golem'
                          : bossNameController.text.trim();
                      final duration =
                          int.tryParse(durationController.text.trim()) ?? 45;
                      final targetHp =
                          double.tryParse(targetHpController.text.trim()) ??
                          15.0;

                      await ref
                          .read(raidProvider.notifier)
                          .createAdminRaid(
                            bossName: bossName,
                            startTime: DateTime.now().add(
                              Duration(minutes: startAfterMinutes),
                            ),
                            durationMinutes: duration,
                            targetHpKm: targetHp,
                          );

                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10253B),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      '레이드 개설 및 대기실 오픈',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// 대기실 참여자 프로필 조회 및 실시간 채팅 바텀시트
  void _showLobbyChatAndParticipantsSheet(BuildContext context, WidgetRef ref) {
    final chatController = TextEditingController();
    final authUser = ref.read(authProvider).user;
    final myUserId = authUser?.id ?? 'user_local';
    final myNickname = authUser?.nickname ?? '러너';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Consumer(
          builder: (ctx, sheetRef, _) {
            final state = sheetRef.watch(raidProvider);

            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.78,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  14,
                  18,
                  MediaQuery.of(ctx).viewInsets.bottom + 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '대기실 참여자 프로필 & 실시간 채팅',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF10253B),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 68,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: state.lobbyParticipants.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final p = state.lobbyParticipants[idx];
                          return GestureDetector(
                            onTap: () => _showParticipantProfileDialog(ctx, p),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F6FA),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFD5DEE8),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const CircleAvatar(
                                    radius: 18,
                                    backgroundColor: Color(0xFF10253B),
                                    child: Icon(
                                      Icons.person,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.nickname,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF10253B),
                                        ),
                                      ),
                                      Text(
                                        '${p.tier} · 프로필 보기 >',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Color(0xFF6B7B8C),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const Divider(height: 20),
                    Expanded(
                      child: ListView.builder(
                        itemCount: state.chatMessages.length,
                        itemBuilder: (_, idx) {
                          final msg = state.chatMessages[idx];
                          if (msg.isSystem) {
                            return Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F6FA),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                msg.text,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF6B7B8C),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          }

                          final isMe = msg.senderId == myUserId;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Column(
                              crossAxisAlignment: isMe
                                  ? CrossAxisAlignment.end
                                  : CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${msg.nickname} (${msg.tier})',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF6B7B8C),
                                      ),
                                    ),
                                    if (!isMe) ...[
                                      const SizedBox(width: 6),
                                      GestureDetector(
                                        onTap: () => _showReportDialog(
                                          ctx,
                                          sheetRef,
                                          msg,
                                        ),
                                        child: const Text(
                                          '[신고/퇴장]',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Color(0xFFE05A36),
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMe
                                        ? const Color(0xFF2B79B9)
                                        : const Color(0xFFF1F4F8),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    msg.text,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isMe
                                          ? Colors.white
                                          : const Color(0xFF10253B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: chatController,
                            decoration: InputDecoration(
                              hintText: '파티원에게 메시지 보내기 (비속어 자동 차단)',
                              hintStyle: const TextStyle(fontSize: 12),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: () {
                            final blockReason = sheetRef
                                .read(raidProvider.notifier)
                                .sendLobbyChat(
                                  userId: myUserId,
                                  nickname: myNickname,
                                  rawText: chatController.text,
                                );

                            if (blockReason != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(blockReason),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            } else {
                              chatController.clear();
                            }
                          },
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFF10253B),
                          ),
                          icon: const Icon(Icons.send_rounded, size: 18),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showParticipantProfileDialog(
    BuildContext context,
    RaidLobbyParticipant p,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const CircleAvatar(
              backgroundColor: Color(0xFF10253B),
              child: Icon(Icons.directions_run, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.nickname,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF10253B),
                  ),
                ),
                Text(
                  p.tier,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF2B79B9),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('• 총 누적 주행 거리: ${p.totalDistanceKm.toStringAsFixed(1)} km'),
            const SizedBox(height: 6),
            Text('• 보스 레이드 토벌 성공: ${p.raidClearCount}회'),
            const SizedBox(height: 6),
            Text('• 착용 러닝화: ${p.mainShoe}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
  }

  void _showReportDialog(
    BuildContext context,
    WidgetRef ref,
    RaidChatMessageEvent msg,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '채팅 신고 및 퇴장 처리',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
        ),
        content: Text(
          '[${msg.nickname}] 님의 메시지("${msg.text}")를 비매너/비속어 사유로 신고하고 대기실에서 퇴장시킬까요?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () {
              ref
                  .read(raidProvider.notifier)
                  .reportAndKickParticipant(
                    targetMessage: msg,
                    reason: '비속어 및 비매너 채팅 신고',
                  );
              Navigator.pop(ctx);
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('신고 및 퇴장'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final raidState = ref.watch(raidProvider);
    final authUser = ref.watch(authProvider).user;
    final isAdmin = authUser?.isAdmin == true;

    ref.listen<String?>(raidProvider.select((s) => s.cheatWarningMessage), (
      prev,
      next,
    ) {
      if (next != null && next != prev) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Row(
              children: [
                Icon(Icons.gpp_bad_rounded, color: Colors.red, size: 26),
                SizedBox(width: 8),
                Text('부정 주행 경고', style: TextStyle(fontWeight: FontWeight.w900)),
              ],
            ),
            content: Text(next, style: const TextStyle(height: 1.4)),
            actions: [
              FilledButton(
                onPressed: () {
                  ref.read(raidProvider.notifier).dismissCheatWarning();
                  Navigator.pop(ctx);
                },
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('확인 (공격 무효화)'),
              ),
            ],
          ),
        );
      }
    });

    ref.listen<String?>(raidProvider.select((s) => s.kickedReasonMessage), (
      prev,
      next,
    ) {
      if (next != null && next != prev) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text(
              '대기실 강제 퇴장 안내',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
            content: Text(next),
            actions: [
              FilledButton(
                onPressed: () {
                  ref.read(raidProvider.notifier).dismissKickedReason();
                  ref.read(raidProvider.notifier).exitRaidBattle();
                  Navigator.pop(ctx);
                },
                child: const Text('확인'),
              ),
            ],
          ),
        );
      }
    });

    ref.listen<String?>(raidProvider.select((s) => s.toastNoticeMessage), (
      prev,
      next,
    ) {
      if (next != null && next != prev) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next),
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.read(raidProvider.notifier).clearToastNotice();
      }
    });

    if (raidState.isInBattle && raidState.activeRoom != null) {
      return const _RaidBattleScreen();
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FA),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'lobby_chat_btn',
            onPressed: () => _showLobbyChatAndParticipantsSheet(context, ref),
            backgroundColor: const Color(0xFF10253B),
            foregroundColor: Colors.white,
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
            label: Text(
              '채팅 · 파티원 (${raidState.lobbyParticipants.length})',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
          if (isAdmin) ...[
            const SizedBox(height: 10),
            FloatingActionButton.extended(
              heroTag: 'admin_create_raid_btn',
              onPressed: () => _showCreateRaidDialog(context, ref),
              backgroundColor: const Color(0xFF2B79B9),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                '레이드 개설',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ],
      ),
      // '노드' 탭 제거 완료: 0 = 홈, 1 = 레이드, 2 = 설정
      bottomNavigationBar: _RaidBottomNavBar(
        currentIndex: 1,
        onTap: (index) {
          if (index == 0) context.go('/home');
          if (index == 2) {
            if (isAdmin) {
              _showCreateRaidDialog(context, ref);
            } else {
              _showLobbyChatAndParticipantsSheet(context, ref);
            }
          }
        },
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 상단 헤더 (뒤로가기 + 타이틀 + 내 러너 티어 요약)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => context.go('/home'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10253B),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.arrow_back_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          SizedBox(width: 4),
                          Text(
                            '뒤로',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Text(
                    '참여 가능 레이드',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF10253B),
                      letterSpacing: -0.3,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFD5DEE8)),
                    ),
                    child: Text(
                      authUser?.nickname ?? '러너',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF10253B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.only(bottom: 100),
                  itemCount: raidState.rooms.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final room = raidState.rooms[index];
                    return GestureDetector(
                      onTap: () {
                        ref
                            .read(raidProvider.notifier)
                            .enterRaidBattle(
                              room: room,
                              userId: authUser?.id ?? 'user_local',
                              nickname: authUser?.nickname ?? '러너',
                            );
                      },
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFDCE4EE)),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF10253B)
                                  .withValues(alpha: 0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEAF2FA),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.bolt_rounded,
                                    size: 16,
                                    color: Color(0xFFE05A36),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    room.bossName,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF10253B),
                                    ),
                                  ),
                                ),
                                Text(
                                  '목표 ${room.targetHpKm.toStringAsFixed(1)}km',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '난이도: ${room.calculatedDifficulty} · 참여 티어: ${room.participantTiers.join(', ')} (${room.durationMinutes}분)',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2B79B9),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '시작까지 ${room.remainingTimeBadgeText} · 입장',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RaidBattleScreen extends ConsumerWidget {
  const _RaidBattleScreen();

  void _confirmAbandonPenalty(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: Colors.deepOrange,
              size: 26,
            ),
            SizedBox(width: 8),
            Text('레이드 무단 이탈 경고', style: TextStyle(fontWeight: FontWeight.w900)),
          ],
        ),
        content: const Text(
          '보스 토벌이 완료되기 전에 중도 이탈하면:\n\n'
          '• 티어 포인트(-15 RP) 차감 및 30분 매칭 제한 패널티가 부과됩니다.\n'
          '• 남은 파티원들의 목표 거리가 자동 재보정됩니다.\n\n'
          '정말 이탈하시겠습니까?',
          style: TextStyle(fontSize: 13, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('계속 달리기'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(raidProvider.notifier).abandonRaidWithPenalty();
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('패널티 감수 및 이탈'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(raidProvider);
    final room = state.activeRoom!;
    final hpRatio = state.bossMaxHp > 0
        ? (state.bossRemainingHp / state.bossMaxHp).clamp(0.0, 1.0)
        : 0.0;

    final currentBossHpNum = (state.bossRemainingHp * 1000).round();
    final maxBossHpNum = math.max((state.bossMaxHp * 1000).round(), 1);
    final teamDistanceCurrent = (state.bossMaxHp - state.bossRemainingHp).clamp(
      0.0,
      state.bossMaxHp,
    );
    final teamDistanceRatio = state.bossMaxHp > 0
        ? (teamDistanceCurrent / state.bossMaxHp).clamp(0.0, 1.0)
        : 0.0;

    final currentLapKm = state.myDistanceKm % 1.0;
    final lapRatio = (currentLapKm / 1.0).clamp(0.0, 1.0);
    final totalPartyKm = state.rankings.fold<double>(
      0.0,
      (sum, item) => sum + item.distanceKm,
    );
    final contributionRatio = totalPartyKm > 0
        ? (state.myDistanceKm / totalPartyKm).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      backgroundColor: const Color(0xFFFBFBFD),
      // '노드' 탭 제거 완료: 0 = 홈(이탈 확인), 1 = 레이드, 2 = 설정(정산 종료)
      bottomNavigationBar: _RaidBottomNavBar(
        currentIndex: 1,
        onTap: (index) {
          if (index == 0) _confirmAbandonPenalty(context, ref);
          if (index == 2) {
            ref.read(raidProvider.notifier).finishRaidAndShowResult();
            _showRaidResultSheet(context, ref);
          }
        },
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 상단 타이틀 바
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => _confirmAbandonPenalty(context, ref),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2F6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.exit_to_app_rounded,
                            size: 14,
                            color: Color(0xFF10253B),
                          ),
                          SizedBox(width: 4),
                          Text(
                            '이탈',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF10253B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Text(
                    'Boss Raid',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF10253B),
                      letterSpacing: -0.3,
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      ref.read(raidProvider.notifier).finishRaidAndShowResult();
                      _showRaidResultSheet(context, ref);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E243B),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        '정산 종료',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 다크 네이비 보스 HP 카드
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E243B),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0E243B).withValues(alpha: 0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Boss Raid: ${room.bossName}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        Text(
                          state.myPaceFormatted,
                          style: const TextStyle(
                            color: Color(0xFF9EB0C2),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _HatchedHpBar(ratio: hpRatio),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'BOSS HP: ${_formatComma(currentBossHpNum)} / ${_formatComma(maxBossHpNum)}',
                          style: const TextStyle(
                            color: Color(0xFFD6DEE7),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                        Text(
                          '${(hpRatio * 100).toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: Color(0xFFE05A36),
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // 팀 누적 거리 섹션
              Text(
                '팀 누적 거리: ${teamDistanceCurrent.toStringAsFixed(1)} / ${state.bossMaxHp.toStringAsFixed(1)} km',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF10253B),
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 10),
              _BlueProgressBar(ratio: teamDistanceRatio, height: 11),
              const SizedBox(height: 18),

              // 참여자 4열 그리드 (이름 + 거리 + 준비 완료 배지)
              _ParticipantsGridSection(rankings: state.rankings),
              const SizedBox(height: 18),

              // 하단 요약 카드 (현재 랩 거리 & 기여도)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5EAF0)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF10253B).withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '현재 랩 거리: ${currentLapKm.toStringAsFixed(1)} km',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF10253B),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _BlueProgressBar(ratio: lapRatio, height: 8),
                    const SizedBox(height: 16),
                    Text(
                      '기여도: ${(contributionRatio * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF10253B),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _BlueProgressBar(ratio: contributionRatio, height: 8),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 레이드 & 필드 검증 [테스트 모드]
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6FA),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFD5DEE8)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '🛠️ 레이드 & 필드 검증 [테스트 모드]',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF10253B),
                          ),
                        ),
                        Switch.adaptive(
                          value: state.isMockMode,
                          onChanged: (v) =>
                              ref.read(raidProvider.notifier).toggleMockMode(v),
                        ),
                      ],
                    ),
                    if (state.isMockMode) ...[
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => ref
                                  .read(raidProvider.notifier)
                                  .triggerMockNormalRun(),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2B79B9),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              child: const Text('정상 (+0.15km / 160 SPM)'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => ref
                                  .read(raidProvider.notifier)
                                  .triggerMockVehicleCheat(),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFE05A36),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              child: const Text('치팅 (+0.50km / 0 SPM)'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => ref
                              .read(raidProvider.notifier)
                              .simulatePartyMemberAbandon(),
                          icon: const Icon(Icons.person_off_outlined, size: 15),
                          label: const Text(
                            '파티원 1명 중도 이탈 시뮬레이션 (목표 HP 보정 테스트)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 실시간 전투 로그
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6FA),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: state.combatLogs
                      .map(
                        (log) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            log,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRaidResultSheet(BuildContext context, WidgetRef ref) {
    final state = ref.read(raidProvider);
    final totalPartyKm = state.rankings.fold<double>(
      0.0,
      (sum, item) => sum + item.distanceKm,
    );
    final myRankIndex = state.rankings.indexWhere((r) => r.isMe);
    final myRank = myRankIndex >= 0 ? myRankIndex + 1 : 1;

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '🏆 보스 레이드 결과 정산',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF10253B),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '내 최종 순위: 전체 ${state.rankings.length}명 중 $myRank위 · 총 ${state.myDistanceKm.toStringAsFixed(2)}km (페이스 ${state.myPaceFormatted})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2B79B9),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                '파티원별 데미지 기여도 차트',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF10253B),
                ),
              ),
              const SizedBox(height: 8),
              ...state.rankings.map((r) {
                final ratio = totalPartyKm > 0
                    ? (r.distanceKm / totalPartyKm)
                    : 0.0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${r.nickname}${r.isMe ? " (나)" : ""}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${r.distanceKm.toStringAsFixed(2)}km (${(ratio * 100).toStringAsFixed(0)}%)',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 8,
                          backgroundColor: const Color(0xFFE6ECF2),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            r.isMe
                                ? const Color(0xFF2B79B9)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  ref.read(raidProvider.notifier).exitRaidBattle();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0E243B),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('대기실로 돌아가기'),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 사선 해칭 패턴이 들어간 보스 HP 바
class _HatchedHpBar extends StatelessWidget {
  final double ratio;

  const _HatchedHpBar({required this.ratio});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 18,
      decoration: BoxDecoration(
        color: const Color(0xFF20374F),
        borderRadius: BorderRadius.circular(9),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: CustomPaint(
          painter: _HatchedHpPainter(ratio: ratio.clamp(0.0, 1.0)),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _HatchedHpPainter extends CustomPainter {
  final double ratio;

  const _HatchedHpPainter({required this.ratio});

  @override
  void paint(Canvas canvas, Size size) {
    if (ratio <= 0) return;

    final fillWidth = size.width * ratio;
    final fillRect = Rect.fromLTWH(0, 0, fillWidth, size.height);

    canvas.save();
    canvas.clipRect(fillRect);

    final basePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFE05A36), Color(0xFFF07842)],
      ).createShader(fillRect);
    canvas.drawRect(fillRect, basePaint);

    final stripePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.24)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;

    const step = 10.0;
    for (double x = -size.height; x < fillWidth + size.height; x += step) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripePaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HatchedHpPainter oldDelegate) {
    return oldDelegate.ratio != ratio;
  }
}

/// 블루 프로그레스 바 (팀 누적 거리 / 현재 랩 거리 / 기여도)
class _BlueProgressBar extends StatelessWidget {
  final double ratio;
  final double height;

  const _BlueProgressBar({required this.ratio, this.height = 10});

  @override
  Widget build(BuildContext context) {
    final clamped = ratio.clamp(0.0, 1.0);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE6ECF2),
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: clamped,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: const Color(0xFF2B79B9),
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
        ),
      ),
    );
  }
}

/// 참여자 4열 그리드 + 플레이어 이름 + 거리 + 준비 완료 배지
class _ParticipantsGridSection extends StatelessWidget {
  final List<RaidParticipantRank> rankings;

  const _ParticipantsGridSection({required this.rankings});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: rankings.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 12,
        crossAxisSpacing: 8,
        childAspectRatio: 0.64,
      ),
      itemBuilder: (context, idx) {
        final r = rankings[idx];
        final isFemaleStyle = idx % 2 == 0;
        final playerLabel = r.isMe ? '${r.nickname} (나)' : r.nickname;

        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFDCE7F2),
                    border: Border.all(
                      color: r.isMe
                          ? const Color(0xFF2B79B9)
                          : const Color(0xFFC5D5E6),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    isFemaleStyle ? Icons.face_3_rounded : Icons.face_rounded,
                    size: 32,
                    color: isFemaleStyle
                        ? const Color(0xFF334E68)
                        : const Color(0xFF243B53),
                  ),
                ),
                Positioned(
                  right: -1,
                  bottom: 0,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4CAF50),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              playerLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: r.isMe ? FontWeight.w800 : FontWeight.w700,
                color: r.isMe
                    ? const Color(0xFF2B79B9)
                    : const Color(0xFF10253B),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${r.distanceKm.toStringAsFixed(1)} km',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFD9F2DF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                '준비 완료',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2D8A4E),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 하단 내비게이션 바 (홈 / 레이드 / 설정 — '노드' 탭 제거 및 레이드 아이콘 교체 완료)
class _RaidBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _RaidBottomNavBar({required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const items = [
      (icon: Icons.home_rounded, label: '홈'),
      (icon: Icons.local_fire_department_rounded, label: '레이드'),
      (icon: Icons.settings_rounded, label: '설정'),
    ];

    final safeIndex = currentIndex.clamp(0, items.length - 1);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE6ECF2))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: List.generate(items.length, (i) {
              final selected = i == safeIndex;
              final color = selected
                  ? const Color(0xFF2B79B9)
                  : const Color(0xFF6B7B8C);
              return Expanded(
                child: InkWell(
                  onTap: () => onTap(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(items[i].icon, size: 22, color: color),
                      const SizedBox(height: 3),
                      Text(
                        items[i].label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

String _formatComma(int value) {
  final s = value.toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) {
      buf.write(',');
    }
    buf.write(s[i]);
  }
  return buf.toString();
}
