import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class RecentActivityData {
  const RecentActivityData({required this.title});

  final String title;
}

class RecentActivityCard extends StatelessWidget {
  const RecentActivityCard({super.key, required this.data});

  final RecentActivityData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: Container(
                color: AppTheme.divider,
                child: const Center(
                  child: Icon(
                    Icons.image_outlined,
                    color: Colors.white24,
                    size: 32,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              data.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

