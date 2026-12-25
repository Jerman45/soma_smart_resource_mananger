import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/providers.dart';

class DeepLinkListener extends ConsumerStatefulWidget {
  const DeepLinkListener({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<DeepLinkListener> createState() => _DeepLinkListenerState();
}

class _DeepLinkListenerState extends ConsumerState<DeepLinkListener> {
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;
  bool _handledInitial = false;

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    _sub = _appLinks.uriLinkStream.listen((uri) {
      unawaited(_handle(uri));
    }, onError: (_) {
      // Ignore malformed link stream errors; UI remains on login.
    });

    if (_handledInitial) return;
    _handledInitial = true;
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) {
        await _handle(initial);
      }
    } catch (_) {
      // Ignore initial link failures.
    }
  }

  Future<void> _handle(Uri uri) async {
    if (!_isAuthCallback(uri)) return;
    await ref.read(authControllerProvider.notifier).handleAuthCallbackUri(uri);
  }

  bool _isAuthCallback(Uri uri) {
    // Accept configured custom-scheme callback (Android/Windows) and ignore unrelated links.
    if (uri.scheme == 'com.example.somasmartresourcemanager' && uri.host == 'login-callback') {
      return true;
    }
    // Some platforms/providers may deliver localhost callback during desktop testing.
    if ((uri.scheme == 'http' || uri.scheme == 'https') && uri.host == 'localhost' && uri.path.contains('login-callback')) {
      return true;
    }
    // Also accept if Supabase puts recovery tokens in fragment/query on a known callback path.
    final fragment = uri.fragment;
    final query = uri.query;
    if (fragment.contains('type=recovery') || query.contains('type=recovery') || fragment.contains('access_token=') || query.contains('code=')) {
      // Only accept for our known scheme/host to avoid arbitrary link injection.
      return uri.scheme == 'com.example.somasmartresourcemanager';
    }
    return false;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

