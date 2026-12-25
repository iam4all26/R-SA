import 'dart:io';
import 'package:image/image.dart' as img;

/// Writes android/app/src/main/res/mipmap-*/ic_launcher.png from the app icon.
/// Run by the build as `dart run flutter_launcher_icons`.
void main(List<String> args) {
  var path = 'assets/icon/app_icon.png';
  final cfg = File('flutter_launcher_icons.yaml');
  if (cfg.existsSync()) {
    for (final line in cfg.readAsLinesSync()) {
      final m = RegExp(r'image_path:\s*"?([^"\s]+)"?').firstMatch(line);
      if (m != null) path = m.group(1)!;
    }
  }
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('Icon image not found: $path');
    exit(1);
  }
  final src = img.decodeImage(file.readAsBytesSync());
  if (src == null) {
    stderr.writeln('Could not read the icon image: $path');
    exit(1);
  }
  const sizes = <String, int>{
    'mipmap-mdpi': 48,
    'mipmap-hdpi': 72,
    'mipmap-xhdpi': 96,
    'mipmap-xxhdpi': 144,
    'mipmap-xxxhdpi': 192,
  };
  sizes.forEach((folder, px) {
    final dir = Directory('android/app/src/main/res/$folder')..createSync(recursive: true);
    final out = img.copyResize(src, width: px, height: px, interpolation: img.Interpolation.cubic);
    File('${dir.path}/ic_launcher.png').writeAsBytesSync(img.encodePng(out));
    stdout.writeln('wrote ${dir.path}/ic_launcher.png');
  });
}
