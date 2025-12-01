import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../components/app_drawer.dart';
import '../components/barcode_scanner.dart';
import '../components/loading_dialog.dart';
import '../components/error_dialog.dart';
import '../components/success_dialog.dart';
import '../components/confirm_dialog.dart';
import '../services/wss_service.dart';
import '../utils/shared_prefs.dart';
import '../utils/helpers.dart';
import '../models/wss_model.dart';

class ScanInPage extends StatefulWidget {
  const ScanInPage({super.key});

  @override
  State<ScanInPage> createState() => _ScanInPageState();
}

class _ScanInPageState extends State<ScanInPage> {
  final _tagController = TextEditingController();
  final _qtyController = TextEditingController();
  final _scrollController = ScrollController();

  // State
  TagDataModel? _tagData;
  WssPartModel? _wssPartData;
  bool _isLoading = false;
  bool _isWssValid = false;
  bool _showManualInput = false;
  bool _scannerActive = true;

  // Key untuk reset scanner
  final GlobalKey<State> _scannerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _checkUserLogin();
  }

  void _checkUserLogin() {
    final user = SharedPrefs.getUser();
    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ErrorDialog.show(
          context,
          title: 'Belum Login',
          message: 'Silakan isi NIK di halaman Profile terlebih dahulu.',
          onConfirm: () {
            Navigator.pushReplacementNamed(context, '/profile');
          },
        );
      });
    }
  }

  /// Handler ketika barcode berhasil di-scan
  void _onBarcodeScanned(String barcode) {
    // Vibrate feedback
    HapticFeedback.mediumImpact();

    // Set text dan auto fetch
    setState(() {
      _tagController.text = barcode;
      _scannerActive = false;
    });

    // Auto fetch data
    _getTagDetail(barcode);
  }

  /// Toggle manual input mode
  void _toggleManualInput() {
    setState(() {
      _showManualInput = !_showManualInput;
      if (_showManualInput) {
        _scannerActive = false;
      }
    });
  }

  /// Step 1: Get Tag Detail
  Future<void> _getTagDetail(String? idTagOk) async {
    final tagId = idTagOk ?? _tagController.text.trim();
    if (tagId.isEmpty) {
      ErrorDialog.show(context, message: 'ID Tag OK tidak boleh kosong');
      return;
    }

    setState(() {
      _isLoading = true;
      _tagData = null;
      _wssPartData = null;
      _isWssValid = false;
    });

    LoadingDialog.show(context, message: 'Mengambil data tag...');

    // Get tag data from IFPD
    final tagResponse = await WssService.getTagDetail(tagId);

    if (!mounted) return;

    if (tagResponse.success && tagResponse.data != null) {
      setState(() => _tagData = tagResponse.data);

      // Check if already scanned
      if (_tagData!.isAlreadyScanned) {
        LoadingDialog.hide(context);
        setState(() => _isLoading = false);

        final rescan = await ConfirmDialog.show(
          context,
          title: 'Tag Sudah Di-scan',
          message:
              'Tag ${_tagData!.idTagOk} sudah pernah di-scan pada:\n'
              '${Helpers.formatDateTime(_tagData!.scanInDate)}\n\n'
              'Apakah ingin scan tag lain?',
          confirmText: 'Scan Ulang',
          confirmColor: Colors.blue,
        );

        if (rescan == true) {
          _resetForm();
        }
        return;
      }

      // Step 2: Check if part is WSS
      await _checkPartWss(_tagData!.partNumber);
    } else {
      LoadingDialog.hide(context);
      setState(() => _isLoading = false);
      ErrorDialog.show(
        context,
        message: tagResponse.message,
        onConfirm: () {
          // Kembali ke scanner
          _resetForm();
        },
      );
    }
  }

  /// Step 2: Check if Part is WSS
  Future<void> _checkPartWss(String partNumber) async {
    final wssResponse = await WssService.checkPartWss(partNumber);

    if (!mounted) return;
    LoadingDialog.hide(context);
    setState(() => _isLoading = false);

    if (wssResponse.success && wssResponse.data != null) {
      setState(() {
        _wssPartData = wssResponse.data;
        _isWssValid = true;
        _qtyController.text = _tagData!.qty.toString();
      });

      // Scroll ke bawah untuk menampilkan form qty
      Future.delayed(const Duration(milliseconds: 300), () {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    } else {
      setState(() => _isWssValid = false);

      final retry = await ConfirmDialog.show(
        context,
        title: 'Bukan Part WSS',
        message: '${wssResponse.message}\n\nApakah ingin scan tag lain?',
        confirmText: 'Scan Lagi',
        confirmColor: Colors.blue,
      );

      if (retry == true) {
        _resetForm();
      }
    }
  }

  /// Step 3: Submit Scan In
  Future<void> _submitScanIn() async {
    if (_tagData == null || _wssPartData == null || !_isWssValid) {
      ErrorDialog.show(context, message: 'Data tidak lengkap');
      return;
    }

    final qty = int.tryParse(_qtyController.text.trim()) ?? 0;
    if (qty <= 0) {
      ErrorDialog.show(context, message: 'Qty harus lebih dari 0');
      return;
    }

    final user = SharedPrefs.getUser();
    if (user == null) {
      ErrorDialog.show(context, message: 'Silakan login terlebih dahulu');
      return;
    }

    // Konfirmasi sebelum submit
    final confirm = await ConfirmDialog.show(
      context,
      title: 'Konfirmasi Scan',
      message:
          'Part: ${_tagData!.partNumber}\n'
          'Qty: ${Helpers.formatNumber(qty)}\n'
          'Tag: ${_tagData!.idTagOk}\n\n'
          'Lanjutkan proses scan ?',
      confirmText: 'Ya, Simpan',
      confirmColor: Colors.green,
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    LoadingDialog.show(context, message: 'Menyimpan data...');

    final response = await WssService.scanIn(
      partWss: _tagData!.partNumber,
      qty: qty,
      nik: user.nik,
      deviceId: SharedPrefs.getDeviceId(),
      idTagOk: _tagData!.idTagOk,
    );

    if (!mounted) return;
    LoadingDialog.hide(context);
    setState(() => _isLoading = false);

    if (response.success && response.data != null) {
      final result = response.data!;

      // Vibrate success
      HapticFeedback.heavyImpact();

      await SuccessDialog.show(
        context,
        title: 'Scan Berhasil! ✓',
        message:
            'Part: ${result.partWss}\n'
            'Qty Ditambahkan: ${Helpers.formatNumber(result.qtyAdded)}\n'
            'Batch: ${result.batchNumber}\n'
            'Stok Terbaru: ${Helpers.formatNumber(result.newStock)}',
        onConfirm: _resetForm,
      );
    } else {
      ErrorDialog.show(context, message: response.message);
    }
  }

  /// Reset form dan aktifkan scanner kembali
  void _resetForm() {
    setState(() {
      _tagController.clear();
      _qtyController.clear();
      _tagData = null;
      _wssPartData = null;
      _isWssValid = false;
      _showManualInput = false;
      _scannerActive = true;
    });

    // Scroll ke atas
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan IFP WSS'),
        elevation: 0,
        actions: [
          if (_tagData != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _resetForm,
              tooltip: 'Scan Baru',
            ),
        ],
      ),
      drawer: const AppDrawer(currentRoute: '/scan-in'),
      body: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Scanner Section
            if (_tagData == null) ...[
              _buildScannerSection(),
              const SizedBox(height: 16),
            ],

            // Tag Info Card
            if (_tagData != null) ...[
              _buildScannedTagCard(),
              const SizedBox(height: 16),
            ],

            // WSS Info Card
            if (_wssPartData != null && _isWssValid) ...[
              _buildWssInfoCard(),
              const SizedBox(height: 16),
              _buildQtyInputCard(),
              const SizedBox(height: 24),
              _buildSubmitButton(),
              const SizedBox(height: 16),
              _buildScanNewButton(),
            ],
          ],
        ),
      ),
    );
  }

  /// Scanner Section dengan toggle manual input
  Widget _buildScannerSection() {
    return Column(
      children: [
        // Header
        Row(
          children: [
            Icon(Icons.qr_code_scanner, color: Colors.blue.shade700),
            const SizedBox(width: 8),
            const Text(
              'Scan Tag OK',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            // Toggle Scanner/Manual
            TextButton.icon(
              onPressed: _toggleManualInput,
              icon: Icon(
                _showManualInput ? Icons.qr_code_scanner : Icons.keyboard,
                size: 18,
              ),
              label: Text(_showManualInput ? 'Scan' : 'Manual'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Scanner atau Manual Input
        if (_showManualInput)
          _buildManualInputCard()
        else
          BarcodeScanner(
            key: _scannerKey,
            isActive: _scannerActive,
            onScanned: _onBarcodeScanned,
            onManualInput: _toggleManualInput,
          ),
      ],
    );
  }

  /// Manual Input Card
  Widget _buildManualInputCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.keyboard, color: Colors.orange.shade700),
                const SizedBox(width: 8),
                const Text(
                  'Input Manual',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Gunakan jika barcode tidak terbaca (sobek/blur)',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _tagController,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'ID Tag OK',
                hintText: 'Masukkan ID Tag OK...',
                prefixIcon: const Icon(Icons.tag),
                suffixIcon: _tagController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => _tagController.clear(),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              onSubmitted: (_) => _getTagDetail(null),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : () => _getTagDetail(null),
                icon: const Icon(Icons.search),
                label: const Text('Cari Tag'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Card menampilkan tag yang sudah di-scan
  Widget _buildScannedTagCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          // Header dengan status
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.qr_code_2, color: Colors.blue.shade700),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tag OK',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      Text(
                        _tagData!.idTagOk,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Helpers.getStatusColor(_tagData!.status),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _tagData!.status,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Detail Info
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDetailRow(
                  icon: Icons.inventory_2,
                  label: 'Part Number',
                  value: _tagData!.partNumber,
                  isBold: true,
                ),
                const Divider(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _buildDetailColumn(
                        icon: Icons.calendar_today,
                        label: 'Tanggal',
                        value: Helpers.formatDate(_tagData!.date),
                      ),
                    ),
                    Expanded(
                      child: _buildDetailColumn(
                        icon: Icons.access_time,
                        label: 'Shift',
                        value: 'Shift ${_tagData!.shift}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildDetailColumn(
                        icon: Icons.linear_scale,
                        label: 'Line',
                        value: _tagData!.lineId,
                      ),
                    ),
                    Expanded(
                      child: _buildDetailColumn(
                        icon: Icons.numbers,
                        label: 'Qty Tag',
                        value: Helpers.formatNumber(_tagData!.qty),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
    bool isBold = false,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey.shade600),
        const SizedBox(width: 12),
        Text('$label: ', style: TextStyle(color: Colors.grey.shade600)),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              fontSize: isBold ? 16 : 14,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailColumn({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade500),
        const SizedBox(width: 6),
        Flexible(
          // Tambahkan Flexible di sini
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                overflow: TextOverflow
                    .ellipsis, // Tambah ini untuk handle text panjang
                maxLines: 1,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWssInfoCard() {
    return Card(
      elevation: 2,
      color: Colors.green.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.check_circle, color: Colors.green.shade700),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Part WSS Valid ✓',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.green.shade700,
                      ),
                    ),
                    Text(
                      _wssPartData!.model ?? '-',
                      style: TextStyle(
                        color: Colors.green.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Stok Saat Ini', style: TextStyle(fontSize: 11)),
                    Text(
                      Helpers.formatNumber(_wssPartData!.currentStock),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildWssDetail(
                    'Customer',
                    _wssPartData!.customer ?? '-',
                  ),
                ),
                Expanded(
                  child: _buildWssDetail('Type', _wssPartData!.type ?? '-'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWssDetail(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildQtyInputCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.add_box, color: Colors.orange.shade700),
                const SizedBox(width: 8),
                const Text(
                  'Qty Scan',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Sesuaikan qty jika diperlukan',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _qtyController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.inventory_2),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      height: 56,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _submitScanIn,
        icon: const Icon(Icons.save, size: 24),
        label: const Text(
          'SIMPAN SCAN IFP WSS',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildScanNewButton() {
    return OutlinedButton.icon(
      onPressed: _resetForm,
      icon: const Icon(Icons.qr_code_scanner),
      label: const Text('Scan Tag Baru'),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  void dispose() {
    _tagController.dispose();
    _qtyController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}
