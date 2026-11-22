import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import 'friends_picker_sheet.dart';

enum AudienceType {
  public,
  friends,
  custom,
  except,
}

class AudienceSelectionSheet extends StatefulWidget {
  final ScrollController? scrollController;
  final AudienceType initialType;
  final Set<String> initialCustomUsers;
  final Set<String> initialExceptUsers;
  final Function(AudienceType type, Set<String> customUsers, Set<String> exceptUsers) onSelected;

  const AudienceSelectionSheet({
    super.key,
    this.scrollController,
    required this.initialType,
    required this.initialCustomUsers,
    required this.initialExceptUsers,
    required this.onSelected,
  });

  static void show(
    BuildContext context, {
    required AudienceType initialType,
    required Set<String> initialCustomUsers,
    required Set<String> initialExceptUsers,
    required Function(AudienceType type, Set<String> customUsers, Set<String> exceptUsers) onSelected,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      enableDrag: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.74,
        minChildSize: 0.40,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => AudienceSelectionSheet(
          scrollController: scrollController,
          initialType: initialType,
          initialCustomUsers: initialCustomUsers,
          initialExceptUsers: initialExceptUsers,
          onSelected: onSelected,
        ),
      ),
    );
  }

  @override
  State<AudienceSelectionSheet> createState() => _AudienceSelectionSheetState();
}

class _AudienceSelectionSheetState extends State<AudienceSelectionSheet> {
  late AudienceType _selectedType;
  late Set<String> _customUsers;
  late Set<String> _exceptUsers;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    _customUsers = Set.from(widget.initialCustomUsers);
    _exceptUsers = Set.from(widget.initialExceptUsers);
  }

  void _openCustomPicker() {
    FriendsPickerSheet.show(
      context,
      title: "أشخاص محددون فقط",
      subtitle: "حدد الأصدقاء الذين يمكنهم رؤية هذا المحتوى",
      initialSelected: _customUsers,
      onConfirmed: (selected) {
        setState(() {
          _customUsers = selected;
          _selectedType = AudienceType.custom;
        });
      },
    );
  }

  void _openExceptPicker() {
    FriendsPickerSheet.show(
      context,
      title: "باستثناء أشخاص محددين",
      subtitle: "اختر الأشخاص الذين لا يمكنهم رؤية هذا المحتوى",
      initialSelected: _exceptUsers,
      onConfirmed: (selected) {
        setState(() {
          _exceptUsers = selected;
          _selectedType = AudienceType.except;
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
                "من يمكنه مشاهدة المنشور؟",
                style: WadiqTypography.titleLarge,
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: WadiqColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            "يحدد جمهور المحتوى من سيتمكن من رؤية هذا الريلز أو المنشور في خلاصته.",
            style: WadiqTypography.caption,
          ),
          const SizedBox(height: 18),

          _buildOption(
            type: AudienceType.public,
            icon: Icons.public_rounded,
            title: "1_ للجميع",
            subtitle: "أي شخص على منصة ودق والإنترنت",
            onTap: () {
              setState(() => _selectedType = AudienceType.public);
            },
          ),
          _buildOption(
            type: AudienceType.friends,
            icon: Icons.people_alt_rounded,
            title: "2_ الأصدقاء",
            subtitle: "أصدقاؤك والمتابعون المتبادلون فقط",
            onTap: () {
              setState(() => _selectedType = AudienceType.friends);
            },
          ),
          _buildOption(
            type: AudienceType.custom,
            icon: Icons.person_add_alt_1_rounded,
            title: "3_ أشخاص محددون",
            subtitle: _customUsers.isEmpty
                ? "اختر أصدقاء محددين لعرض المنشور لهم فقط"
                : "تم تحديد ${_customUsers.length} من الأصدقاء",
            trailingAction: TextButton.icon(
              onPressed: _openCustomPicker,
              icon: const Icon(Icons.edit, size: 16, color: WadiqColors.primaryAmber),
              label: const Text("تعديل", style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 13)),
            ),
            onTap: () {
              setState(() => _selectedType = AudienceType.custom);
              if (_customUsers.isEmpty) {
                _openCustomPicker();
              }
            },
          ),
          _buildOption(
            type: AudienceType.except,
            icon: Icons.person_remove_rounded,
            title: "4_ باستثناء",
            subtitle: _exceptUsers.isEmpty
                ? "إخفاء المنشور عن أصدقاء محددين تختارهُم"
                : "تم استثناء ${_exceptUsers.length} من الأصدقاء",
            trailingAction: TextButton.icon(
              onPressed: _openExceptPicker,
              icon: const Icon(Icons.edit, size: 16, color: WadiqColors.primaryAmber),
              label: const Text("تعديل", style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 13)),
            ),
            onTap: () {
              setState(() => _selectedType = AudienceType.except);
              if (_exceptUsers.isEmpty) {
                _openExceptPicker();
              }
            },
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                widget.onSelected(_selectedType, _customUsers, _exceptUsers);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: WadiqColors.primaryAmber,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                "حفظ الخيار",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

  Widget _buildOption({
    required AudienceType type,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? trailingAction,
  }) {
    final isSelected = _selectedType == type;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? WadiqColors.elevatedSurface : WadiqColors.cardSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? WadiqColors.primaryAmber : WadiqColors.surfaceBorder,
              width: isSelected ? 1.4 : 0.8,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isSelected ? WadiqColors.primaryAmber.withOpacity(0.15) : WadiqColors.elevatedSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: isSelected ? WadiqColors.primaryAmber : WadiqColors.textSecondary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: WadiqTypography.titleMedium.copyWith(
                        fontSize: 15,
                        color: isSelected ? WadiqColors.primaryAmber : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: WadiqTypography.caption),
                  ],
                ),
              ),
              if (trailingAction != null) trailingAction,
              Radio<AudienceType>(
                value: type,
                groupValue: _selectedType,
                activeColor: WadiqColors.primaryAmber,
                onChanged: (_) => onTap(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
