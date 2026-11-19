import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              Text(
                progressPercentage,
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0047FF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progressValue,
              backgroundColor: const Color(0xFFEEF3FF),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFF0047FF),
              ),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const ContainerDot(color: Color(0xFF16A34A), size: 10),
              const SizedBox(width: 7),
              Text(
                completedText,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF475569),
                ),
              ),
              const SizedBox(width: 24),
              const ContainerDot(color: Color(0xFFFF4D00), size: 10),
              const SizedBox(width: 7),
              Text(
                inProgressText,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF475569),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
