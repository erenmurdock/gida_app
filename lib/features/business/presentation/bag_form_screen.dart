import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/utils/clock.dart';
import '../../../core/widgets/error_retry.dart';
import '../../../core/widgets/form_decoration.dart';
import '../../bag/domain/bag.dart';
import '../../profile/presentation/widgets/subpage_scaffold.dart';
import '../data/business_bag_repository.dart';
import '../domain/bag_draft.dart';
import '../domain/bag_write_exception.dart';
import 'providers/business_panel_providers.dart';
import 'widgets/bag_form/copy_yesterday_button.dart';
import 'widgets/bag_form/pickup_time_fields.dart';
import 'widgets/bag_form/price_fields.dart';
import 'widgets/bag_form/publish_bar.dart';
import 'widgets/bag_form/quantity_card.dart';
import 'widgets/form_label.dart';
import 'widgets/select_chip.dart';

/// Bugünkü paketi aç veya düzenle (tasarım: design/paket_ac.png).
class BagFormScreen extends ConsumerWidget {
  const BagFormScreen({super.key, this.editing = false});

  final bool editing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = editing ? 'Paketi düzenle' : 'Bugünkü paketi aç';
    if (!editing) return _BagForm(title: title, bag: null);

    return ref
        .watch(todayBagProvider)
        .when(
          loading: () => SubpageScaffold(
            title: title,
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => SubpageScaffold(
            title: title,
            body: Center(
              child: ErrorRetry(
                message: 'Paket yüklenemedi.',
                onRetry: () => ref.invalidate(todayBagProvider),
              ),
            ),
          ),
          data: (bag) => bag == null
              ? SubpageScaffold(
                  title: title,
                  body: const Center(child: Text('Bugün paket yok.')),
                )
              : _BagForm(title: title, bag: bag),
        );
  }
}

class _BagForm extends ConsumerStatefulWidget {
  const _BagForm({required this.title, required this.bag});

  final String title;

  /// Düzenlenen paket; yeni paket açılıyorsa `null`.
  final Bag? bag;

  @override
  ConsumerState<_BagForm> createState() => _BagFormState();
}

class _BagFormState extends ConsumerState<_BagForm> {
  final _description = TextEditingController();
  final _originalPrice = TextEditingController();
  final _price = TextEditingController();
  late BagDraft _draft;
  bool _showErrors = false;
  bool _saving = false;
  bool _copying = false;

  bool get _editing => widget.bag != null;
  int get _soldCount => widget.bag?.soldCount ?? 0;

  /// Satış başladıysa fiyat ve teslim saatleri değiştirilemez (sunucu GB011).
  bool get _locked => _soldCount > 0;

  @override
  void initState() {
    super.initState();
    final bag = widget.bag;
    _apply(bag != null ? BagDraft.fromBag(bag) : _defaultDraft());
  }

  /// Yeni paket: 19:00–20:00; o saat geçtiyse bir sonraki tam saatten
  /// itibaren bir saat.
  BagDraft _defaultDraft() {
    final now = ref.read(clockProvider)();
    var start = DateTime(now.year, now.month, now.day, 19);
    if (!now.isBefore(start.subtract(const Duration(hours: 1)))) {
      start = DateTime(now.year, now.month, now.day, now.hour + 1);
    }
    return BagDraft(
      description: '',
      quantity: 3,
      originalPrice: null,
      price: null,
      pickupStart: start,
      pickupEnd: start.add(const Duration(hours: 1)),
    );
  }

