class RunRecordItem {
  final int runId;
  final String date;
  final double distanceKm;
  final String avgPace;
  final int durationSeconds;
  final String mode; // 'FREE' or 'TIER'

  const RunRecordItem({
    required this.runId,
    required this.date,
    required this.distanceKm,
    required this.avgPace,
    required this.durationSeconds,
    required this.mode,
  });

  factory RunRecordItem.fromJson(Map<String, dynamic> json) {
    return RunRecordItem(
      runId: json['runId'] as int,
      date: json['date'] as String,
      distanceKm: (json['distanceKm'] as num).toDouble(),
      avgPace: json['avgPace'] as String,
      durationSeconds: json['durationSeconds'] as int,
      mode: (json['mode'] as String?) ?? 'FREE',
    );
  }
}

class MyPageSummary {
  final String nickname;
  final String? profileImageUrl;
  final double soloDistanceKm;
  final double raidDistanceKm;
  final int attendanceStreak;
  final bool isCheckedInToday;
  final int totalRaidCount;
  final String tier;
  final String avgPace;
  final List<RunRecordItem> recentRuns;

  const MyPageSummary({
    required this.nickname,
    this.profileImageUrl,
    required this.soloDistanceKm,
    required this.raidDistanceKm,
    required this.attendanceStreak,
    required this.isCheckedInToday,
    required this.totalRaidCount,
    required this.tier,
    required this.avgPace,
    required this.recentRuns,
  });

  double get totalDistanceKm => soloDistanceKm + raidDistanceKm;

  MyPageSummary copyWith({
    String? profileImageUrl,
    int? attendanceStreak,
    bool? isCheckedInToday,
  }) {
    return MyPageSummary(
      nickname: nickname,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      soloDistanceKm: soloDistanceKm,
      raidDistanceKm: raidDistanceKm,
      attendanceStreak: attendanceStreak ?? this.attendanceStreak,
      isCheckedInToday: isCheckedInToday ?? this.isCheckedInToday,
      totalRaidCount: totalRaidCount,
      tier: tier,
      avgPace: avgPace,
      recentRuns: recentRuns,
    );
  }

  factory MyPageSummary.fromJson(Map<String, dynamic> json) {
    final runsRaw = (json['recentRuns'] as List<dynamic>?) ?? [];
    return MyPageSummary(
      nickname: json['nickname'] as String,
      profileImageUrl: json['profileImageUrl'] as String?,
      soloDistanceKm: (json['soloDistanceKm'] as num).toDouble(),
      raidDistanceKm: (json['raidDistanceKm'] as num).toDouble(),
      attendanceStreak: json['attendanceStreak'] as int,
      isCheckedInToday: json['isCheckedInToday'] as bool,
      totalRaidCount: json['totalRaidCount'] as int,
      tier: json['tier'] as String,
      avgPace: json['avgPace'] as String,
      recentRuns: runsRaw.map((e) => RunRecordItem.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }
}