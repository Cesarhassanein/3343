import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import 'friends_picker_sheet.dart';
import 'audience_selection_sheet.dart';

class CommentsPrivacySheet extends StatefulWidget {
  final ScrollController? scrollController;
  final bool initialAllowComments;
  final AudienceType initialWhoCanComment;
  final Set<String> initialCustomCommenters;
  final Set<String> initialExceptCommenters;
  final Function(
    bool allowComments,
    AudienceType whoCanComment,
    Set<String> customUsers,
    Set<String> exceptUsers,
  ) onSaved;

  const CommentsPrivacySheet({
    super.key,
    this.scrollController,
    required this.initialAllowComments,
    required this.initialWhoCanComment,
    required this.initialCustomCommenters,
    required this.initialExceptCommenters,
    required this.onSaved,
  });

  static void show(
    BuildContext context, {
    required bool initialAllowComments,
    required AudienceType initialWhoCanComment,
    required Set<String> initialCustomCommenters,
    required Set<String> initialExceptCommenters,
    required Function(
      bool allowComments,
      AudienceType whoCanComment,
      Set<String> customUsers,
      Set<String> exceptUsers,
    ) onSaved,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      enableDrag: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.40,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => CommentsPrivacySheet(
          scrollController: scrollController,
          initialAllowComments: initialAllowComments,
          initialWhoCanComment: initialWhoCanComment,
          initialCustomCommenters: initialCustomCommenters,
          initialExceptCommenters: initialExceptCommenters,
          onSaved: onSaved,
        ),
      ),
    );
  }

  @override
  State<CommentsPrivacySheet> createState() => _CommentsPrivacySheetState();
}

class _CommentsPrivacySheetState extends State<CommentsPrivacySheet> {
  late bool _allowComments;
  late AudienceType _whoCanComment;
  late Set<String> _customCommenters;
  late Set<String> _exceptCommenters;

  @override
  void initState() {
    super.initState();
    _allowComments = widget.initialAllowComments;
    _whoCanComment = widget.initialWhoCanComment;
    _customCommenters = Set.from(widget.initialCustomCommenters);
    _exceptCommenters = Set.from(widget.initialExceptCommenters);
  }

  void _openCustomPicker() {
    FriendsPickerSheet.show(
      context,
      title: "أشخاص محددون للتعليق",
      subtitle: "اختر من ترغب بالسماح لهم بالتعليق فقط",
      initialSelected: _customCommenters,
      onConfirmed: (selected) {
        setState(() {
          _customCommenters = selected;
          _whoCanComment = AudienceType.custom;
        });
      },
    );
  }

  void _openExceptPicker() {
    FriendsPickerSheet.show(
      context,
      title: "باستثناء أشخاص محددين من التعليق",
      subtitle: "اختر من ترغب بمنعهم من التعليق",
      initialSelected: _exceptCommenters,
      onConfirmed: (selected) {
        setState(() {
          _exceptCommenters = selected;
          _whoCanComment = AudienceType.except;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: WadiqColors.darkCharcoal,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: WadiqColors.surfaceBorder, width: 1.5),
        ),
      ),
      child: SingleChildScrollView(
        controller: widget.scrollController,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: WadiqColors.surfaceBorder,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "خصوصية التعليقات",
                style: WadiqTypography.titleLarge,
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: WadiqColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Main Switch: السماح بالتعليق
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: WadiqColors.cardSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
            ),
            child: Row(
              children: [
                const Icon(Icons.chat_bubble_outline_rounded, color: WadiqColors.primaryAmber, size: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("السماح بالتعليق", style: WadiqTypography.titleMedium.copyWith(fontSize: 15)),
                      const SizedBox(height: 2),
                      Text("تفعيل أو تعطيل إضافة التعليقات على هذا المنشور", style: WadiqTypography.caption),
                    ],
                  ),
                ),
                Switch(
                  value: _allowComments,
                  activeColor: WadiqColors.primaryAmber,
                  onChanged: (val) {
                    setState(() => _allowComments = val);
                  },
                ),
              ],
            ),
          ),

          // If comments are allowed, show sub-options
          if (_allowComments) ...[
            const SizedBox(height: 18),
            Text(
              "من يمكنه التعليق؟",
              style: WadiqTypography.titleMedium.copyWith(fontSize: 14, color: WadiqColors.primaryAmber),
            ),
            const SizedBox(height: 10),
            _buildCommentOption(
              type: AudienceType.public,
              icon: Icons.public_rounded,
              title: "1_ للجميع",
              subtitle: "أي شخص يمكنه ترك تعليق",
            ),
            _buildCommentOption(
              type: AudienceType.friends,
              icon: Icons.people_alt_rounded,
              title: "2_ الأصدقاء",
              subtitle: "المتابعون والأصدقاء فقط",
            ),
            _buildCommentOption(
              type: AudienceType.custom,
              icon: Icons.person_add_alt_1_rounded,
              title: "3_ أشخاص محددون",
              subtitle: _customCommenters.isEmpty
                  ? "حدد الأشخاص المسموح لهم بالتعليق فقط"
                  : "تم تحديد ${_customCommenters.length} من الأصدقاء",
              trailingAction: TextButton.icon(
                onPressed: _openCustomPicker,
                icon: const Icon(Icons.edit, size: 16, color: WadiqColors.primaryAmber),
                label: const Text("تعديل", style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 13)),
              ),
            ),
            _buildCommentOption(
              type: AudienceType.except,
              icon: Icons.person_remove_rounded,
              title: "4_ باستثناء",
              subtitle: _exceptCommenters.isEmpty
                  ? "استثناء أشخاص محددين ومنعهم من التعليق"
                  : "تم استثناء ${_exceptCommenters.length} من الأشخاص",
              trailingAction: TextButton.icon(
                onPressed: _openExceptPicker,
                icon: const Icon(Icons.edit, size: 16, color: WadiqColors.primaryAmber),
                label: const Text("تعديل", style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 13)),
              ),
            ),
          ],

          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                widget.onSaved(_allowComments, _whoCanComment, _customCommenters, _exceptCommenters);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: WadiqColors.primaryAmber,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                "حفظ الخيارات",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

  Widget _buildCommentOption({
    required AudienceType type,
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailingAction,
  }) {
    final isSelected = _whoCanComment == type;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () {
          setState(() => _whoCanComment = type);
          if (type == AudienceType.custom && _customCommenters.isEmpty) {
            _openCustomPicker();
          } else if (type == AudienceType.except && _exceptCommenters.isEmpty) {
            _openExceptPicker();
          }
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? WadiqColors.elevatedSurface : WadiqColors.cardSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? WadiqColors.primaryAmber : WadiqColors.surfaceBorder,
              width: isSelected ? 1.4 : 0.8,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: isSelected ? WadiqColors.primaryAmber : WadiqColors.textSecondary, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: WadiqTypography.titleMedium.copyWith(
                        fontSize: 14,
                        color: isSelected ? WadiqColors.primaryAmber : Colors.white,
                      ),
                    ),
                    Text(subtitle, style: WadiqTypography.caption.copyWith(fontSize: 12)),
                  ],
                ),
              ),
              if (trailingAction != null) trailingAction,
              Radio<AudienceType>(
                value: type,
                groupValue: _whoCanComment,
                activeColor: WadiqColors.primaryAmber,
                onChanged: (_) {
                  setState(() => _whoCanComment = type);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
