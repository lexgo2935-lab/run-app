import 'package:flutter/material.dart';
import '../models/mypage_summary.dart';

class RunDetailScreen extends StatelessWidget {
  final RunRecordItem run;
  const RunDetailScreen({super.key, required this.run});

  String _formatDuration(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m분 $s초';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('러닝 상세 기록')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Chip(
                      label: Text(run.mode == 'TIER' ? '티어 상승용 러닝' : '개인 프리 러닝'),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${run.distanceKm.toStringAsFixed(2)} km',
                      style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900),
                    ),
                    Text(run.date, style: const TextStyle(color: Colors.grey)),
                    const Divider(height: 32),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            const Text('평균 페이스', style: TextStyle(color: Colors.grey)),
                            const SizedBox(height: 4),
                            Text(run.avgPace,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        Column(
                          children: [
                            const Text('소요 시간', style: TextStyle(color: Colors.grey)),
                            const SizedBox(height: 4),
                            Text(_formatDuration(run.durationSeconds),
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ],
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
}