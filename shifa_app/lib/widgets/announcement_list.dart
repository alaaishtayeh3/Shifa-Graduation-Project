import 'package:flutter/material.dart';

import '../models/json_helpers.dart';
import '../models/platform_models.dart';
import '../services/platform_api.dart';
import '../theme_tokens.dart';
import 'common_widgets.dart';

/// The platform's announcements for the signed-in account. Takes no room when
/// there are none, and stays quiet if they cannot be loaded: they are extra to
/// the page they sit on.
class AnnouncementList extends StatefulWidget {
  const AnnouncementList({super.key});

  @override
  State<AnnouncementList> createState() => _AnnouncementListState();
}

class _AnnouncementListState extends State<AnnouncementList> {
  late final Future<List<Announcement>> _announcements = PlatformApi
      .announcements()
      .then((list) => list, onError: (_) => <Announcement>[]);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Announcement>>(
    future: _announcements,
    builder: (context, snapshot) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in snapshot.data ?? const <Announcement>[])
          SectionCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.campaign_outlined, color: ShifaColors.primary),
                const SizedBox(width: ShifaSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: ShifaSpacing.xxs),
                      Text(item.body, style: const TextStyle(height: 1.5)),
                      Text(
                        formatDate(item.createdAt),
                        style: TextStyle(
                          color: ShifaColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
