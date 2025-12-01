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

  TagDataModel? _tagData;
  WssPartModel? _wssPartData;
  bool _isLoading = false;
  bool _isWssValid = false;
  bool _useManualInput = false;
  bool _scannerActive = true;

  // Counter untuk force rebuild scanner
  int _scannerRebuildKey = 0;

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
          onConfirm: () => Navigator.pushReplacementNamed(context, '/profile'),
        );
      });
    }
  }

  void _onBarcodeScanned(String barcode) {
    HapticFeedback.mediumImpact();
    setState(() {
      _tagController.text = barcode;
      _scannerActive = false;
    });
    _fetchTagDetail(barcode);
  }

  void _toggleInputMode() {
    setState(() {
      _useManualInput = !_useManualInput;
      if (!_useManualInput) {
        _scannerActive = true;
        _scannerRebuildKey++;
      }
    });
  }

  Future<void> _fetchTagDetail(String? idTagOk) async {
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

    final tagResponse = await WssService.getTagDetail(tagId);
    if (!mounted) return;

    if (tagResponse.success && tagResponse.data != null) {
      setState(() => _tagData = tagResponse.data);

      if (_tagData!.isAlreadyScanned) {
        LoadingDialog.hide(context);
        setState(() => _isLoading = false);

        final rescan = await ConfirmDialog.show(
          context,
          title: 'Tag Sudah Di-scan',
          message:
              'Tag ${_tagData!.idTagOk} sudah pernah di-scan.\n\nScan tag lain?',
          confirmText: 'Scan Ulang',
          confirmColor: Colors.blue,
        );

        if (rescan == true) _resetForm();
        return;
      }

      await _checkPartWss(_tagData!.partNumber);
    } else {
      LoadingDialog.hide(context);
      setState(() => _isLoading = false);
      ErrorDialog.show(
        context,
        message: tagResponse.message,
        onConfirm: _resetForm,
      );
    }
  }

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

      Future.delayed(const Duration(milliseconds: 300), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } else {
      setState(() => _isWssValid = false);
      final retry = await ConfirmDialog.show(
        context,
        title: 'Bukan Part WSS',
        message: '${wssResponse.message}\n\nScan tag lain?',
        confirmText: 'Scan Lagi',
        confirmColor: Colors.blue,
      );
      if (retry == true) _resetForm();
    }
  }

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

    final confirm = await ConfirmDialog.show(
      context,
      title: 'Konfirmasi Scan',
      message:
          'Part: ${_tagData!.partNumber}\nQty: ${Helpers.formatNumber(qty)}\n\nLanjutkan?',
      confirmText: 'Ya, Simpan',
      confirmColor: Colors.green,
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    LoadingDialog.show(context, message: 'Menyimpan...');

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
      HapticFeedback.heavyImpact();
      final result = response.data!;

      await SuccessDialog.show(
        context,
        title: 'Berhasil! ✓',
        message:
            'Part: ${result.partWss}\n'
            'Qty: +${Helpers.formatNumber(result.qtyAdded)}\n'
            'Stok: ${Helpers.formatNumber(result.newStock)}',
        onConfirm: _resetForm,
      );
    } else {
      ErrorDialog.show(context, message: response.message);
    }
  }

  void _resetForm() {
    setState(() {
      _tagController.clear();
      _qtyController.clear();
      _tagData = null;
      _wssPartData = null;
      _isWssValid = false;
      _useManualInput = false;
      _scannerActive = true;
      _scannerRebuildKey++;
    });

    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan IFP WSS'),
        centerTitle: true,
        actions: [
          if (_tagData != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _resetForm,
              tooltip: 'Reset',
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
            // Step 1: Scanner / Manual Input
            if (_tagData == null) ...[
              _buildInputSection(),
              const SizedBox(height: 16),
            ],

            // Step 2: Tag Info
            if (_tagData != null) ...[
              _buildTagInfoCard(),
              const SizedBox(height: 12),
            ],

            // Step 3: WSS Info & Submit
            if (_wssPartData != null && _isWssValid) ...[
              _buildWssInfoCard(),
              const SizedBox(height: 12),
              _buildQtyCard(),
              const SizedBox(height: 20),
              _buildSubmitButton(),
              const SizedBox(height: 12),
              _buildResetButton(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInputSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Toggle Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              Icon(
                _useManualInput ? Icons.keyboard : Icons.qr_code_scanner,
                color: Colors.blue.shade700,
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                _useManualInput ? 'Input Manual' : 'Scan Barcode',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              // Toggle Button
              TextButton.icon(
                onPressed: _toggleInputMode,
                icon: Icon(
                  _useManualInput ? Icons.qr_code_scanner : Icons.keyboard,
                  size: 18,
                ),
                label: Text(
                  _useManualInput ? 'Gunakan Kamera' : 'Input Manual',
                  style: const TextStyle(fontSize: 13),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: Colors.blue.shade200),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // Content: Scanner atau Manual Input
        if (_useManualInput)
          _buildManualInputCard()
        else
          Column(
            children: [
              BarcodeScanner(
                key: ValueKey('scanner_$_scannerRebuildKey'),
                isActive: _scannerActive,
                onScanned: _onBarcodeScanned,
              ),
              const SizedBox(height: 8),
              Text(
                'Arahkan kamera ke barcode Tag OK',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildManualInputCard() {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masukkan ID Tag OK secara manual jika barcode tidak terbaca.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _tagController,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Contoh: MAJWLD2911250100772',
                prefixIcon: const Icon(Icons.tag),
                suffixIcon: _tagController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () {
                          _tagController.clear();
                          setState(() {});
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _fetchTagDetail(null),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : () => _fetchTagDetail(null),
                icon: const Icon(Icons.search, size: 20),
                label: const Text('Cari Tag'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTagInfoCard() {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.qr_code_2, color: Colors.blue.shade700, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tag OK',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      Text(
                        _tagData!.idTagOk,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.blue.shade700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Helpers.getStatusColor(_tagData!.status),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _tagData!.status,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Details
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _buildInfoRow(
                  'Part Number',
                  _tagData!.partNumber,
                  isBold: true,
                ),
                const Divider(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoItem(
                        'Tanggal',
                        Helpers.formatDate(_tagData!.date),
                      ),
                    ),
                    Expanded(
                      child: _buildInfoItem(
                        'Shift',
                        'Shift ${_tagData!.shift}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _buildInfoItem('Line', _tagData!.lineId)),
                    Expanded(
                      child: _buildInfoItem(
                        'Qty Tag',
                        Helpers.formatNumber(_tagData!.qty),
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

  Widget _buildWssInfoCard() {
    return Card(
      elevation: 1,
      color: Colors.green.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.check_circle,
                color: Colors.green.shade700,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Part WSS Valid',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade700,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    '${_wssPartData!.model ?? '-'} • ${_wssPartData!.customer ?? '-'}',
                    style: TextStyle(
                      color: Colors.green.shade600,
                      fontSize: 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Stok',
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                ),
                Text(
                  Helpers.formatNumber(_wssPartData!.currentStock),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.blue.shade700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQtyCard() {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.add_box, color: Colors.orange.shade700, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'Qty Scan In',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _qtyController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _submitScanIn,
        icon: const Icon(Icons.save),
        label: const Text(
          'SIMPAN',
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

  Widget _buildResetButton() {
    return OutlinedButton.icon(
      onPressed: _resetForm,
      icon: const Icon(Icons.qr_code_scanner, size: 20),
      label: const Text('Scan Tag Baru'),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isBold = false}) {
    return Row(
      children: [
        Text(
          '$label: ',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              fontSize: isBold ? 15 : 13,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
        ),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          overflow: TextOverflow.ellipsis,
        ),
      ],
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
