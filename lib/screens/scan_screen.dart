import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../models/book.dart';
import '../models/scan_result.dart';
import '../providers/scan_provider.dart';
import '../services/books_service.dart';
import '../services/cover_text_service.dart';
import '../services/gemini_service.dart';
import '../services/image_upload_service.dart';
import '../widgets/book_cover.dart';

/// Identifies a book from its barcode or its cover. The chosen book is
/// returned to the previous screen, which fills in the listing form.
class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ScanProvider>(
      create: (ctx) => ScanProvider(
        ctx.read<BooksService>(),
        ctx.read<CoverTextService>(),
        ctx.read<GeminiService>(),
      ),
      child: const _ScanView(),
    );
  }
}

enum _Mode { barcode, cover }

class _ScanView extends StatefulWidget {
  const _ScanView();

  @override
  State<_ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends State<_ScanView> {
  _Mode _mode = _Mode.barcode;
  bool _scanEnabled = true;
  XFile? _lastPhoto; // the cover photo the book was found from
  final _isbnCtrl = TextEditingController();
  final _textCtrl = TextEditingController();

  @override
  void dispose() {
    _isbnCtrl.dispose();
    _textCtrl.dispose();
    super.dispose();
  }

  void _setMode(_Mode mode) {
    context.read<ScanProvider>().clear();
    setState(() {
      _mode = mode;
      _scanEnabled = true;
      _lastPhoto = null;
    });
  }

  void _onCode(String raw) {
    final isbn = cleanIsbn(raw);
    if (isbn == null) return; // not a book barcode, or a misread: keep scanning
    setState(() => _scanEnabled = false);
    _isbnCtrl.text = isbn;
    context.read<ScanProvider>().lookupIsbn(isbn);
  }

  void _lookupTyped() {
    FocusScope.of(context).unfocus();
    final isbn = cleanIsbn(_isbnCtrl.text);
    final provider = context.read<ScanProvider>();
    if (isbn == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That is not a valid ISBN. Check the digits.')),
      );
      return;
    }
    setState(() => _scanEnabled = false);
    provider.lookupIsbn(isbn);
  }

  Future<void> _photo(ImageSource source) async {
    final provider = context.read<ScanProvider>();
    final images = context.read<ImageUploadService>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await images.pick(source);
      if (file == null) return;
      _lastPhoto = file;
      await provider.readCover(file.path);
      _textCtrl.text = provider.ocrText;
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the camera or gallery.')),
      );
    }
  }

  void _searchTyped() {
    FocusScope.of(context).unfocus();
    context.read<ScanProvider>().searchText(_textCtrl.text);
  }

  /// The book the user confirmed. If it was found from a cover photo, the photo
  /// goes back too, so it can be used as a listing photo.
  void _choose(Book book) {
    Navigator.pop(
      context,
      ScanResult(book, coverPhoto: _mode == _Mode.cover ? _lastPhoto : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan a book')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<_Mode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: _Mode.barcode,
                      icon: Icon(Icons.qr_code_scanner),
                      label: Text('Barcode'),
                    ),
                    ButtonSegment(
                      value: _Mode.cover,
                      icon: Icon(Icons.photo_camera_outlined),
                      label: Text('Cover'),
                    ),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => _setMode(s.first),
                ),
                const SizedBox(height: 16),
                if (_mode == _Mode.barcode) ..._barcodePart() else ..._coverPart(),
                const SizedBox(height: 16),
                _Results(onChoose: _choose),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _barcodePart() {
    return [
      if (_scanEnabled)
        _BarcodeView(onCode: _onCode)
      else
        OutlinedButton.icon(
          icon: const Icon(Icons.refresh),
          label: const Text('Scan another barcode'),
          onPressed: () {
            context.read<ScanProvider>().clear();
            setState(() => _scanEnabled = true);
          },
        ),
      const SizedBox(height: 8),
      Text(
        'Point the camera at the barcode on the back cover.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              controller: _isbnCtrl,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _lookupTyped(),
              decoration: const InputDecoration(labelText: 'Or type the ISBN'),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: FilledButton(onPressed: _lookupTyped, child: const Text('Look up')),
          ),
        ],
      ),
    ];
  }

  List<Widget> _coverPart() {
    return [
      Text(
        'Take a clear photo of the front cover. Gemini AI looks at the picture to find the '
        'book, so the photo is sent to Google. If Gemini is not available, the text is read '
        'on your phone instead.',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.photo_camera),
              label: const Text('Take photo'),
              onPressed: () => _photo(ImageSource.camera),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.photo_library),
              label: const Text('Gallery'),
              onPressed: () => _photo(ImageSource.gallery),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _textCtrl,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _searchTyped(),
        decoration: InputDecoration(
          labelText: 'Text found on the cover (you can edit it)',
          suffixIcon: IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search),
            onPressed: _searchTyped,
          ),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'Reading on the phone works for English (Latin letters) only. For other languages, '
        'rely on Gemini or type the title.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }
}

/// Live camera that looks for a book barcode.
class _BarcodeView extends StatefulWidget {
  const _BarcodeView({required this.onCode});

  final ValueChanged<String> onCode;

  @override
  State<_BarcodeView> createState() => _BarcodeViewState();
}

class _BarcodeViewState extends State<_BarcodeView> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 260,
        child: MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            for (final barcode in capture.barcodes) {
              final value = barcode.rawValue;
              if (value != null) {
                widget.onCode(value);
                break;
              }
            }
          },
        ),
      ),
    );
  }
}

/// Loading, error, empty and result states shared by both modes.
class _Results extends StatelessWidget {
  const _Results({required this.onChoose});

  final ValueChanged<Book> onChoose;

  @override
  Widget build(BuildContext context) {
    final scan = context.watch<ScanProvider>();

    if (scan.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (scan.error != null) {
      return Text(scan.error!, textAlign: TextAlign.center);
    }
    if (scan.searched && scan.candidates.isEmpty) {
      return const Text(
        'No book was found. You can go back and fill in the details yourself.',
        textAlign: TextAlign.center,
      );
    }
    if (scan.candidates.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (scan.source != null) ...[
          Text(scan.source!, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
        ],
        Text('Is this your book? Tap it to use it.',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final book in scan.candidates)
          _CandidateTile(key: ValueKey(book.id), book: book, onTap: () => onChoose(book)),
      ],
    );
  }
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({super.key, required this.book, required this.onTap});

  final Book book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              BookCover(url: book.thumbnailUrl, width: 52, height: 76),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleSmall),
                    Text(book.authorsText,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall),
                    if (book.publisher != null || book.publishedDate != null)
                      Text(
                        [
                          if (book.publisher != null) book.publisher!,
                          if (book.publishedDate != null) book.publishedDate!.split('-').first,
                        ].join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall,
                      ),
                  ],
                ),
              ),
              const Icon(Icons.check_circle_outline),
            ],
          ),
        ),
      ),
    );
  }
}
