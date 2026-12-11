import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  bool _editing = false;
  final _addr = TextEditingController();
  final _addrFocus = FocusNode();

  @override
  void dispose() {
    _addr.dispose();
    _addrFocus.dispose();
    super.dispose();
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
        appBar: AppBar(
          leading: _editing
              ? IconButton(icon: const Icon(Icons.arrow_back), tooltip: 'Cancel', onPressed: () => setState(() => _editing = false))
              : IconButton(icon: const Icon(Icons.close), tooltip: 'Close', onPressed: () => Navigator.pop(context)),
          titleSpacing: 0,
          title: _editing
              ? TextField(
                  controller: _addr,
                  focusNode: _addrFocus,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.go,
                  autocorrect: false,
                  enableSuggestions: false,
                  onSubmitted: (_) => _go(),
                  style: const TextStyle(fontSize: 14),
                  decoration: const InputDecoration(hintText: 'Type or paste an address', border: InputBorder.none, isDense: true),
                )
              : InkWell(
                  onTap: _startEdit,
                  onLongPress: _copy,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title ?? (_title.isEmpty ? host : _title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
            Text(host, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
          ])),
          actions: _editing
              ? [
                  IconButton(icon: const Icon(Icons.content_copy), tooltip: 'Copy', onPressed: () {
                    Clipboard.setData(ClipboardData(text: _addr.text));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copied'), duration: Duration(seconds: 2)));
                  }),
                  IconButton(icon: const Icon(Icons.paste), tooltip: 'Paste', onPressed: () async {
                    final d = await Clipboard.getData(Clipboard.kTextPlain);
                    if (d?.text != null) {
                      _addr.text = d!.text!.trim();
                      _addr.selection = TextSelection.collapsed(offset: _addr.text.length);
                    }
                  }),
                  IconButton(icon: const Icon(Icons.arrow_forward), tooltip: 'Go', onPressed: _go),
                ]
              : [
            IconButton(icon: const Icon(Icons.refresh), tooltip: 'Reload', onPressed: () => _c.reload()),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'external') {
                  await launchUrl(Uri.parse(_current), mode: LaunchMode.externalApplication);
                } else if (v == 'copy') {
                  _copy();
                } else if (v == 'edit') {
                  _startEdit();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'copy', child: Text('Copy link')),
                PopupMenuItem(value: 'edit', child: Text('Edit address')),
                PopupMenuItem(value: 'external', child: Text('Open in phone browser')),
              ],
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
    );
  }
}
