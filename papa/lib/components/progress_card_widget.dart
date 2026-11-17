import 'package:flutter/material.dart';
import 'container_dot.dart';

class ProgressCardWidget extends StatelessWidget {
  final String title;
  final String progressPercentage;
  final double progressValue;
  final String completedText;
  final String inProgressText;

  const ProgressCardWidget({
    super.key,
    required this.title,
    required this.progressPercentage,
    required this.progressValue,
    required this.completedText,
    required this.inProgressText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),
              Text(
                progressPercentage,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0052FF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progressValue,
              backgroundColor: const Color(0xFFE5EEFF),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF0052FF)),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const ContainerDot(color: Color(0xFF00C853), size: 8),
              const SizedBox(width: 6),
              Text(
                completedText,
                style: const TextStyle(fontSize: 12, color: Color(0xFF4B5563)),
              ),
              const SizedBox(width: 16),
              const ContainerDot(color: Color(0xFFFF5722), size: 8),
              const SizedBox(width: 6),
              Text(
                inProgressText,
                style: const TextStyle(fontSize: 12, color: Color(0xFF4B5563)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}