  static String _priceText(double? value) {
    if (value == null) return '';
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2).replaceAll('.', ',');
  }

  /// Taslağı forma yazar (açılışta ve dünkü paketi kopyalayınca).
  void _apply(BagDraft draft) {
    _draft = draft;
    _description.text = draft.description;
    _originalPrice.text = _priceText(draft.originalPrice);
    _price.text = _priceText(draft.price);
  }

  void _syncFromFields() => setState(() {
    _draft = _draft.copyWith(
      description: _description.text,
      originalPrice: () => PriceFields.parse(_originalPrice.text),
      price: () => PriceFields.parse(_price.text),
    );
  });

  DateTime _onDay(DateTime day, TimeOfDay time) =>
      DateTime(day.year, day.month, day.day, time.hour, time.minute);

  @override
  void dispose() {
    _description.dispose();
    _originalPrice.dispose();
    _price.dispose();
    super.dispose();
  }

  void _showMessage(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _copyYesterday() async {
    final businessId = ref.read(activeBusinessIdProvider);
    if (businessId == null) return;
    setState(() => _copying = true);
    try {
      final draft = await ref
          .read(businessBagActionsProvider)
          .copyYesterday(businessId);
      if (!mounted) return;
      if (draft == null) {
        _showMessage('Dün açılmış bir paket yok.');
      } else {
        setState(() => _apply(draft));
      }
    } on Object {
      if (mounted) _showMessage('Dünkü paket alınamadı.');
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    _syncFromFields();
    final now = ref.read(clockProvider)();
    final errors = validateBagDraft(_draft, now: now, soldCount: _soldCount);
    if (!errors.isValid) {
      setState(() => _showErrors = true);
      return;
    }
    final businessId = ref.read(activeBusinessIdProvider);
    if (businessId == null) return;

    setState(() => _saving = true);
    final actions = ref.read(businessBagActionsProvider);
    try {
      final bag = widget.bag;
      if (bag == null) {
        await actions.publish(businessId, _draft);
      } else {
        await actions.update(bag.id, _draft);
      }
      if (!mounted) return;
      _showMessage(_editing ? 'Değişiklikler kaydedildi.' : 'Paketin yayında.');
      context.canPop() ? context.pop() : context.go(AppRoutes.business);
    } on BagDraftException {
      if (mounted) setState(() => _showErrors = true);
    } on Object catch (error) {
      if (mounted) {
        _showMessage(
          bagWriteErrorMessage(error, fallback: 'Kaydedilemedi. Tekrar dene.'),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final errors = _showErrors
        ? validateBagDraft(_draft, now: now, soldCount: _soldCount)
        : const BagDraftErrors();
    final followers = ref.watch(notifyFollowerCountProvider).value;
    final quantity = _draft.quantity;

    return SubpageScaffold(
      title: widget.title,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (!_editing) ...[
            CopyYesterdayButton(onPressed: _copyYesterday, loading: _copying),
            const SizedBox(height: 20),
          ],
          const FormLabel('Pakette genelde ne olur?'),
          TextField(
            controller: _description,
            onChanged: (_) => _syncFromFields(),
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: filledInputDecoration(
              hint: 'Ör. Günün ekmek ve poğaçaları.',
              helperText: 'İçerik sürprizdir, kesin ürün yazmana gerek yok.',
              errorText: errors.description,
            ),
          ),
          const SizedBox(height: 12),
          QuantityCard(
            value: quantity,
            min: _soldCount > 1 ? _soldCount : 1,
            soldCount: _soldCount,
            error: errors.quantity,
            onChanged: (value) =>
                setState(() => _draft = _draft.copyWith(quantity: value)),
          ),
          if (_locked)
            const FormNote(
              'Satış başladığı için fiyat ve teslim saatleri değiştirilemez.',
            ),
          const SizedBox(height: 20),
          PriceFields(
            originalPrice: _originalPrice,
            price: _price,
            discountPercent: _draft.discountPercent,
            onChanged: _syncFromFields,
            enabled: !_locked,
            originalPriceError: errors.originalPrice,
            priceError: errors.price,
          ),
          const SizedBox(height: 20),
          PickupTimeFields(
            start: _draft.pickupStart,
            end: _draft.pickupEnd,
            reservationDeadline: _draft.reservationDeadline,
            cancellationDeadline: _draft.cancellationDeadline,
            error: errors.time,
            enabled: !_locked,
            onStartChanged: (time) => setState(
              () => _draft = _draft.copyWith(
                pickupStart: _onDay(_draft.pickupStart, time),
              ),
            ),
            onEndChanged: (time) => setState(
              () => _draft = _draft.copyWith(
                pickupEnd: _onDay(_draft.pickupEnd, time),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const FormLabel('Etiketler', note: '(isteğe bağlı)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in BagTags.all)
                SelectChip(
                  label: BagTags.label(tag),
                  selected: _draft.tags.contains(tag),
                  onTap: () => setState(
                    () => _draft = _draft.copyWith(
                      tags: _draft.tags.contains(tag)
                          ? ({..._draft.tags}..remove(tag))
                          : {..._draft.tags, tag},
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      bottom: PublishBar(
        label: _editing ? 'Değişiklikleri kaydet' : '$quantity paketi yayınla',
        note: _editing || followers == null || followers == 0
            ? null
            : 'Seni favorileyen $followers kişiye bildirim gidecek',
        loading: _saving,
        onPressed: _submit,
      ),
    );
  }
}
