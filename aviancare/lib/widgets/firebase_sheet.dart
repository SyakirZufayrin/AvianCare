import 'package:flutter/material.dart';

import '../state/aviancare_state.dart';
import '../theme/app_theme.dart';

void showFirebaseSetupSheet(BuildContext context, AvianCareState state) {
  final urlCtrl = TextEditingController(
    text: state.firebaseUrl.isNotEmpty ? state.firebaseUrl : 'https://YOUR-PROJECT-ID-default-rtdb.asia-southeast1.firebasedatabase.app',
  );
  final authCtrl = TextEditingController(text: state.firebaseAuth);
  final formKey = GlobalKey<FormState>();

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      bool loading = false;
      String? errorText;

      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: AppColors.coolGradient,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.cloud_sync_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Firebase Realtime Sync',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              state.isFirebaseConnected
                                  ? 'Connected • Syncing every 3s'
                                  : 'Connect ESP32E via Wi-Fi + Firebase',
                              style: TextStyle(
                                fontSize: 12,
                                color: state.isFirebaseConnected
                                    ? AppColors.normal
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: urlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Firebase Realtime Database URL',
                      hintText: 'https://aviancare-default-rtdb.asia-southeast1.firebasedatabase.app',
                      prefixIcon: Icon(Icons.link_rounded),
                    ),
                    validator: (val) {
                      final v = (val ?? '').trim();
                      if (!v.startsWith('https://') ||
                          v.contains('YOUR-PROJECT-ID')) {
                        return 'Paste your actual https://...firebaseio.com or .firebasedatabase.app URL';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: authCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Database Secret / Auth (Optional)',
                      hintText:
                          'Leave blank if Firebase rules are in test mode',
                      prefixIcon: Icon(Icons.key_rounded),
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorText!,
                      style: TextStyle(color: AppColors.critical, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (state.isFirebaseConnected) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: loading
                                ? null
                                : () {
                                    state.disconnectFirebase();
                                    Navigator.pop(ctx);
                                  },
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              foregroundColor: AppColors.critical,
                              side: const BorderSide(color: AppColors.critical),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Disconnect'),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: loading
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setModalState(() {
                                    loading = true;
                                    errorText = null;
                                  });
                                  final err = await state.connectFirebase(
                                    urlCtrl.text,
                                    auth: authCtrl.text,
                                  );
                                  if (!ctx.mounted) return;
                                  if (err == null) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Connected to Firebase Realtime Database!',
                                        ),
                                      ),
                                    );
                                  } else {
                                    setModalState(() {
                                      loading = false;
                                      errorText = err;
                                    });
                                  }
                                },
                          child: loading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  state.isFirebaseConnected
                                      ? 'Update & Reconnect'
                                      : 'Connect Firebase',
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
