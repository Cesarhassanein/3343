import 'package:flutter/material.dart';
import '../../../../core/services/story_service.dart';
import '../../../creation/presentation/widgets/friends_picker_sheet.dart';

class StorySettingsScreen extends StatefulWidget {
  const StorySettingsScreen({super.key});

  @override
  State<StorySettingsScreen> createState() => _StorySettingsScreenState();
}

class _StorySettingsScreenState extends State<StorySettingsScreen> {
  static const Color _bgGreen = Color(0xFF0C1D1D);
  static const Color _cardGreen = Color(0xFF0D2321);
  static const Color _accentGreen = Color(0xFF109F6B);

  late StoryGlobalSettings _draft;

  @override
  void initState() {
    super.initState();
    final current = StoryService.instance.settings;
    _draft = StoryGlobalSettings(
      view: _clonePrivacy(current.view),
      reply: _clonePrivacy(current.reply),
      comment: _clonePrivacy(current.comment),
      save: _clonePrivacy(current.save),
      share: _clonePrivacy(current.share),
    );
  }

  StoryPrivacySetting _clonePrivacy(StoryPrivacySetting s) => StoryPrivacySetting(
        scope: s.scope,
        specificUsers: Set<String>.from(s.specificUsers),
        excludedUsers: Set<String>.from(s.excludedUsers),
      );

  Future<void> _updateScope(
    StoryPrivacySetting setting,
    StoryAudienceScope newScope,
    String title,
  ) async {
    if (newScope == StoryAudienceScope.specific || newScope == StoryAudienceScope.exclude) {
      final isExclude = newScope == StoryAudienceScope.exclude;
      FriendsPickerSheet.show(
        context,
        title: isExclude ? 'استثناء أشخاص من $title' : 'تحديد أشخاص لـ $title',
        subtitle: isExclude
            ? 'اختر الأشخاص الذين لا تريد أن يتمكنوا من $title'
            : 'اختر الأشخاص المسموح لهم بـ $title',
        initialSelected: isExclude ? setting.excludedUsers : setting.specificUsers,
        onConfirmed: (selected) async {
          setState(() {
            setting.scope = newScope;
            if (isExclude) {
              setting.excludedUsers = selected;
            } else {
              setting.specificUsers = selected;
            }
          });
          await StoryService.instance.saveSettings(_draft);
        },
      );
      return;
    }

    setState(() => setting.scope = newScope);
    await StoryService.instance.saveSettings(_draft);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgGreen,
        appBar: AppBar(
          backgroundColor: _cardGreen,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'إعدادات القصة العام',
            style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            _buildPrivacySection(
              icon: Icons.visibility_outlined,
              title: '1. المشاهدة',
              subtitle: 'تحكم بمن يمكنه مشاهدة قصتك',
              setting: _draft.view,
              actionLabel: 'المشاهدة',
            ),
            const SizedBox(height: 14),
            _buildPrivacySection(
              icon: Icons.reply_rounded,
              title: '2. الرد',
              subtitle: 'تحكم بمن يمكنه إرسال رد على قصتك',
              setting: _draft.reply,
              actionLabel: 'الرد',
            ),
            const SizedBox(height: 14),
            _buildPrivacySection(
              icon: Icons.chat_bubble_outline_rounded,
              title: '3. التعليق',
              subtitle: 'تحكم بمن يمكنه التعليق على قصتك',
              setting: _draft.comment,
              actionLabel: 'التعليق',
            ),
            const SizedBox(height: 14),
            _buildPrivacySection(
              icon: Icons.bookmark_border_rounded,
              title: '4. الحفظ',
              subtitle: 'تحكم بمن يمكنه حفظ قصتك في المحفوظات',
              setting: _draft.save,
              actionLabel: 'الحفظ',
            ),
            const SizedBox(height: 14),
            _buildPrivacySection(
              icon: Icons.share_outlined,
              title: '5. المشاركة',
              subtitle: 'تحكم بمن يمكنه مشاركة قصتك',
              setting: _draft.share,
              actionLabel: 'المشاركة',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrivacySection({
    required IconData icon,
    required String title,
    required String subtitle,
    required StoryPrivacySetting setting,
    required String actionLabel,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _cardGreen,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _accentGreen.withValues(alpha: 0.22)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _accentGreen, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildScopeOption(setting, StoryAudienceScope.everyone, 'الجميع', actionLabel),
          _buildScopeOption(setting, StoryAudienceScope.followers, 'المتابعين', actionLabel),
          _buildScopeOption(
            setting,
            StoryAudienceScope.specific,
            'أشخاص محددين${setting.specificUsers.isNotEmpty ? ' (${setting.specificUsers.length})' : ''}',
            actionLabel,
          ),
          _buildScopeOption(
            setting,
            StoryAudienceScope.exclude,
            'استثناء أشخاص${setting.excludedUsers.isNotEmpty ? ' (${setting.excludedUsers.length})' : ''}',
            actionLabel,
          ),
        ],
      ),
    );
  }

  Widget _buildScopeOption(
    StoryPrivacySetting setting,
    StoryAudienceScope scope,
    String label,
    String actionLabel,
  ) {
    final selected = setting.scope == scope;
    return InkWell(
      onTap: () => _updateScope(setting, scope, actionLabel),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? _accentGreen : Colors.white38,
                  width: selected ? 6 : 1.6,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white70,
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
            if (scope == StoryAudienceScope.specific || scope == StoryAudienceScope.exclude)
              Icon(Icons.chevron_left_rounded, color: Colors.white.withValues(alpha: 0.45), size: 20),
          ],
        ),
      ),
    );
  }
}
