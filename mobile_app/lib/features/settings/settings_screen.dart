import 'package:flutter/material.dart';
import '../../core/services/github_update_service.dart';

Future<void> checkUpdates(
  BuildContext context,
  bool ar, {
  bool manual = false,
}) async {
  if (!GitHubUpdateService.enabled) return;
  try {
    final update = await GitHubUpdateService.check(manual: manual);
    if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (update == null) {
      if (manual) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ar ? 'لا توجد تحديثات' : 'No newer stable APK found.',
            ),
          ),
        );
      }
      return;
    }
    final download = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('YOLO NCNN ${update.tag}'),
        content: Text(
          ar
              ? 'فتح رابط التنزيل على GitHub في المتصفح؟'
              : 'Open the APK download on GitHub in your browser?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ar ? 'تخطي الإصدار' : 'Skip version'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ar ? 'لاحقًا' : 'Later'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ar ? 'تنزيل' : 'Download'),
          ),
        ],
      ),
    );
    if (download == true) await GitHubUpdateService.browse(update.url);
    if (download == false) await GitHubUpdateService.skip(update.tag);
  } catch (_) {
    if (context.mounted && manual) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ar
                ? 'تعذر إكمال التحديث'
                : 'Could not complete the update. Try again later.',
          ),
        ),
      );
    }
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen(this.ar, {super.key});
  final bool ar;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool checking = false;
  @override
  Widget build(BuildContext context) {
    final ar = widget.ar;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(ar ? 'حول التطبيق' : 'About & settings')),
        body: ListView(
          children: [
            const ListTile(
              leading: Icon(Icons.center_focus_strong),
              title: Text('YOLO NCNN Detector'),
              subtitle: Text('v${GitHubUpdateService.version} • AGPL-3.0'),
            ),
            ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: Text(ar ? 'خصوصية الوسائط' : 'Media privacy'),
              subtitle: Text(
                ar
                    ? 'تُعالج الصور والفيديو على جهازك. يتم التحقق من النماذج باستخدام SHA-256.'
                    : 'Photos and videos stay on this device. Models are verified with SHA-256 before use.',
              ),
            ),
            if (GitHubUpdateService.enabled)
              ListTile(
                leading: checking
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(),
                      )
                    : const Icon(Icons.system_update),
                title: Text(ar ? 'التحقق من التحديثات' : 'Check for Updates'),
                subtitle: const Text('GitHub Releases'),
                onTap: checking
                    ? null
                    : () async {
                        setState(() => checking = true);
                        await checkUpdates(context, ar, manual: true);
                        if (mounted) setState(() => checking = false);
                      },
              ),
          ],
        ),
      ),
    );
  }
}
