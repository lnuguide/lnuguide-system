import 'package:flutter/material.dart';

import '../../../core/live/community_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../demo/communication_demo_data.dart';
import '../../../demo/student_dashboard_data.dart';
import '../../../shared/utils/external_link.dart';
import '../../../shared/widgets/announcement_link_button.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import '../../guidance/presentation/guidance_page_banner.dart';

class GuidanceAnnouncementsPage extends StatefulWidget {
  const GuidanceAnnouncementsPage({super.key});

  @override
  State<GuidanceAnnouncementsPage> createState() =>
      _GuidanceAnnouncementsPageState();
}

class _GuidanceAnnouncementsPageState extends State<GuidanceAnnouncementsPage> {
  final _search = TextEditingController();
  String _status = 'All';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openEditor({DemoAnnouncementItem? announcement}) async {
    final result = await showDialog<_AnnouncementEditorResult>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 760,
          height: MediaQuery.sizeOf(context).height * .85,
          child: _AnnouncementEditorPage(announcement: announcement),
        ),
      ),
    );
    if (result == null || !mounted) return;

    if (LiveSession.isLive) {
      try {
        await AnnouncementRepository.instance.save(
          result.item,
          authorEmail: LiveSession.user!.email,
        );
      } on CommunityException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
        return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.item.isPublished
                ? 'Announcement published to students.'
                : 'Draft saved.',
          ),
        ),
      );
      return;
    }

    AnnouncementStore.upsert(result.item);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.item.isPublished
              ? 'Announcement published. Visible to students in this demo session only.'
              : 'Draft saved for this demo session.',
        ),
      ),
    );
  }

  Future<void> _archive(DemoAnnouncementItem announcement) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archive announcement?'),
        content: const Text(
          'This hides the announcement from students. You can edit and publish it again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    final item = announcement.copyWith(archived: true, isPublished: false);
    if (!LiveSession.isLive) {
      AnnouncementStore.upsert(item);
      return;
    }
    try {
      await AnnouncementRepository.instance.archive(announcement.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Announcement archived.')));
      }
    } on CommunityException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _delete(DemoAnnouncementItem announcement) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete announcement?'),
        content: Text('"${announcement.title}" will be removed for everyone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await AnnouncementRepository.instance.delete(announcement.id);
    } on CommunityException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _showDetails(DemoAnnouncementItem announcement) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(announcement.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(announcement.body),
              const SizedBox(height: 16),
              Text(
                '${announcement.date} · ${announcement.audience} · ${announcement.category}',
                style: Theme.of(context).textTheme.labelMedium,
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
    final web = LnuShellScope.hidesAppBar(context);
    return Scaffold(
      appBar: web
          ? null
          : AppBar(
              toolbarHeight:
                  96 * (MediaQuery.textScalerOf(context).scale(16) / 16),
              leading: IconButton(
                tooltip: 'Back to dashboard',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
              ),
              title: const Text(
                'Announcements',
                style: TextStyle(fontSize: 16),
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
              actions: [
                if (!LiveSession.isLive)
                  const Padding(
                    padding: EdgeInsets.only(right: 16),
                    child: Center(child: _DemoBadge()),
                  ),
              ],
            ),
      body: LnuPageLayout(
        maxWidth: 1400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (web) ...[
              const GuidancePageBanner(
                title: 'Announcements',
                icon: Icons.campaign_outlined,
              ),
              const SizedBox(height: 20),
            ],
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: MediaQuery.sizeOf(context).width < 380
                      ? double.infinity
                      : 340,
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Search announcements',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: [
                      for (final status in [
                        'All',
                        'Published',
                        'Draft',
                        'Archived',
                      ])
                        DropdownMenuItem(value: status, child: Text(status)),
                    ],
                    onChanged: (value) =>
                        setState(() => _status = value ?? 'All'),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add),
                  label: const Text('Create announcement'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: Listenable.merge([
                AnnouncementStore.notifier,
                LiveSession.announcementsReady,
                LiveSession.feedError,
              ]),
              builder: (context, _) {
                final announcements = AnnouncementStore.notifier.value;
                final query = _search.text.trim().toLowerCase();
                final filtered = announcements.where((item) {
                  final status = item.archived
                      ? 'Archived'
                      : item.isPublished
                      ? 'Published'
                      : 'Draft';
                  return (_status == 'All' || _status == status) &&
                      [
                        item.title,
                        item.body,
                        item.author,
                        item.audience,
                        item.category,
                      ].any((value) => value.toLowerCase().contains(query));
                }).toList();
                return Column(
                  children: [
                    for (final announcement in filtered) ...[
                      _GuidanceAnnouncementCard(
                        announcement: announcement,
                        onOpen: () => _showDetails(announcement),
                        onEdit: () => _openEditor(announcement: announcement),
                        onArchive: announcement.archived
                            ? null
                            : () => _archive(announcement),
                        onDelete: LiveSession.isLive
                            ? () => _delete(announcement)
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (LiveSession.isLive &&
                        !LiveSession.announcementsReady.value &&
                        announcements.isEmpty)
                      LnuCard(
                        child: Text(
                          LiveSession.feedError.value ??
                              'Loading announcements…',
                        ),
                      )
                    else if (filtered.isEmpty)
                      LnuCard(
                        child: Text(
                          announcements.isEmpty
                              ? 'No announcements yet. Create the first one.'
                              : 'No announcements match your filters.',
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AnnouncementEditorResult {
  const _AnnouncementEditorResult({required this.item});

  final DemoAnnouncementItem item;
}

class _AnnouncementEditorPage extends StatefulWidget {
  const _AnnouncementEditorPage({this.announcement});

  final DemoAnnouncementItem? announcement;

  @override
  State<_AnnouncementEditorPage> createState() =>
      _AnnouncementEditorPageState();
}

class _AnnouncementEditorPageState extends State<_AnnouncementEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;
  late final TextEditingController _linkController;
  late String _audience;
  late String _category;

  static final _audiences = [
    'All students',
    ...DemoStudentProfile.yearLevels,
    'Guidance personnel',
  ];

  static const _categories = [
    'General',
    'Wellbeing',
    'Student resources',
    'Event',
  ];

  @override
  void initState() {
    super.initState();
    final announcement = widget.announcement;
    _titleController = TextEditingController(text: announcement?.title ?? '');
    _bodyController = TextEditingController(text: announcement?.body ?? '');
    _linkController = TextEditingController(text: announcement?.linkUrl ?? '');
    _audience = announcement?.audience ?? _audiences.first;
    _category = announcement?.category ?? _categories.first;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _finish({required bool markPublished}) async {
    if (!_formKey.currentState!.validate()) return;

    if (markPublished) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Publish announcement?'),
          content: Text(
            LiveSession.isLive
                ? 'Students in the selected audience will see this announcement right away.'
                : 'Students in the selected audience will see this announcement in this demo session. Nothing is sent or stored outside the app.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep editing'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Publish'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }

    final previous = widget.announcement;
    final item = DemoAnnouncementItem(
      id: previous?.id ?? 'draft-${DateTime.now().microsecondsSinceEpoch}',
      title: _titleController.text.trim(),
      body: _bodyController.text.trim(),
      date: previous?.date ?? _today(),
      audience: _audience,
      category: _category,
      isPublished: markPublished,
      linkUrl: parseWebLink(_linkController.text)?.toString() ?? '',
      createdAt: previous?.createdAt,
      author: previous?.author ?? '',
      publishedAt: markPublished && previous?.isPublished == true
          ? previous?.publishedAt
          : null,
    );
    Navigator.of(context).pop(_AnnouncementEditorResult(item: item));
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.announcement != null;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to announcements',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(isEditing ? 'Edit announcement' : 'Create announcement'),
      ),
      body: LnuPageLayout(
        maxWidth: 760,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LnuCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      maxLength: 100,
                      decoration: const InputDecoration(
                        labelText: 'Announcement title',
                        hintText: 'Enter a clear title',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter an announcement title.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _bodyController,
                      minLines: 5,
                      maxLines: 10,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        labelText: 'Announcement details',
                        hintText: 'Write the announcement content',
                        alignLabelWithHint: true,
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter announcement details.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _linkController,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Link (optional)',
                        hintText: 'https://example.com/form',
                        prefixIcon: Icon(Icons.link),
                      ),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.isEmpty) return null;
                        return parseWebLink(text) == null
                            ? 'Enter a valid web link (http or https).'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _audience,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Audience'),
                      items: [
                        for (final audience in _audiences)
                          DropdownMenuItem(
                            value: audience,
                            child: Text(audience),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _audience = value);
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        for (final category in _categories)
                          DropdownMenuItem(
                            value: category,
                            child: Text(category),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _category = value);
                      },
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => _finish(markPublished: false),
                          child: const Text('Save draft'),
                        ),
                        FilledButton.icon(
                          onPressed: () => _finish(markPublished: true),
                          icon: const Icon(Icons.send_outlined),
                          label: const Text('Publish'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuidanceAnnouncementCard extends StatelessWidget {
  const _GuidanceAnnouncementCard({
    required this.announcement,
    required this.onOpen,
    required this.onEdit,
    this.onArchive,
    this.onDelete,
  });

  final DemoAnnouncementItem announcement;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback? onArchive;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final metadataStyle = theme.textTheme.bodySmall?.copyWith(
      color: palette.muted,
    );
    Widget metadata(IconData icon, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: palette.muted),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: metadataStyle)),
      ],
    );
    final actions = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TextButton.icon(
          onPressed: onOpen,
          style: TextButton.styleFrom(
            backgroundColor: palette.primary.withValues(alpha: .08),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('View'),
        ),
        if (announcement.linkUrl.isNotEmpty)
          Icon(Icons.link, color: palette.muted),
        IconButton(
          tooltip: 'Edit announcement',
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
        ),
        if (onArchive != null)
          IconButton(
            tooltip: 'Archive announcement',
            onPressed: onArchive,
            icon: const Icon(Icons.archive_outlined),
          ),
        if (onDelete != null)
          IconButton(
            tooltip: 'Delete announcement',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
          ),
      ],
    );
    return LnuCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.campaign_outlined, color: palette.primary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 600;
                    final content = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          announcement.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 14,
                          runSpacing: 4,
                          children: [
                            metadata(
                              Icons.calendar_today_outlined,
                              announcement.isPublished
                                  ? (announcement.publishedAt == null
                                        ? 'Publish date unavailable'
                                        : 'Published ${formatShortDate(announcement.publishedAt!)}')
                                  : 'Created ${announcement.date}',
                            ),
                            metadata(
                              Icons.groups_outlined,
                              announcement.audience,
                            ),
                            metadata(
                              Icons.label_outline,
                              announcement.category,
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Text(announcement.body),
                        const SizedBox(height: 6),
                        Text(
                          'Author: ${announcement.author.isEmpty ? 'Guidance Office' : announcement.author}',
                          style: metadataStyle,
                        ),
                        const SizedBox(height: 7),
                        _StatusTag(
                          label: announcement.archived
                              ? 'Archived'
                              : announcement.isPublished
                              ? 'Published'
                              : 'Draft',
                          published:
                              announcement.isPublished &&
                              !announcement.archived,
                        ),
                      ],
                    );
                    if (!wide) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [content, const SizedBox(height: 8), actions],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: content),
                        const SizedBox(width: 16),
                        actions,
                      ],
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

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.label, required this.published});

  final String label;
  final bool published;

  @override
  Widget build(BuildContext context) {
    final color = published ? AppColors.success : context.palette.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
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
        'DEMO MODE',
        style: TextStyle(
          color: AppColors.darkMaroon,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}

String _today() {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final now = DateTime.now();
  return '${months[now.month - 1]} ${now.day}, ${now.year}';
}
