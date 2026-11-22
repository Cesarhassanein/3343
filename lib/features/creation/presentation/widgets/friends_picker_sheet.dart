import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/chat_service.dart';

class FriendsPickerSheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final Set<String> initialSelected;
  final ValueChanged<Set<String>> onConfirmed;

  const FriendsPickerSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.initialSelected,
    required this.onConfirmed,
  });

  static void show(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Set<String> initialSelected,
    required ValueChanged<Set<String>> onConfirmed,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FriendsPickerSheet(
        title: title,
        subtitle: subtitle,
        initialSelected: initialSelected,
        onConfirmed: onConfirmed,
      ),
    );
  }

  @override
  State<FriendsPickerSheet> createState() => _FriendsPickerSheetState();
}

class _FriendsPickerSheetState extends State<FriendsPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  late Set<String> _selected;
  List<Map<String, String>> _friends = [];
  List<Map<String, String>> _filteredFriends = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _selected = Set.from(widget.initialSelected);
    _loadFriends();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFriends() async {
    final defaultFriends = [
      {'name': 'أحمد إبراهيم', 'username': 'ahmed_cs', 'role': 'هندسة برمجيات'},
      {'name': 'مريم الهاشمي', 'username': 'maryam_h', 'role': 'علوم حاسوب'},
      {'name': 'سجاد علي', 'username': 'sajjad_ali', 'role': 'طالب جامعي'},
      {'name': 'نور الهدى', 'username': 'noor_el', 'role': 'تقنيات أحيائية'},
      {'name': 'عمر فاروق', 'username': 'omar_f', 'role': 'ذكاء اصطناعي'},
      {'name': 'زينب الموسوي', 'username': 'zainab_m', 'role': 'هندسة كهرباء'},
      {'name': 'مصطفى كمال', 'username': 'mustafa_k', 'role': 'أمن سيبراني'},
      {'name': 'فاطمة الزهراء', 'username': 'fatima_z', 'role': 'طب وجراحة'},
    ];

    try {
      final convs = await ChatService.instance.fetchUserConversations();
      final seen = <String>{};
      final list = <Map<String, String>>[];

      for (var c in convs) {
        final uname = c.username.replaceAll('@', '');
        if (uname.isNotEmpty && !seen.contains(uname)) {
          seen.add(uname);
          list.add({
            'name': c.name,
            'username': uname,
            'role': 'زميل دراسة',
          });
        }
      }

      for (var df in defaultFriends) {
        if (!seen.contains(df['username'])) {
          list.add(df);
          seen.add(df['username']!);
        }
      }

      if (mounted) {
        setState(() {
          _friends = list;
          _filteredFriends = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _friends = defaultFriends;
          _filteredFriends = defaultFriends;
          _isLoading = false;
        });
      }
    }
  }

  void _onSearchChanged() {
    final q = _searchController.text.trim().toLowerCase();
    setState(() {
      _filteredFriends = _friends.where((f) {
        final name = f['name']!.toLowerCase();
        final uname = f['username']!.toLowerCase();
        return name.contains(q) || uname.contains(q);
      }).toList();
    });
  }

  void _toggleUser(String username) {
    setState(() {
      if (_selected.contains(username)) {
        _selected.remove(username);
      } else {
        _selected.add(username);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: const BoxDecoration(
        color: WadiqColors.darkCharcoal,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: WadiqColors.surfaceBorder, width: 1.5),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: WadiqColors.surfaceBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title, style: WadiqTypography.titleLarge),
                  const SizedBox(height: 2),
                  Text(widget.subtitle, style: WadiqTypography.caption),
                ],
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: WadiqColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Search box
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: WadiqColors.cardSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Icon(Icons.search, color: WadiqColors.textMuted, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: "ابحث بالاسم أو @ المعرف...",
                      hintStyle: WadiqTypography.caption,
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Selected count pill
          Row(
            children: [
              Text(
                "تم تحديد: ${_selected.length}",
                style: const TextStyle(
                  color: WadiqColors.primaryAmber,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              if (_selected.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() => _selected.clear()),
                  child: const Text("مسح التحديد", style: TextStyle(color: WadiqColors.alert, fontSize: 13)),
                ),
            ],
          ),
          const Divider(color: WadiqColors.surfaceBorder, height: 16),
          // List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: WadiqColors.primaryAmber))
                : _filteredFriends.isEmpty
                    ? Center(
                        child: Text("لا توجد نتائج مطابقة", style: WadiqTypography.caption),
                      )
                    : ListView.builder(
                        itemCount: _filteredFriends.length,
                        itemBuilder: (context, index) {
                          final f = _filteredFriends[index];
                          final uname = f['username']!;
                          final isChecked = _selected.contains(uname);

                          return InkWell(
                            onTap: () => _toggleUser(uname),
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: WadiqColors.elevatedSurface,
                                    child: Text(
                                      f['name']!.isNotEmpty ? f['name']![0] : 'U',
                                      style: const TextStyle(
                                        color: WadiqColors.primaryAmber,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          f['name']!,
                                          style: WadiqTypography.titleMedium.copyWith(fontSize: 14),
                                        ),
                                        Text(
                                          "@$uname • ${f['role']}",
                                          style: WadiqTypography.caption.copyWith(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Checkbox(
                                    value: isChecked,
                                    activeColor: WadiqColors.primaryAmber,
                                    checkColor: Colors.black,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                    onChanged: (_) => _toggleUser(uname),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                widget.onConfirmed(_selected);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: WadiqColors.primaryAmber,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                "تأكيد الاختيار (${_selected.length})",
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
