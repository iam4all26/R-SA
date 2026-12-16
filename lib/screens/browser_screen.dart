import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../core/theme.dart';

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
  bool _editing = false, _canBack = false, _canFwd = false;
  final _addr = TextEditingController();
  final _addrFocus = FocusNode();

  @override
  void dispose() {
    _addr.dispose();
    _addrFocus.dispose();
    super.dispose();
  }

  Future<void> _nav() async {
    final b = await _c.canGoBack();
    final f = await _c.canGoForward();
    if (mounted) setState(() {
      _canBack = b;
      _canFwd = f;
    });
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: _current));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Link copied'), duration: Duration(seconds: 2)));
  }

  void _startEdit() {
    _addr.text = _current;
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _addrFocus.requestFocus();
      _addr.selection = TextSelection(baseOffset: 0, extentOffset: _addr.text.length);
    });
  }

  void _go() {
    var t = _addr.text.trim();
    if (t.isEmpty) {
      setState(() => _editing = false);
      return;
    }
    if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*:').hasMatch(t)) t = 'https://$t';
    final u = Uri.tryParse(t);
    if (u == null || u.host.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That is not a valid address')));
      return;
    }
    setState(() {
      _editing = false;
      _error = null;
      _current = t;
    });
    FocusScope.of(context).unfocus();
    _c.loadRequest(u);
  }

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
          _nav();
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

  Widget _barBtn(IconData icon, String tip, VoidCallback? onTap) => IconButton(
        icon: Icon(icon, size: 24),
        tooltip: tip,
        color: kSaPurple,
        disabledColor: kSaPurple.withValues(alpha: 0.35),
        onPressed: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final host = Uri.tryParse(_current)?.host ?? '';
    final secure = _current.startsWith('https://');
    final top = MediaQuery.of(context).padding.top;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pageTitle = widget.title ?? (_title.isEmpty ? host : _title);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_editing) {
          setState(() => _editing = false);
          return;
        }
        if (await _c.canGoBack()) {
          await _c.goBack();
        } else if (context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        body: Column(children: [
          Container(
            padding: EdgeInsets.fromLTRB(10, top + 8, 10, 10),
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A0E78), Color(0xFF4A25B8), Color(0xFF6A3FE0)]),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
            ),
            child: Column(children: [
              Row(children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.95), borderRadius: BorderRadius.circular(18)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.language_rounded, size: 18, color: kSaPurple),
                      const SizedBox(width: 8),
                      Flexible(child: Text(pageTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF1B1140), fontSize: 14, fontWeight: FontWeight.w600))),
                      const SizedBox(width: 6),
                      InkWell(customBorder: const CircleBorder(), onTap: () => Navigator.pop(context), child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 20, color: Color(0xFF1B1140)))),
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                IconButton(icon: const Icon(Icons.home_rounded, color: Colors.white, size: 26), tooltip: 'Start page', onPressed: () => _c.loadRequest(Uri.parse(widget.url))),
                Expanded(
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(22)),
                    child: _editing
                        ? Row(children: [
                            Expanded(
                              child: TextField(
                                controller: _addr,
                                focusNode: _addrFocus,
                                keyboardType: TextInputType.url,
                                textInputAction: TextInputAction.go,
                                autocorrect: false,
                                enableSuggestions: false,
                                onSubmitted: (_) => _go(),
                                cursorColor: Colors.white,
                                style: const TextStyle(fontSize: 14, color: Colors.white),
                                decoration: const InputDecoration(hintText: 'Type or paste an address', hintStyle: TextStyle(color: Colors.white70), border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false, isDense: true),
                              ),
                            ),
                            IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.paste_rounded, color: Colors.white, size: 20), tooltip: 'Paste', onPressed: () async {
                              final d = await Clipboard.getData(Clipboard.kTextPlain);
                              if (d?.text != null) {
                                _addr.text = d!.text!.trim();
                                _addr.selection = TextSelection.collapsed(offset: _addr.text.length);
                              }
                            }),
                            IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 22), tooltip: 'Go', onPressed: _go),
                          ])
                        : Row(children: [
                            Icon(secure ? Icons.lock_rounded : Icons.lock_open_rounded, size: 18, color: Colors.white),
                            const SizedBox(width: 8),
                            Expanded(child: InkWell(onTap: _startEdit, onLongPress: _copy, child: Align(alignment: Alignment.centerLeft, child: Text(host.isEmpty ? _current : host, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500))))),
                            InkWell(customBorder: const CircleBorder(), onTap: () => _c.reload(), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.refresh_rounded, size: 22, color: Colors.white))),
                          ]),
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                  onSelected: (v) async {
                    if (v == 'external') {
                      await launchUrl(Uri.parse(_current), mode: LaunchMode.externalApplication);
                    } else if (v == 'copy') {
                      _copy();
                    } else if (v == 'edit') {
                      _startEdit();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'copy', child: Row(children: [Icon(Icons.link_rounded, size: 19, color: kSaPurple), const SizedBox(width: 10), Text('Copy link')])),
                    PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_outlined, size: 19, color: kSaPurple), const SizedBox(width: 10), Text('Edit address')])),
                    PopupMenuItem(value: 'external', child: Row(children: [Icon(Icons.open_in_new_rounded, size: 19, color: kSaPurple), const SizedBox(width: 10), Text('Open in phone browser')])),
                  ],
                ),
              ]),
            ]),
          ),
          if (_progress < 100) LinearProgressIndicator(value: _progress / 100, minHeight: 3, color: kSaPurple, backgroundColor: Colors.transparent),
          Expanded(
            child: _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.wifi_off_rounded, size: 48),
                        const SizedBox(height: 12),
                        const Text('This page could not be loaded', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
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
        ]),
        bottomNavigationBar: Container(
          padding: EdgeInsets.fromLTRB(8, 6, 8, MediaQuery.of(context).padding.bottom + 6),
          decoration: BoxDecoration(color: dark ? const Color(0xFF241B3D) : const Color(0xFFEFEAFB), borderRadius: const BorderRadius.vertical(top: Radius.circular(22))),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _barBtn(Icons.arrow_back_rounded, 'Back', _canBack ? () => _c.goBack() : null),
            _barBtn(Icons.arrow_forward_rounded, 'Forward', _canFwd ? () => _c.goForward() : null),
            _barBtn(Icons.refresh_rounded, 'Reload', () => _c.reload()),
            _barBtn(Icons.link_rounded, 'Copy link', _copy),
            _barBtn(Icons.open_in_new_rounded, 'Open in phone browser', () => launchUrl(Uri.parse(_current), mode: LaunchMode.externalApplication)),
          ]),
        ),
      ),
    );
  }
}
