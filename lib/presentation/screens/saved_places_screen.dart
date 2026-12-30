import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../domain/entities/saved_place.dart';
import '../../l10n/tr.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

class SavedPlacesScreen extends ConsumerStatefulWidget {
  final String? initialSharedText;
  final bool pickMode;

  const SavedPlacesScreen({
    super.key,
    this.initialSharedText,
    this.pickMode = false,
  });

  @override
  ConsumerState<SavedPlacesScreen> createState() => _SavedPlacesScreenState();
}

class _SavedPlacesScreenState extends ConsumerState<SavedPlacesScreen> {
  final _nameCtrl = TextEditingController();
  final _linkCtrl = TextEditingController();
  List<SavedPlace> _places = const [];
  bool _loading = true;
  bool _resolving = false;
  bool _gettingGps = false;
  bool _hasFgPerm = false;
  bool _hasBgPerm = false;
  double? _parsedLat;
  double? _parsedLng;
  int _radiusMeters = 150;
  String? _editingId;

  static const _quickNames = ['البيت', 'العمل', 'سبورتنج', 'النادي', 'المسجد'];

  @override
  void initState() {
    super.initState();
    _init();
    if (widget.initialSharedText != null &&
        widget.initialSharedText!.trim().isNotEmpty) {
      _linkCtrl.text = widget.initialSharedText!.trim();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _parseLink(widget.initialSharedText!.trim());
      });
    }
  }

  Future<void> _init() async {
    final places = await SavedPlacesService.loadPlaces();
    final perms =
        await ref.read(nativeAlarmChannelProvider).hasLocationPermission();
    if (!mounted) return;
    setState(() {
      _places = places;
      _hasFgPerm = perms.foreground;
      _hasBgPerm = perms.background;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _linkCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshPerms() async {
    final perms =
        await ref.read(nativeAlarmChannelProvider).hasLocationPermission();
    if (!mounted) return;
    setState(() {
      _hasFgPerm = perms.foreground;
      _hasBgPerm = perms.background;
    });
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _gettingGps = true);
    final native = ref.read(nativeAlarmChannelProvider);
    final loc = await native.getCurrentLocation();
    await _refreshPerms();
    if (!mounted) return;
    setState(() => _gettingGps = false);
    if (loc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Could not read current location. Make sure Location permission & GPS are enabled.',
              'تعذر قراءة الموقع الحالي. تأكد من تفعيل صلاحية الموقع وGPS.',
            ),
          ),
        ),
      );
      return;
    }
    setState(() {
      _parsedLat = loc.lat;
      _parsedLng = loc.lng;
      _linkCtrl.text =
          '${loc.lat.toStringAsFixed(6)}, ${loc.lng.toStringAsFixed(6)}';
    });
  }

  Future<void> _parseLink(String raw) async {
    if (raw.trim().isEmpty) return;
    setState(() => _resolving = true);
    final coords = await SavedPlacesService.resolveCoordinates(raw);
    if (!mounted) return;
    setState(() => _resolving = false);
    if (coords == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'No coordinates found in this link/text. Share a pin from Google Maps or paste "lat, lng".',
              'لم يتم العثور على إحداثيات. شارك نقطة من Google Maps أو الصق "lat, lng".',
            ),
          ),
        ),
      );
      return;
    }
    setState(() {
      _parsedLat = coords.$1;
      _parsedLng = coords.$2;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr(
            'Coordinates ready: ${coords.$1.toStringAsFixed(5)}, ${coords.$2.toStringAsFixed(5)}',
            'تم استخراج الإحداثيات: ${coords.$1.toStringAsFixed(5)}, ${coords.$2.toStringAsFixed(5)}',
          ),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _savePlace() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr('Please enter a place name', 'من فضلك اكتب اسم المكان'),
          ),
        ),
      );
      return;
    }
    if (_parsedLat == null || _parsedLng == null) {
      if (_linkCtrl.text.trim().isNotEmpty) {
        await _parseLink(_linkCtrl.text.trim());
      }
    }
    if (_parsedLat == null || _parsedLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Select current location or paste a Google Maps link first',
              'اضغط «موقعي الحالي» أو الصق رابط Google Maps أولاً',
            ),
          ),
        ),
      );
      return;
    }

    final place = SavedPlace(
      id: _editingId ?? const Uuid().v4(),
      name: name,
      lat: _parsedLat!,
      lng: _parsedLng!,
      radiusMeters: _radiusMeters,
      createdAtUtc: DateTime.now().toUtc(),
    );
    final updated = await SavedPlacesService.upsertPlace(place);
    if (!mounted) return;
    setState(() {
      _places = updated;
      _editingId = null;
      _nameCtrl.clear();
      _linkCtrl.clear();
      _parsedLat = null;
      _parsedLng = null;
      _radiusMeters = 150;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.tr('Saved "${place.name}" ✓', 'تم حفظ «${place.name}» ✓'),
        ),
      ),
    );
    if (widget.pickMode) {
      Navigator.of(context).pop(place);
    }
  }

  Future<void> _deletePlace(SavedPlace place) async {
    final updated = await SavedPlacesService.deletePlace(place.id);
    if (!mounted) return;
    setState(() => _places = updated);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        flexibleSpace: AppTheme.appBarFlexibleSpaceOf(context),
        title: Text(context.tr('Saved Places', 'الأماكن المحفوظة')),
      ),
      body: AppTheme.wrapBodyWithGradient(
        context,
        _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
                children: [
                  if (!_hasFgPerm || !_hasBgPerm)
                    Card(
                      color: const Color(0xFFFEF3C7),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              !_hasFgPerm
                                  ? context.tr(
                                      'Location permission is required for location alarms.',
                                      'صلاحية الموقع مطلوبة لمنبهات المكان.',
                                    )
                                  : context.tr(
                                      'Enable "Allow all the time" location so alarms trigger when the app is closed.',
                                      'فعّل صلاحية «السماح دائماً» للموقع لتعمل المنبهات والتطبيق مغلق.',
                                    ),
                              style: const TextStyle(
                                color: Color(0xFF92400E),
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 8),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                await ref
                                    .read(nativeAlarmChannelProvider)
                                    .requestLocationPermission(
                                      background: _hasFgPerm,
                                    );
                                await Future.delayed(
                                  const Duration(milliseconds: 600),
                                );
                                await _refreshPerms();
                              },
                              icon: const Icon(Icons.my_location_rounded,
                                  size: 18),
                              label: Text(
                                context.tr('Grant Permission', 'منح الصلاحية'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _editingId == null
                                ? context.tr(
                                    'Add a Place (No API key needed)',
                                    'إضافة مكان جديد (بدون مفاتيح API)',
                                  )
                                : context.tr('Edit Place', 'تعديل المكان'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.tr(
                              'Tip: In Google Maps, tap Share on any pin → choose U3m Alarm.',
                              'نصيحة: من داخل Google Maps اضغط مشاركة (Share) على أي نقطة واختر U3m Alarm.',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _quickNames
                                .map(
                                  (label) => ActionChip(
                                    label: Text(label),
                                    onPressed: () => setState(
                                      () => _nameCtrl.text = label,
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _nameCtrl,
                            decoration: InputDecoration(
                              labelText: context.tr(
                                'Place name (e.g. Home, Work, Sporting)',
                                'اسم المكان (مثال: البيت، العمل، سبورتنج)',
                              ),
                              prefixIcon:
                                  const Icon(Icons.label_outline_rounded),
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _linkCtrl,
                                  decoration: InputDecoration(
                                    labelText: context.tr(
                                      'Google Maps link or lat, lng',
                                      'رابط Google Maps أو إحداثيات',
                                    ),
                                    prefixIcon: const Icon(Icons.link_rounded),
                                    border: const OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: context.tr('Extract', 'استخراج'),
                                onPressed: _resolving
                                    ? null
                                    : () => _parseLink(_linkCtrl.text),
                                icon: _resolving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.search_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed:
                                _gettingGps ? null : _useCurrentLocation,
                            icon: _gettingGps
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.my_location_rounded),
                            label: Text(
                              context.tr(
                                'Use my current location',
                                'حفظ موقعي الحالي',
                              ),
                            ),
                          ),
                          if (_parsedLat != null && _parsedLng != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              '📍 ${_parsedLat!.toStringAsFixed(5)}, ${_parsedLng!.toStringAsFixed(5)}',
                              style: TextStyle(
                                color: cs.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Text(
                            '${context.tr('Radius', 'نصف القطر')}: $_radiusMeters ${context.tr('m', 'م')}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            children: [100, 150, 250, 300]
                                .map(
                                  (r) => ChoiceChip(
                                    label: Text('$r${context.tr('m', 'م')}'),
                                    selected: _radiusMeters == r,
                                    onSelected: (_) =>
                                        setState(() => _radiusMeters = r),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _savePlace,
                              icon: const Icon(Icons.save_rounded),
                              label: Text(
                                _editingId == null
                                    ? context.tr('Save Place', 'حفظ المكان')
                                    : context.tr('Update Place', 'تحديث المكان'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.tr('Your Saved Places', 'أماكنك المحفوظة'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (_places.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          context.tr(
                            'No saved places yet.',
                            'لا توجد أماكن محفوظة بعد.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    ..._places.map(
                      (p) => Card(
                        child: ListTile(
                          leading: Icon(
                            Icons.location_on_rounded,
                            color: cs.primary,
                          ),
                          title: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${p.lat.toStringAsFixed(5)}, ${p.lng.toStringAsFixed(5)} • ${p.radiusMeters}${context.tr('m', 'م')}',
                          ),
                          onTap: widget.pickMode
                              ? () => Navigator.of(context).pop(p)
                              : null,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () {
                                  setState(() {
                                    _editingId = p.id;
                                    _nameCtrl.text = p.name;
                                    _parsedLat = p.lat;
                                    _parsedLng = p.lng;
                                    _radiusMeters = p.radiusMeters;
                                    _linkCtrl.text =
                                        '${p.lat.toStringAsFixed(6)}, ${p.lng.toStringAsFixed(6)}';
                                  });
                                },
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 20,
                                  color: Color(0xFFDC2626),
                                ),
                                onPressed: () => _deletePlace(p),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
