import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

class NotificationPanel extends StatefulWidget {
  final String instanceId;

  const NotificationPanel({super.key, required this.instanceId});

  @override
  State<NotificationPanel> createState() => _NotificationPanelState();
}

class _NotificationPanelState extends State<NotificationPanel> {
  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await apiClient.getMultiNotifications(widget.instanceId);
      final list = (data['notifications'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      if (mounted) setState(() { _notifications = list; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      color: context.colors.scaffoldBg,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: context.colors.divider)),
            ),
            child: Row(
              children: [
                Icon(Icons.notifications_outlined, color: context.colors.accent, size: 20),
                const SizedBox(width: 8),
                Text(
                  l10n.notificationPanelTitle,
                  style: TextStyle(color: context.colors.textPrimary, fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const Spacer(),
                Text(
                  '${_notifications.length}',
                  style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _notifications.isEmpty
                    ? Center(
                        child: Text(
                          l10n.notificationPanelEmpty,
                          style: TextStyle(color: context.colors.textDisabled, fontSize: 13),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: _notifications.length,
                        separatorBuilder: (_, _) => Divider(color: context.colors.divider, height: 1),
                        itemBuilder: (context, i) {
                          final n = _notifications[i];
                          final wasUnread = n['read'] == false;
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.update,
                              color: wasUnread ? context.colors.accent : context.colors.textDisabled,
                              size: 20,
                            ),
                            title: Text(
                              n['title'] as String? ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.colors.textPrimary,
                                fontSize: 13,
                                fontWeight: wasUnread ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            subtitle: Text(
                              n['body'] as String? ?? '',
                              style: TextStyle(color: context.colors.textTertiary, fontSize: 11),
                            ),
                            trailing: _buildTimeAgo(n['created_at'] as String?),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget? _buildTimeAgo(String? iso) {
    if (iso == null) return null;
    final dt = DateTime.tryParse(iso);
    if (dt == null) return null;
    final diff = DateTime.now().toUtc().difference(dt);
    final l10n = AppLocalizations.of(context);
    String label;
    if (diff.inMinutes < 1) {
      label = l10n.notifJustNow;
    } else if (diff.inHours < 1) {
      label = l10n.notifMinutesAgo(diff.inMinutes.toString());
    } else if (diff.inDays < 1) {
      label = l10n.notifHoursAgo(diff.inHours.toString());
    } else {
      label = l10n.notifDaysAgo(diff.inDays.toString());
    }
    return Text(label, style: TextStyle(color: context.colors.textDisabled, fontSize: 10));
  }
}
