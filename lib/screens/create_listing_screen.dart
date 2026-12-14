import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/scan_result.dart';
import '../models/listing.dart';
import '../providers/listing_provider.dart';
import '../routes.dart';
import '../services/image_upload_service.dart';

class CreateListingScreen extends StatefulWidget {
  const CreateListingScreen({super.key, required this.seller});

  final AppUser seller;

  @override
  State<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends State<CreateListingScreen> {
  static const _maxPhotos = 3;

  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _authorCtrl = TextEditingController();
  final _editionCtrl = TextEditingController();
  final _isbnCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _condition = 'good';
  final List<XFile> _photos = [];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _authorCtrl.dispose();
    _editionCtrl.dispose();
    _isbnCtrl.dispose();
    _priceCtrl.dispose();
    _areaCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  String _clip(String text, int max) => text.length > max ? text.substring(0, max) : text;

  /// Scan a barcode or cover, then fill in the form from the chosen book.
  Future<void> _scan() async {
    final messenger = ScaffoldMessenger.of(context);
    final scanned = await Navigator.pushNamed(context, AppRoutes.scanBook);
    if (scanned is! ScanResult || !mounted) return;
    final result = scanned.book;
    var photoAdded = false;

    setState(() {
      _titleCtrl.text = _clip(result.title, 120);
      _authorCtrl.text = _clip(result.authors.join(', '), 80);
      if (result.isbn != null) _isbnCtrl.text = result.isbn!;
      final edition = [
        if (result.publisher != null) result.publisher!,
        if (result.publishedDate != null) result.publishedDate!.split('-').first,
      ].join(', ');
      if (edition.isNotEmpty) _editionCtrl.text = _clip(edition, 60);

      // The cover photo that identified the book is also a good listing photo.
      final photo = scanned.coverPhoto;
      if (photo != null &&
          _photos.length < _maxPhotos &&
          !_photos.any((p) => p.path == photo.path)) {
        _photos.add(photo);
        photoAdded = true;
      }
    });
    messenger.showSnackBar(
      SnackBar(
        content: Text(photoAdded
            ? 'Details filled in and your cover photo was added. Check them, and add more photos if you like.'
            : 'Details filled in. Check them, then add photos of your own copy.'),
      ),
    );
  }

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    final images = context.read<ImageUploadService>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await images.pick(source);
      if (file != null && mounted) setState(() => _photos.add(file));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the camera or gallery.')),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    if (_photos.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Add at least one photo.')));
      return;
    }
    FocusScope.of(context).unfocus();

    String? orNull(TextEditingController c) {
      final t = c.text.trim();
      return t.isEmpty ? null : t;
    }

    final provider = context.read<ListingProvider>();
    final navigator = Navigator.of(context);
    final isbn = _isbnCtrl.text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

    final ok = await provider.createListing(
      sellerId: widget.seller.uid,
      sellerName: widget.seller.displayName,
      title: _titleCtrl.text.trim(),
      author: _authorCtrl.text.trim(),
      edition: orNull(_editionCtrl),
      isbn: isbn.isEmpty ? null : isbn,
      condition: _condition,
      price: double.parse(_priceCtrl.text.trim().replaceAll(',', '.')),
      area: _areaCtrl.text.trim(),
      description: orNull(_descCtrl),
      photos: _photos,
    );

    if (ok) {
      messenger.showSnackBar(const SnackBar(content: Text('Listing published')));
      navigator.pop();
    } else {
      messenger.showSnackBar(SnackBar(content: Text(provider.error ?? 'Could not publish.')));
    }
  }

  String? _required(String? v, int max, String label) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Enter the $label';
    if (t.length > max) return 'Keep it under $max characters';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ListingProvider>();
    final busy = provider.isBusy;

    return PopScope(
      canPop: !busy, // do not leave while photos are uploading
      child: Scaffold(
        appBar: AppBar(title: const Text('Sell a book')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Scan barcode or cover to fill in details'),
                      onPressed: busy ? null : _scan,
                    ),
                    const SizedBox(height: 20),
                    Text('Photos (up to $_maxPhotos)',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 100,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (var i = 0; i < _photos.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.file(
                                      File(_photos[i].path),
                                      width: 80,
                                      height: 100,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: InkWell(
                                      onTap: busy ? null : () => setState(() => _photos.removeAt(i)),
                                      child: const CircleAvatar(
                                        radius: 11,
                                        child: Icon(Icons.close, size: 14),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (_photos.length < _maxPhotos)
                            OutlinedButton(
                              onPressed: busy ? null : _addPhoto,
                              child: const SizedBox(
                                width: 56,
                                child: Icon(Icons.add_a_photo),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _titleCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Title'),
                      validator: (v) => _required(v, 120, 'title'),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _authorCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Author'),
                      validator: (v) => _required(v, 80, 'author'),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _editionCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Edition (optional)'),
                      validator: (v) =>
                          (v ?? '').trim().length > 60 ? 'Keep it under 60 characters' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _isbnCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'ISBN (optional)'),
                      validator: (v) {
                        final t = (v ?? '').replaceAll(RegExp(r'[\s-]'), '');
                        if (t.isEmpty) return null;
                        return RegExp(r'^(\d{13}|\d{9}[\dXx])$').hasMatch(t)
                            ? null
                            : 'An ISBN has 10 or 13 digits';
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _condition,
                      decoration: const InputDecoration(labelText: 'Condition'),
                      items: [
                        for (final c in ListingCondition.values)
                          DropdownMenuItem(value: c, child: Text(ListingCondition.label(c))),
                      ],
                      onChanged: (v) => setState(() => _condition = v ?? 'good'),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Price (EGP)'),
                      validator: (v) {
                        final p = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                        if (p == null) return 'Enter a valid price';
                        if (p < 0) return 'Price cannot be negative';
                        if (p > 100000) return 'Price is too high';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _areaCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Area',
                        helperText: 'Approximate area only, e.g. Shorouk, Cairo. No exact address.',
                        helperMaxLines: 2,
                      ),
                      validator: (v) => _required(v, 80, 'area'),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descCtrl,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 500,
                      decoration: const InputDecoration(
                        labelText: 'Description (optional)',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: busy ? null : _submit,
                      child: busy
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                                ),
                                const SizedBox(width: 12),
                                Flexible(child: Text(provider.status ?? 'Working...')),
                              ],
                            )
                          : const Text('Publish listing'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
