part of 'ugc_creation_screen.dart';

// ─────────────────────────────────────────────────────────────────────────
// UGC 화면 공통 입력 위젯 헬퍼
//
// 화면 상태에 의존하지 않는 재사용 입력 위젯들. BuildContext 만 받으며,
// 저장 트리거가 필요한 _buildInlineField 는 onSchedule 콜백으로 위임받는다.
// ugc_creation_screen.dart 에서 분리(part).
// ─────────────────────────────────────────────────────────────────────────
Widget _buildSectionHeader(BuildContext context, String title, String count, VoidCallback? onAdd) {
  return Row(
    children: [
      Text(
        title,
        style: const TextStyle(
          color: Colors.grey,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
      const Spacer(),
      Text(
        count,
        style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
      ),
      if (onAdd != null)
        IconButton(
          icon: Icon(
            Icons.add_circle_outline,
            color: context.colors.accent,
            size: 20,
          ),
          onPressed: onAdd,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
    ],
  );
}

Widget _buildInlineField(BuildContext context, {
  required String label,
  required String hint,
  required String initialValue,
  required ValueChanged<String> onChanged,
  VoidCallback? onDelete,
  required VoidCallback onSchedule,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      SizedBox(
        width: onDelete != null ? 68 : 80,
        child: Text(
          label,
          style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
        ),
      ),
      Expanded(
        child: TextFormField(
          initialValue: initialValue,
          style: TextStyle(color: context.colors.textPrimary, fontSize: 13),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: context.colors.border, fontSize: 12),
            filled: true,
            fillColor: context.colors.inputBg,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
          onChanged: (value) {
            onChanged(value);
            onSchedule();
          },
        ),
      ),
      if (onDelete != null)
        GestureDetector(
          onTap: onDelete,
          child: Padding(
            padding: EdgeInsets.only(left: 6),
            child: Icon(Icons.close, color: context.colors.border, size: 16),
          ),
        ),
    ],
  );
}

Widget _buildCounter(BuildContext context, int current, int minimum) {
  if (current >= minimum) return const SizedBox.shrink();
  return Align(
    alignment: Alignment.centerRight,
    child: Text(
      AppLocalizations.of(context).charCountMinimum(minimum.toString()),
      style: TextStyle(
        color: context.colors.error,
        fontSize: 11,
      ),
    ),
  );
}

Widget _buildTextField(BuildContext context, {
  String? label,
  required String hint,
  required TextEditingController controller,
  int maxLines = 1,
  int? maxLength,
  Widget? counter,
  ValueChanged<String>? onChanged,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (label != null) ...[
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
        const SizedBox(height: 8),
      ],
      TextField(
        controller: controller,
        maxLines: maxLines,
        maxLength: maxLength,
        onChanged: onChanged,
        style: TextStyle(color: context.colors.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: context.colors.border, fontSize: 13),
          filled: true,
          fillColor: context.colors.dialogBg,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      if (counter != null) ...[const SizedBox(height: 4), counter],
    ],
  );
}

class _MediaPickerDialog extends StatefulWidget {
  final List<Map<String, dynamic>> images;
  final String contentId;
  final String characterId;
  const _MediaPickerDialog({
    required this.images,
    required this.contentId,
    required this.characterId,
  });

  @override
  State<_MediaPickerDialog> createState() => _MediaPickerDialogState();
}

class _MediaPickerDialogState extends State<_MediaPickerDialog> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final images = widget.images.where((item) {
      if (_showAll) return true;
      return (item['content_id'] as String? ?? '') == widget.contentId &&
          (item['character_id'] as String? ?? '') == widget.characterId;
    }).toList();
    return Dialog(
      backgroundColor: context.colors.cardBg,
      insetPadding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    AppLocalizations.of(context).ugcMediaPickerTitle,
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  AppLocalizations.of(context).ugcIncludeAllMedia,
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                Checkbox(
                  value: _showAll,
                  onChanged: (v) => setState(() => _showAll = v ?? false),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.5,
            ),
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 0.75,
              ),
              itemCount: images.length + 1,
              itemBuilder: (ctx, idx) {
                if (idx == 0) {
                  return GestureDetector(
                    onTap: () => Navigator.pop(ctx, {'clear': true}),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: context.colors.border),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.block, color: context.colors.textTertiary),
                          const SizedBox(height: 4),
                          Text(
                            AppLocalizations.of(context).none,
                            style: TextStyle(
                              color: context.colors.textTertiary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final item = images[idx - 1];
                final url = item['url'] as String? ?? '';
                return GestureDetector(
                  onTap: () => Navigator.pop(ctx, item),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: CachedNetworkImage(
                      imageUrl: url,
                      cacheKey: item['id'] as String?,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(
                        color: context.colors.scaffoldBg.withValues(
                          alpha: 0.26,
                        ),
                        child: Icon(
                          Icons.broken_image,
                          color: context.colors.border,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppLocalizations.of(context).cancel,
                style: TextStyle(color: context.colors.textTertiary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingIndexButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _FloatingIndexButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: context.colors.cardBg.withValues(alpha: 0.9),
            shape: BoxShape.circle,
            border: Border.all(
              color: context.colors.border.withValues(alpha: 0.3),
            ),
          ),
          child: Icon(icon, size: 18, color: context.colors.textSecondary),
        ),
      ),
    );
  }
}
