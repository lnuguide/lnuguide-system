import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/communication_demo_data.dart';
import '../../../demo/student_dashboard_data.dart';
import '../../../shared/widgets/announcement_link_button.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';

class StudentAnnouncementsPage extends StatelessWidget {
  const StudentAnnouncementsPage({super.key});

  void _showDetails(BuildContext context, DemoAnnouncementItem announcement) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(announcement.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text(announcement.category)),
                  Chip(label: Text(announcement.audience)),
                ],
              ),
              const SizedBox(height: 8),
              Text(announcement.body),
              const SizedBox(height: 16),
              Text(
                '${announcement.date} · ${announcement.audience}',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: context.palette.muted),
              ),
              if (announcement.linkUrl.isNotEmpty) ...[
                const SizedBox(height: 12),
                AnnouncementLinkButton(url: announcement.linkUrl),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LnuShellScope.hidesAppBar(context)
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: 'Back to dashboard',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Symbols.arrow_back_rounded),
              ),
              title: const Text('Announcements'),
              actions: const [
                Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Center(child: _DemoBadge()),
                ),
              ],
            ),
      body: LnuPageLayout(
        maxWidth: 900,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (MediaQuery.sizeOf(context).width >= 700) ...[
              const LnuSectionHeader(title: 'Guidance announcements'),
              const SizedBox(height: 16),
            ],
            ValueListenableBuilder<List<DemoAnnouncementItem>>(
              valueListenable: AnnouncementStore.notifier,
              builder: (context, _, _) => Column(
                children: [
                  for (final announcement in AnnouncementStore.publishedFor(
                    StudentDashboardDemoData.profile.yearLevel,
                  )) ...[
                    _AnnouncementCard(
                      announcement: announcement,
                      onTap: () => _showDetails(context, announcement),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
            const _DemoNotice(),
          ],
        ),
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({required this.announcement, required this.onTap});

  final DemoAnnouncementItem announcement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LnuCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.campaign_rounded, color: context.palette.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    announcement.title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(
                  Symbols.chevron_right_rounded,
                  color: context.palette.muted,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              announcement.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: context.palette.muted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Tag(label: announcement.category),
                _Tag(label: announcement.audience),
                Text(
                  announcement.date,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: context.palette.muted),
                ),
                if (announcement.linkUrl.isNotEmpty)
                  Icon(
                    Symbols.link_rounded,
                    size: 16,
                    color: context.palette.muted,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: context.palette.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: context.palette.primary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _DemoBadge extends StatelessWidget {
  const _DemoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'DEMO DATA',
        style: TextStyle(
          color: AppColors.darkMaroon,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    return const _NoticeBox(
      message: 'Demo Mode: announcements shown here are demo content, not official university notices.',
    );
  }
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E6),
        border: Border.all(color: const Color(0xFFE9D5A1)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Symbols.info_rounded,
            color: AppColors.darkMaroon,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.darkText),
            ),
          ),
        ],
      ),
    );
  }
}
