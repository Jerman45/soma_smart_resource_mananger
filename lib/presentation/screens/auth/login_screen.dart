import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/auth_controller.dart';
import '../../../application/providers.dart';
import '../../../core/constants/app_constants.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  String? _localError;
  String? _localInfo;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _localError = null;
      _localInfo = null;
    });
    if (!_formKey.currentState!.validate()) return;
    final err = await ref.read(authControllerProvider.notifier).signIn(
          _emailController.text,
          _passwordController.text,
        );
    if (!mounted) return;
    if (err != null) {
      setState(() => _localError = err);
    }
  }

  Future<void> _forgotPassword() async {
    final controller = TextEditingController(text: _emailController.text.trim());
    final email = await showDialog<String>(
      context: context,
      builder: (context) {
        final formKey = GlobalKey<FormState>();
        return AlertDialog(
          title: const Text('Reset password'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Enter your administrator email address. If an account exists, we will send a password reset link.'),
                const SizedBox(height: 16),
                TextFormField(
                  controller: controller,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.username, AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                  validator: (v) {
                    final value = (v ?? '').trim();
                    if (value.isEmpty) return 'Email is required.';
                    if (!value.contains('@') || !value.contains('.')) return 'Enter a valid email address.';
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(context).pop(controller.text.trim());
              },
              child: const Text('Send reset link'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (!mounted || email == null || email.isEmpty) return;

    setState(() {
      _localError = null;
      _localInfo = null;
    });
    final err = await ref.read(authControllerProvider.notifier).requestPasswordReset(email);
    if (!mounted) return;
    setState(() {
      if (err != null) {
        _localError = err;
      } else {
        _localInfo = 'If an account exists for this email, a password reset link has been sent. Open the link on this device to continue.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isBusy = auth.status == AuthFlowStatus.signingIn ||
        auth.status == AuthFlowStatus.verifying ||
        auth.status == AuthFlowStatus.restoring;
    final isDenied = auth.status == AuthFlowStatus.authorizationDenied;
    final isVerificationUnavailable = auth.status == AuthFlowStatus.verificationUnavailable;
    final message = _localError ?? auth.message;
    final info = _localInfo;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(Icons.school_rounded, color: scheme.onPrimaryContainer),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(AppConstants.brandName,
                                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                                Text('Resource Manager',
                                    style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Text(
                        isDenied
                            ? 'Access denied'
                            : isVerificationUnavailable
                                ? 'Verification unavailable'
                                : 'Administrator sign in',
                        style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isDenied
                            ? 'Your account is signed in but is not authorized as an administrator. Sign out and use an administrator account.'
                            : isVerificationUnavailable
                                ? 'A local session was found, but administrator access could not be verified right now. Protected management features remain unavailable until verification succeeds.'
                                : 'Sign in with your SOMA SMART administrator account to manage resources.',
                        style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 20),
                      if (auth.status == AuthFlowStatus.restoring) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        Text('Restoring session...', textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
                      ] else if (isDenied) ...[
                        if (message != null) ...[
                          _MessageBanner(message: message, isError: true, detail: auth.diagnosticCode),
                          const SizedBox(height: 16),
                        ],
                        FilledButton.icon(
                          onPressed: isBusy ? null : () => ref.read(authControllerProvider.notifier).signOut(),
                          icon: const Icon(Icons.logout),
                          label: const Text('Sign out'),
                        ),
                      ] else if (isVerificationUnavailable) ...[
                        if (message != null) ...[
                          _MessageBanner(message: message, isError: true, detail: auth.diagnosticCode),
                          const SizedBox(height: 16),
                        ],
                        FilledButton.icon(
                          onPressed: isBusy ? null : () => ref.read(authControllerProvider.notifier).retryVerification(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry verification'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: isBusy ? null : () => ref.read(authControllerProvider.notifier).signOut(),
                          icon: const Icon(Icons.logout),
                          label: const Text('Sign out'),
                        ),
                      ] else ...[
                        if (message != null) ...[
                          _MessageBanner(message: message, isError: true, detail: auth.diagnosticCode),
                          const SizedBox(height: 12),
                        ],
                        if (info != null) ...[
                          _MessageBanner(message: info, isError: false),
                          const SizedBox(height: 12),
                        ],
                        Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _emailController,
                                enabled: !isBusy,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.username, AutofillHints.email],
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(Icons.mail_outline),
                                ),
                                validator: (v) {
                                  final value = (v ?? '').trim();
                                  if (value.isEmpty) return 'Email is required.';
                                  if (!value.contains('@') || !value.contains('.')) return 'Enter a valid email address.';
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _passwordController,
                                enabled: !isBusy,
                                obscureText: _obscure,
                                autofillHints: const [AutofillHints.password],
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => isBusy ? null : _submit(),
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    tooltip: _obscure ? 'Show password' : 'Hide password',
                                    onPressed: () => setState(() => _obscure = !_obscure),
                                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                  ),
                                ),
                                validator: (v) {
                                  if ((v ?? '').isEmpty) return 'Password is required.';
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: isBusy ? null : _forgotPassword,
                            child: const Text('Forgot password?'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: isBusy ? null : _submit,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: isBusy
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : Text(auth.status == AuthFlowStatus.verifying ? 'Verifying access...' : 'Sign in'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Access is restricted to verified SOMA SMART administrators.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.message, required this.isError, this.detail});
  final String message;
  final bool isError;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = isError ? scheme.errorContainer : scheme.primaryContainer;
    final fg = isError ? scheme.onErrorContainer : scheme.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(isError ? Icons.error_outline : Icons.info_outline, color: fg, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(message, style: TextStyle(color: fg))),
            ],
          ),
          if (detail != null) ...[
            const SizedBox(height: 6),
            Text(
              detail!,
              style: TextStyle(color: fg, fontSize: 11, height: 1.3),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ],
        ],
      ),
    );
  }
}
