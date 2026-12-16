import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../../core/services/auth_service.dart';

class SecuritySessionsScreen extends StatefulWidget {
  const SecuritySessionsScreen({super.key});

  @override
  State<SecuritySessionsScreen> createState() => _SecuritySessionsScreenState();
}

class _SecuritySessionsScreenState extends State<SecuritySessionsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _sessions = [];

  final _currentPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  bool _changingPass = false;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  @override
  void dispose() {
    _currentPassCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSessions() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await WadiqApiService.instance.getSessions();
    if (!mounted) return;
    if (res['ok'] == true) {
      final raw = (res['sessions'] as List?) ?? [];
      setState(() {
        _sessions = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _loading = false;
      });
    } else {
      setState(() {
        _error = res['error']?.toString() ?? 'تعذر تحميل الجلسات النشطة.';
        _loading = false;
      });
    }
  }

  Future<void> _revokeSession(String sessionId) async {
    final res = await WadiqApiService.instance.revokeSession(sessionId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res['ok'] == true
              ? (res['message']?.toString() ?? 'تم إنهاء الجلسة بنجاح.')
              : (res['error']?.toString() ?? 'فشل إنهاء الجلسة.'),
        ),
        backgroundColor: res['ok'] == true ? WadiqColors.primaryAmber : Colors.redAccent,
      ),
    );
    if (res['ok'] == true) {
      _loadSessions();
    }
  }

  Future<void> _revokeOtherSessions() async {
    final res = await WadiqApiService.instance.revokeOtherSessions();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res['ok'] == true
              ? (res['message']?.toString() ?? 'تم إنهاء جميع الجلسات الأخرى.')
              : (res['error']?.toString() ?? 'تعذر إنهاء الجلسات الأخرى.'),
        ),
        backgroundColor: res['ok'] == true ? WadiqColors.primaryAmber : Colors.redAccent,
      ),
    );
    if (res['ok'] == true) {
      _loadSessions();
    }
  }

  Future<void> _submitChangePassword() async {
    final current = _currentPassCtrl.text.trim();
    final next = _newPassCtrl.text.trim();
    if (current.isEmpty || next.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى إدخال كلمة المرور الحالية وكلمة مرور جديدة لا تقل عن 8 خانات.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _changingPass = true);
    final res = await WadiqApiService.instance.changePassword(
      currentPassword: current,
      newPassword: next,
    );
    if (!mounted) return;
    setState(() => _changingPass = false);

    if (res['ok'] == true) {
      _currentPassCtrl.clear();
      _newPassCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ?? 'تم تحديث كلمة المرور بنجاح.'),
          backgroundColor: WadiqColors.primaryAmber,
        ),
      );
      _loadSessions();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['error']?.toString() ?? 'فشل تحديث كلمة المرور.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: WadiqColors.obsidianBlack,
        appBar: AppBar(
          backgroundColor: WadiqColors.cardSurface,
          title: const Text('الأمان وإدارة الجلسات'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadSessions,
              tooltip: 'تحديث الجلسات',
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: WadiqColors.cardSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: WadiqColors.surfaceBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_rounded, color: WadiqColors.primaryAmber, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('الحساب النشط: @${user.username}', style: WadiqTypography.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          'تتم إدارة الجلسات عبر رموز مصادقة مشفرة وقابلة للإلغاء الفوري.',
                          style: WadiqTypography.caption.copyWith(color: WadiqColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('الجلسات والأجهزة النشطة', style: WadiqTypography.titleMedium),
                if (_sessions.length > 1)
                  TextButton.icon(
                    onPressed: _revokeOtherSessions,
                    icon: const Icon(Icons.logout_rounded, size: 16, color: Colors.redAccent),
                    label: const Text('إنهاء الأخرى', style: TextStyle(color: Colors.redAccent)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator(color: WadiqColors.primaryAmber)),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: WadiqColors.cardSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                ),
                child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
              )
            else if (_sessions.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: WadiqColors.cardSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('لا توجد جلسات مسجلة حالياً على الخادم.', style: TextStyle(color: Colors.white70)),
              )
            else
              ..._sessions.map((s) {
                final isCurrent = s['isCurrent'] == true;
                final sid = s['id']?.toString() ?? '';
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: WadiqColors.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isCurrent ? WadiqColors.primaryAmber : WadiqColors.surfaceBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.devices_rounded,
                        color: isCurrent ? WadiqColors.primaryAmber : WadiqColors.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    s['userAgent']?.toString() ?? 'جهاز غير معروف',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                                if (isCurrent)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: WadiqColors.primaryAmber.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text('الحالية', style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 11)),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'IP: ${s['ipAddress'] ?? '-'} • ${s['createdAt']?.toString().split('T').first ?? ''}',
                              style: WadiqTypography.caption.copyWith(color: WadiqColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (!isCurrent && sid.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.redAccent),
                          tooltip: 'إنهاء الجلسة',
                          onPressed: () => _revokeSession(sid),
                        ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 20),
            Text('تغيير كلمة المرور', style: WadiqTypography.titleMedium),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: WadiqColors.cardSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: WadiqColors.surfaceBorder),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _currentPassCtrl,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'كلمة المرور الحالية',
                      labelStyle: TextStyle(color: WadiqColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _newPassCtrl,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'كلمة المرور الجديدة (8 أحرف على الأقل)',
                      labelStyle: TextStyle(color: WadiqColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _changingPass ? null : _submitChangePassword,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: WadiqColors.primaryAmber,
                        foregroundColor: Colors.black,
                      ),
                      child: _changingPass
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('تحديث كلمة المرور وإنهاء الجلسات الأخرى'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
