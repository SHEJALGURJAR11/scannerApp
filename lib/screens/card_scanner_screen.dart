import 'dart:io';

import 'package:flutter/material.dart';

import '../models/card_details.dart';
import '../parsers/card_parser.dart';
import '../services/ocr_service.dart';
import '../theme/app_theme.dart';
import '../utils/image_picker_helper.dart';
import '../utils/image_source.dart';
import '../widgets/detail_row.dart';
import '../widgets/image_preview.dart';
import '../widgets/loading_overlay.dart';
import '../widgets/status_banner.dart';

class CardScannerScreen extends StatefulWidget {
  const CardScannerScreen({super.key});

  @override
  State<CardScannerScreen> createState() => _CardScannerScreenState();
}

class _CardScannerScreenState extends State<CardScannerScreen> {
  final _ocrService = OcrService();
  final _imageHelper = ImagePickerHelper();

  File? _imageFile;
  CardDetails? _result;
  bool _isProcessing = false;
  String? _lastRawText;

  @override
  void dispose() {
    _ocrService.dispose();
    super.dispose();
  }

  Future<void> _capture(ImageSourceChoice source) async {
    final file = source == ImageSourceChoice.camera
        ? await _imageHelper.pickFromCamera(context)
        : await _imageHelper.pickFromGallery(context);

    if (file == null || !mounted) return;
    await _processImage(file);
  }

  Future<void> _processImage(File file) async {
    setState(() {
      _isProcessing = true;
      _imageFile = file;
      _result = null;
    });

    try {
      final rawText = await _ocrService.recognizeFromFile(file);
      _lastRawText = rawText;
      final parsed = parseCard(rawText);

      if (!mounted) return;
      setState(() {
        _result = parsed;
        _isProcessing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _result = CardDetails(errorMessage: 'OCR failed: ${e.toString()}');
      });
    }
  }

  void _reset() {
    setState(() {
      _imageFile = null;
      _result = null;
      _lastRawText = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Card Scanner'),
        actions: [
          if (_imageFile != null)
            IconButton(
              onPressed: _reset,
              icon: const Icon(Icons.refresh),
              tooltip: 'Reset',
            ),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ImagePreview(imageFile: _imageFile, height: 220),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isProcessing
                            ? null
                            : () => _capture(ImageSourceChoice.camera),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Camera'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isProcessing
                            ? null
                            : () => _capture(ImageSourceChoice.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Gallery'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _buildResults(),
              ],
            ),
          ),
          if (_isProcessing) const LoadingOverlay(message: 'Scanning card...'),
        ],
      ),
    );
  }

  Widget _buildResults() {
    if (_result == null && _imageFile == null) {
      return const StatusBanner(
        type: BannerType.info,
        message: 'Point your camera at a card or upload a clear photo.',
      );
    }

    if (_result == null) {
      return const SizedBox.shrink();
    }

    final result = _result!;

    if (!result.hasAnyData) {
      return StatusBanner(
        type: BannerType.error,
        message: result.errorMessage ?? 'No card data found.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Extracted Details',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                DetailRow(
                  label: 'Card Number (masked)',
                  value: result.maskedCardNumber,
                  icon: Icons.credit_card,
                  highlight: true,
                  isMasked: true,
                ),
                const Divider(height: 24),
                DetailRow(
                  label: 'Expiry Date',
                  value: result.expiryDate ?? 'Not detected',
                  icon: Icons.calendar_today_outlined,
                ),
                const Divider(height: 24),
                DetailRow(
                  label: 'Card Holder',
                  value: result.cardHolderName ?? 'Not detected',
                  icon: Icons.person_outline,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (result.isValid)
          const StatusBanner(
            type: BannerType.success,
            message: 'Card number passed Luhn validation.',
          )
        else if (result.cardNumber != null)
          StatusBanner(
            type: BannerType.warning,
            message: result.errorMessage ?? 'Card number could not be validated.',
          )
        else
          const StatusBanner(
            type: BannerType.warning,
            message: 'Card number not detected. Other fields may still be correct.',
          ),
        if (_lastRawText != null && _lastRawText!.isNotEmpty) ...[
          const SizedBox(height: 16),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text(
              'OCR Debug (raw text)',
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
            ),
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Text(
                  _lastRawText!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontFamily: 'monospace',
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
