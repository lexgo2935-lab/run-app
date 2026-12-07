import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/providers/auth_provider.dart';
import '../../main_shell/home_welcome_screen.dart';
import '../models/mypage_summary.dart';
import '../providers/mypage_provider.dart';
import '../widgets/gear_management_sheet.dart';

class MyPageScreen extends ConsumerWidget {
  const MyPageScreen({super.key});

  Future<void> _pickImage(WidgetRef ref) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked != null) {
      await ref.read(mypageProvider.notifier).updateProfileImage(picked.path);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncSummary = ref.watch(mypageProvider);
    final authUser = ref.watch(authProvider).user;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '홈으로 돌아가기',
          onPressed: () => context.go('/home'),
        ),
        title: const Text(
          '마이페이지',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        actions: [
          if (authUser?.isAdmin == true)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: Chip(
                label: Text(
                  'ADMIN',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
                backgroundColor: Color(0xFFE6EE9C),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: '로그아웃',
            onPressed: () async {
              ref.read(hasShownInitialAttendanceProvider.notifier).state =
                  false;
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.small(
        onPressed: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.white,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (_) => const GearManagementSheet(),
          );
        },
        backgroundColor: const Color(0xFFD6D6D6),
        foregroundColor: Colors.black87,
        shape: const CircleBorder(),
        child: const Icon(Icons.inventory_2_outlined, size: 20),
      ),
      body: asyncSummary.when(
        loading: () => const _MyPageSkeleton(),
        error: (_, _) => Center(
          child: ElevatedButton(
            onPressed: () => ref.read(mypageProvider.notifier).load(),
            child: const Text('다시 시도'),
          ),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.read(mypageProvider.notifier).load(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              _buildWireframeHeader(ref, data),
              const SizedBox(height: 16),
              const Text(
                'Total Distance',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${data.totalDistanceKm.toStringAsFixed(3)}km',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 12),
              _buildCompactAttendanceRow(ref, data),
              const Divider(height: 28),
              const Text(
                '개인 러닝 기록',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              _metricLine(
                '평균 거리',
                '${data.soloDistanceKm.toStringAsFixed(2)} km',
              ),
              _metricLine('평균 페이스', data.avgPace),
              const SizedBox(height: 10),
              if (data.recentRuns.isNotEmpty) ...[
                _metricLine('최근 기록', data.recentRuns.first.date),
                _metricLine(
                  '거리',
                  '${data.recentRuns.first.distanceKm.toStringAsFixed(2)} km',
                ),
                _metricLine('페이스', data.recentRuns.first.avgPace),
              ],
              const SizedBox(height: 14),
              ...data.recentRuns.map((run) => _buildGrayRunCard(context, run)),
              const Divider(height: 28),
              const Text(
                '레이드 러닝 기록',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              _metricLine('총 참여 횟수', '${data.totalRaidCount} 회'),
              _metricLine(
                '평균 레이드 거리',
                '${data.raidDistanceKm.toStringAsFixed(2)} km',
              ),
              _metricLine('레이드 평균 페이스', data.avgPace),
              const SizedBox(height: 10),
              _metricLine('최근 레이드 거리', '6.40 km'),
              _metricLine('최근 레이드 페이스', "5'12\""),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWireframeHeader(WidgetRef ref, MyPageSummary data) {
    ImageProvider? avatarImg;
    if (data.profileImageUrl != null) {
      avatarImg = data.profileImageUrl!.startsWith('http')
          ? NetworkImage(data.profileImageUrl!)
          : FileImage(File(data.profileImageUrl!)) as ImageProvider;
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFD67272),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: () => _pickImage(ref),
            child: Stack(
              alignment: Alignment.bottomRight,
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: const Color(0xFFD9D9D9),
                  backgroundImage: avatarImg,
                  child: avatarImg == null
                      ? const Icon(
                          Icons.person,
                          size: 42,
                          color: Colors.black54,
                        )
                      : null,
                ),
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.camera_alt,
                    size: 14,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            data.nickname,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'TIER · ${data.tier}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactAttendanceRow(WidgetRef ref, MyPageSummary data) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_fire_department,
                color: Color(0xFFD67272),
                size: 20,
              ),
              const SizedBox(width: 6),
              Text(
                '연속 출석 ${data.attendanceStreak}일째',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(
            height: 30,
            child: FilledButton(
              onPressed: data.isCheckedInToday
                  ? null
                  : () => ref.read(mypageProvider.notifier).checkIn(),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD67272),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              child: Text(data.isCheckedInToday ? '출석 완료' : '출석 체크'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: Colors.black54),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildGrayRunCard(BuildContext context, RunRecordItem run) {
    return GestureDetector(
      onTap: () => context.push('/mypage/run-detail', extra: run),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFD9D9D9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${run.distanceKm.toStringAsFixed(2)} km · ${run.avgPace}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  run.date,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
            const Icon(Icons.chevron_right, color: Colors.black54),
          ],
        ),
      ),
    );
  }
}

class _MyPageSkeleton extends StatelessWidget {
  const _MyPageSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: List.generate(
        4,
        (index) => Container(
          height: index == 0 ? 150 : 80,
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFE5E5E5),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
