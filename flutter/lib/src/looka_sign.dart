import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'core.dart';

/// Opens LOOKA Sign signing links.
class LookaSign {
  LookaSign._();

  static const String version = sdkVersion;

  /// True when [signUrl] is a LOOKA Sign link that [open] will load.
  static bool isSignLink(String signUrl, {String host = defaultHost}) =>
      SignLink(host).prepare(signUrl, version) != null;

  /// Shows the signing page full screen and completes with the result.
  ///
  /// The `signUrl` comes from your server (it holds the API key). Confirm a signature on your server before acting on it.
  /// [closeLabel] is read by screen readers on the close button.
  static Future<SignResult> open(BuildContext context, SignRequest request, {String closeLabel = 'Close'}) async {
    final url = SignLink(request.host).prepare(request.signUrl, version);
    if (url == null) return const SignResult(SignStatus.error, reason: 'invalid_url');
    final result = await Navigator.of(context).push<SignResult>(PageRouteBuilder<SignResult>(
      fullscreenDialog: true,
      pageBuilder: (_, __, ___) => LookaSignPage(request: request, url: url, closeLabel: closeLabel),
      transitionsBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero)
            .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ));
    return result ?? const SignResult(SignStatus.closed);
  }
}

/// Full-screen signing page. Use [LookaSign.open] rather than this widget directly.
class LookaSignPage extends StatefulWidget {
  const LookaSignPage({super.key, required this.request, required this.url, this.closeLabel = 'Close', this.controller});

  final SignRequest request;
  final Uri url;
  final String closeLabel;

  /// For tests.
  final WebViewController? controller;

  @override
  State<LookaSignPage> createState() => _LookaSignPageState();
}

class _LookaSignPageState extends State<LookaSignPage> {
  late final SignLink _link = SignLink(widget.request.host);
  late final SignSession _session = SignSession(finishOnSigned: widget.request.finishOnSigned);
  late final WebViewController _controller = widget.controller ?? WebViewController();
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFFFFFFF))
      ..addJavaScriptChannel('LookaSignBridge', onMessageReceived: _onMessage)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: _onNavigation,
        onWebResourceError: (error) {
          if (error.isForMainFrame ?? true) _finish(_session.failure('network'));
        },
      ))
      ..loadRequest(widget.url);
  }

  Future<void> _onMessage(JavaScriptMessage message) async {
    // The channel is visible to every frame: only trust it while the LOOKA Sign page is shown.
    final current = await _controller.currentUrl();
    if (current == null || !_link.isSignHost(Uri.parse(current))) return;
    final result = _session.onMessage(message.message);
    if (result != null) _finish(result);
  }

  NavigationDecision _onNavigation(NavigationRequest request) {
    if (!request.isMainFrame) return NavigationDecision.navigate;
    switch (_link.navigation(request.url)) {
      case Navigation.load:
        return NavigationDecision.navigate;
      case Navigation.external:
        launchUrl(Uri.parse(request.url), mode: LaunchMode.externalApplication);
        return NavigationDecision.prevent;
      case Navigation.block:
        return NavigationDecision.prevent;
    }
  }

  void _finish(SignResult result) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else {
          _finish(_session.result());
        }
      },
      child: ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 48,
              child: Align(
                alignment: Alignment.centerRight,
                child: Semantics(
                  button: true,
                  label: widget.closeLabel,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _finish(_session.result()),
                    child: const SizedBox(width: 48, height: 48, child: CustomPaint(painter: _CrossPainter())),
                  ),
                ),
              ),
            ),
            Expanded(child: WebViewWidget(controller: _controller)),
          ]),
        ),
      ),
    );
  }
}

/// Close glyph, without depending on Material icons.
class _CrossPainter extends CustomPainter {
  const _CrossPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF333333)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final c = size.center(Offset.zero);
    const d = 8.0;
    canvas.drawLine(c + const Offset(-d, -d), c + const Offset(d, d), paint);
    canvas.drawLine(c + const Offset(d, -d), c + const Offset(-d, d), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
