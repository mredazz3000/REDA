import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import 'wallpaper_painter.dart';
import 'wallpaper_platform.dart';
import 'wallpaper_renderer.dart';
import 'wallpaper_spec.dart';
import 'wallpaper_text.dart';

/// شاشة الخلفيات: معاينة حقيقية لكل خلفية، وحفظ في صور الموبايل.
///
/// كل خلفية بتترسم بالكود جوه التطبيق. مفيش صور منزّلة من النت ولا خدمة
/// خلفيات خارجية، ونص السور جاي من ملف المصحف المدمج.
class WallpaperScreen extends StatefulWidget {
  const WallpaperScreen({
    super.key,
    this.platform,
    this.texts,
    this.renderer = const WallpaperRenderer(),
  });

  /// الاختبارات بتبعت نسخة وهمية من الحفظ.
  final WallpaperPlatform? platform;

  /// الاختبارات ممكن تبعت النصوص جاهزة بدل ما تقرا الملف المدمج.
  final Map<int, WallpaperText>? texts;

  final WallpaperRenderer renderer;

  @override
  State<WallpaperScreen> createState() => _WallpaperScreenState();
}

class _WallpaperScreenState extends State<WallpaperScreen> {
  late final WallpaperPlatform _platform = widget.platform ?? const MethodChannelWallpaperPlatform();
  Map<int, WallpaperText> _texts = const <int, WallpaperText>{};
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final Map<int, WallpaperText>? provided = widget.texts;
    if (provided != null) {
      _texts = provided;
      _loading = false;
      return;
    }
    _load();
  }

  Future<void> _load() async {
    try {
      final Map<int, WallpaperText> texts = await WallpaperText.loadAll(kWallpaperSurahs);
      if (!mounted) return;
      setState(() {
        _texts = texts;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'مقدرناش نقرا نص القرآن من ملف التطبيق. الخلفيات اللي فيها آيات مش هتتعرض.';
        _loading = false;
      });
    }
  }

  void _open(WallpaperSpec spec) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => WallpaperPreviewScreen(
        spec: spec,
        text: spec.surah == null ? null : _texts[spec.surah!],
        platform: _platform,
        renderer: widget.renderer,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: 'الخلفيات الإسلامية',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          const RedaCard(
            padding: EdgeInsets.all(14),
            child: Text(
              'خلفيات مرسومة بالكود جوه التطبيق بهوية رضا: زمردي وذهبي. '
              'مفيش صور منزّلة من النت، ومفيش خدمة خلفيات خارجية. '
              'الخلفيات اللي فيها آيات، نصها من ملف المصحف المدمج في التطبيق.',
              style: TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: RedaCard(
                borderColor: RedaColors.gold.withValues(alpha: 0.35),
                padding: const EdgeInsets.all(14),
                child: Text(
                  _error!,
                  style: const TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
                ),
              ),
            ),
          const SizedBox(height: 14),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator(color: RedaColors.gold)),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.52,
              ),
              itemCount: kWallpapers.length,
              itemBuilder: (BuildContext context, int index) {
                final WallpaperSpec spec = kWallpapers[index];
                final WallpaperText? text = spec.surah == null ? null : _texts[spec.surah!];
                return _WallpaperTile(
                  spec: spec,
                  text: text,
                  onTap: () => _open(spec),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _WallpaperTile extends StatelessWidget {
  const _WallpaperTile({required this.spec, required this.text, required this.onTap});

  final WallpaperSpec spec;
  final WallpaperText? text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: RedaColors.gold.withValues(alpha: 0.25)),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: CustomPaint(
                  painter: WallpaperPainter(spec: spec, text: text),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            spec.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: RedaColors.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// معاينة خلفية بالحجم الكامل مع زرار الحفظ.
class WallpaperPreviewScreen extends StatefulWidget {
  const WallpaperPreviewScreen({
    super.key,
    required this.spec,
    this.text,
    this.platform,
    this.renderer = const WallpaperRenderer(),
  });

  final WallpaperSpec spec;
  final WallpaperText? text;
  final WallpaperPlatform? platform;
  final WallpaperRenderer renderer;

  @override
  State<WallpaperPreviewScreen> createState() => _WallpaperPreviewScreenState();
}

class _WallpaperPreviewScreenState extends State<WallpaperPreviewScreen> {
  late final WallpaperPlatform _platform = widget.platform ?? const MethodChannelWallpaperPlatform();
  bool _saving = false;
  String? _savedPath;
  String? _error;

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final Uint8List bytes = await widget.renderer.renderPng(widget.spec, text: widget.text);
      final String fileName =
          'reda-${widget.spec.id}-${DateTime.now().millisecondsSinceEpoch}.png';
      final String path = await _platform.savePng(bytes: bytes, fileName: fileName);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _savedPath = path;
      });
    } on WallpaperException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } on WallpaperRenderException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'حصل خطأ وإحنا بنحفظ الصورة. جرّب تاني.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: widget.spec.title,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: <Widget>[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 470),
              child: AspectRatio(
                aspectRatio: 9 / 19.5,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: RedaColors.gold.withValues(alpha: 0.3)),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: CustomPaint(
                      painter: WallpaperPainter(spec: widget.spec, text: widget.text),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            widget.spec.caption,
            textAlign: TextAlign.center,
            style: const TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
          ),
          const SizedBox(height: 16),
          GoldButton(
            label: _saving ? 'بتتحفظ…' : 'حفظ في صور الموبايل',
            icon: Icons.download_rounded,
            onTap: _saving ? null : _save,
          ),
          if (_savedPath != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'اتحفظت في: $_savedPath',
                textAlign: TextAlign.center,
                style: const TextStyle(color: RedaColors.success, fontSize: 12.5, height: 1.8),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: RedaColors.danger, fontSize: 12.5, height: 1.8),
              ),
            ),
        ],
      ),
    );
  }
}
