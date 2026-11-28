import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';

class EmojiPickerTray extends StatelessWidget {
  final Function(String emoji) onEmojiSelected;
  final VoidCallback? onClose;

  const EmojiPickerTray({
    super.key,
    required this.onEmojiSelected,
    this.onClose,
  });

  static const Map<String, List<String>> _categories = {
    '🎓 دراسة وأكاديميا': [
      '📚', '📖', '📝', '✏️', '🎓', '💡', '🔬', '📊', '📐', '📌', '🔍', '🧠', '⚡', '🎯', '🏆',
      '📑', '🖊️', '💼', '📈', '📋', '💻', '🖥️', '⌨️', '🧑‍🎓', '👨‍🏫', '👩‍🏫', '🏫', '🧪', '🔭', '📜'
    ],
    '👍 تفاعلات وشائعة': [
      '👍', '❤️', '🔥', '👏', '💯', '✨', '🤝', '🎉', '🚀', '🌟', '🥳', '🥰', '😎', '🤍', '🤲',
      '🙌', '💪', '🙏', '😍', '🤩', '💖', '⭐', '🎈', '🎁', '☕', '🌹', '🕊️', '🌿', '🥇', '⚡'
    ],
    '😄 وجوه وابتسامات': [
      '😀', '😃', '😄', '😁', '😆', '😅', '😂', '🤣', '😊', '😇', '🙂', '🙃', '😉', '😌', '😍',
      '🥰', '😘', '😗', '😙', '😚', '😋', '😛', '😝', '😜', '🤪', '🤨', '🧐', '🤓', '😎', '🥸'
    ],
    '⚙️ رموز وأدوات': [
      '📁', '📎', '🔔', '⏳', '⏱️', '☕', '🍕', '💻', '📱', '🎧', '🎨', '🛡️', '🔑', '💎', '🪄',
      '📢', '💬', '💭', '🗯️', '✔️', '❌', '❓', '❗', '⚠️', '🔴', '🟢', '🔵', '🟡', '🟣', '⬛'
    ],
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 260,
      decoration: const BoxDecoration(
        color: Color(0xFF10141C),
        border: Border(top: BorderSide(color: WadiqColors.surfaceBorder, width: 0.8)),
      ),
      child: DefaultTabController(
        length: _categories.keys.length,
        child: Column(
          children: [
            // Top Category Tabs
            Container(
              height: 40,
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: WadiqColors.divider, width: 0.5)),
              ),
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: WadiqColors.primaryAmber,
                labelColor: WadiqColors.primaryAmber,
                unselectedLabelColor: Colors.white60,
                labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                indicatorSize: TabBarIndicatorSize.label,
                tabs: _categories.keys.map((cat) => Tab(text: cat)).toList(),
              ),
            ),

            // Emoji Grids
            Expanded(
              child: TabBarView(
                children: _categories.values.map((emojis) {
                  return GridView.builder(
                    padding: const EdgeInsets.all(10),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: emojis.length,
                    itemBuilder: (context, index) {
                      final emoji = emojis[index];
                      return InkWell(
                        onTap: () => onEmojiSelected(emoji),
                        borderRadius: BorderRadius.circular(10),
                        child: Center(
                          child: Text(
                            emoji,
                            style: const TextStyle(fontSize: 24),
                          ),
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
