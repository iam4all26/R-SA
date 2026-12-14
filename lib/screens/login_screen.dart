import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _id = TextEditingController();
  final _pw = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_id.text.trim().isEmpty || _pw.text.isEmpty) {
      setState(() => _error = 'Enter your username or email and your password.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).login(_id.text.trim(), _pw.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _forgot() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Forgot your password?'),
        content: const Text('Super Admin passwords are not reset by email. Change the password from the server (the super_admins table in the database), then sign in again.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(children: [
        const Positioned(left: 0, right: 0, bottom: 0, child: Waves(height: 150)),
        const Positioned(left: 0, top: 0, child: _TopWave()),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Center(child: LogoMark(height: 76)),
                  const SizedBox(height: 10),
                  const Center(child: Wordmark(size: 30)),
                  const SizedBox(height: 10),
                  const Center(child: SaPill(large: true)),
                  const SizedBox(height: 26),
                  Text('Super Admin Login', textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Access the Recordly platform control center',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                  const SizedBox(height: 22),
                  TextField(
                    controller: _id,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(hintText: 'Username or Email', prefixIcon: Icon(Icons.person_outline)),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pw,
                    obscureText: _hide,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      hintText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        onPressed: () => setState(() => _hide = !_hide),
                      ),
                    ),
                  ),
                  if (_error != null) ...[const SizedBox(height: 14), ErrorBox(_error!)],
                  const SizedBox(height: 18),
                  GradButton(label: _busy ? 'Signing in...' : 'Sign In', icon: Icons.arrow_forward, busy: _busy, onPressed: _submit),
                  const SizedBox(height: 14),
                  Center(
                    child: TextButton(
                      onPressed: _forgot,
                      child: Text('Forgot your password?', style: TextStyle(fontWeight: FontWeight.w500, color: cs.primary)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(child: Image.asset('assets/images/login_3d.png', height: 150, fit: BoxFit.contain)),
                  const SizedBox(height: 60),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Purple and gold sweep in the top-left corner, as in the mock-up.
class _TopWave extends StatelessWidget {
  const _TopWave();

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return IgnorePointer(child: CustomPaint(size: Size(w * 0.62, 120), painter: _TopWavePainter()));
  }
}

class _TopWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    Path band(double drop, double bulge) => Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..cubicTo(s.width * 0.78, drop * 0.25 + bulge, s.width * 0.35, drop * 0.55, 0, drop)
      ..close();
    canvas.drawPath(band(s.height, 8), Paint()..color = const Color(0xFFFFC21C));
    canvas.drawPath(band(s.height * 0.86, 4), Paint()..color = const Color(0xFFE6DDFB));
    canvas.drawPath(band(s.height * 0.74, 0), Paint()..shader = const LinearGradient(colors: [Color(0xFF3A1C9A), Color(0xFF6A3FE0)]).createShader(Offset.zero & s));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
