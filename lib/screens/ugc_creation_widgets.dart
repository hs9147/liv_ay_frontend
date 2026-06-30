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
      '$minimum${AppLocalizations.of(context).ugcExtractProgressCharUnit} 이상',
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
