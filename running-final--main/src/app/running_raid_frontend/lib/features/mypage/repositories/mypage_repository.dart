import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import '../models/mypage_summary.dart';

final mypageRepositoryProvider = Provider<MyPageRepository>((ref) {
  return MyPageRepository(ref.watch(dioProvider));
});

class MyPageRepository {
  final Dio _dio;
  MyPageRepository(this._dio);

  Future<MyPageSummary> fetchSummary(String fallbackNickname) async {
    try {
      final res = await _dio.get(ApiConstants.mypageSummary);
      return MyPageSummary.fromJson(res.data as Map<String, dynamic>);
    } on DioException {
      // 서버 연결 전 UI 확인용 Mock 데이터
      await Future.delayed(const Duration(milliseconds: 500));
      return MyPageSummary(
        nickname: fallbackNickname,
        soloDistanceKm: 42.5,
        raidDistanceKm: 31.2,
        attendanceStreak: 5,
        isCheckedInToday: false,
        totalRaidCount: 8,
        tier: 'SILVER II',
        avgPace: "5'24\"",
        recentRuns: const [
          RunRecordItem(
            runId: 101,
            date: '2026-11-23 20:15',
            distanceKm: 5.2,
            avgPace: "5'18\"",
            durationSeconds: 1650,
            mode: 'TIER',
          ),
          RunRecordItem(
            runId: 100,
            date: '2026-11-21 07:40',
            distanceKm: 3.5,
            avgPace: "5'32\"",
            durationSeconds: 1160,
            mode: 'FREE',
          ),
        ],
      );
    }
  }

  Future<void> checkInAttendance() async {
    try {
      await _dio.post(ApiConstants.attendance);
    } on DioException {
      await Future.delayed(const Duration(milliseconds: 200));
    }
  }

  Future<String?> uploadProfileImage(String filePath) async {
    try {
      final formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(filePath),
      });
      final res = await _dio.post(ApiConstants.profileImage, data: formData);
      return res.data['profileImageUrl'] as String?;
    } on DioException {
      return filePath; // Mock 환경에서는 로컬 경로 반환
    }
  }
}