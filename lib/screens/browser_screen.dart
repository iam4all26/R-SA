import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// A real browser page inside the app (WebView). Used for every normal link: school portals, login-as-admin, videos, top-up.
class InAppBrowserScreen extends StatefulWidget {
  final String url;
  final String? title;
  const InAppBrowserScreen({super.key, required this.url, this.title});

  @override
  State<InAppBrowserScreen> createState() => _InAppBrowserScreenState();
}

class _InAppBrowserScreenState extends State<InAppBrowserScreen> {
  late final WebViewController _c;
  int _progress = 0;
  String _title = '';
  String _current = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _current = widget.url;
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onPageStarted: (u) {
          if (mounted) setState(() {
            _current = u;
            _error = null;
          });
        },
        onPageFinished: (u) async {
          final t = await _c.getTitle();
          if (mounted) setState(() {
            _current = u;
            _title = t ?? '';
            _progress = 100;
          });
        },
        onWebResourceError: (e) {
          if ((e.isForMainFrame ?? true) && mounted) setState(() => _error = e.description);
        },
        onNavigationRequest: (r) {
          final u = Uri.tryParse(r.url);
          // Phone, email, WhatsApp, app links: hand these to the phone. Everything else stays in the app.
          if (u != null && !const ['http', 'https', 'about', 'data', 'blob', 'javascript'].contains(u.scheme)) {
            launchUrl(u, mode: LaunchMode.externalApplication).catchError((_) => false);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    final host = Uri.tryParse(_current)?.host ?? '';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _c.canGoBack()) {
          await _c.goBack();
        } else if (context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), tooltip: 'Close', onPressed: () => Navigator.pop(context)),
          titleSpacing: 0,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title ?? (_title.isEmpty ? host : _title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            Text(host, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
          ]),
          actions: [
            IconButton(icon: const Icon(Icons.refresh), tooltip: 'Reload', onPressed: () => _c.reload()),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'external') {
                  await launchUrl(Uri.parse(_current), mode: LaunchMode.externalApplication);
                }
              },
              itemBuilder: (_) => const [PopupMenuItem(value: 'external', child: Text('Open in phone browser'))],
            ),
          ],
          bottom: _progress < 100 ? PreferredSize(preferredSize: const Size.fromHeight(3), child: LinearProgressIndicator(value: _progress / 100, minHeight: 3)) : null,
        ),
        body: _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.wifi_off_rounded, size: 48),
                    const SizedBox(height: 12),
                    const Text('This page could not be loaded', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 6),
                    Text(_error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 16),
                    FilledButton.icon(onPressed: () {
                      setState(() => _error = null);
                      _c.reload();
                    }, icon: const Icon(Icons.refresh), label: const Text('Try again')),
                  ]),
                ),
              )
            : WebViewWidget(controller: _c),
      ),
    );
  }
}
