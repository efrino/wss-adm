import 'package:flutter/material.dart';
import '../components/app_drawer.dart';
import '../services/wss_service.dart';
import '../utils/helpers.dart';
import '../models/wss_model.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<WssStockModel> _stocks = [];
  List<WssHistoryModel> _history = [];
  bool _isLoadingStock = false;
  bool _isLoadingHistory = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([_loadStocks(), _loadHistory()]);
  }

  Future<void> _loadStocks() async {
    setState(() => _isLoadingStock = true);

    final response = await WssService.getAllStock();

    if (mounted) {
      setState(() {
        _isLoadingStock = false;
        if (response.success && response.data != null) {
          _stocks = response.data!;
        }
      });
    }
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoadingHistory = true);

    final response = await WssService.getHistory(limit: 100);

    if (mounted) {
      setState(() {
        _isLoadingHistory = false;
        if (response.success && response.data != null) {
          _history = response.data!;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History Stock'),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Stock', icon: Icon(Icons.inventory)),
            Tab(text: 'History', icon: Icon(Icons.history)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
            tooltip: 'Refresh',
          ),
        ],
      ),
      drawer: const AppDrawer(currentRoute: '/history'),
      body: TabBarView(
        controller: _tabController,
        children: [_buildStockTab(), _buildHistoryTab()],
      ),
    );
  }

  Widget _buildStockTab() {
    if (_isLoadingStock) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_stocks.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 80,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada data stock',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadStocks,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _stocks.length,
        itemBuilder: (context, index) {
          final stock = _stocks[index];
          return _buildStockCard(stock);
        },
      ),
    );
  }

  Widget _buildStockCard(WssStockModel stock) {
    final isLow = stock.isLowStock;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Text(
                    stock.partWss,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isLow ? Colors.red.shade50 : Colors.green.shade50,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isLow ? 'LOW' : 'OK',
                    style: TextStyle(
                      color: isLow
                          ? Colors.red.shade700
                          : Colors.green.shade700,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Stock Info
            Row(
              children: [
                Expanded(
                  child: _buildStockInfo(
                    'Stock',
                    Helpers.formatNumber(stock.stockQty),
                    Colors.blue,
                  ),
                ),
                Expanded(
                  child: _buildStockInfo(
                    'Min',
                    Helpers.formatNumber(stock.minStock),
                    Colors.orange,
                  ),
                ),
                Expanded(
                  child: _buildStockInfo(
                    'Model',
                    stock.model ?? '-',
                    Colors.grey,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Customer & Updated
            Row(
              children: [
                Icon(Icons.business, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Flexible(
                  // Wrap dengan Flexible
                  child: Text(
                    stock.customer ?? '-',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(width: 12), // Ganti Spacer dengan fixed spacing
                Icon(Icons.access_time, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(
                  Helpers.formatDateTime(stock.updatedAt),
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStockInfo(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color.shade700,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab() {
    if (_isLoadingHistory) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_history.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'Belum ada history transaksi',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadHistory,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _history.length,
        itemBuilder: (context, index) {
          final item = _history[index];
          return _buildHistoryCard(item);
        },
      ),
    );
  }

  Widget _buildHistoryCard(WssHistoryModel item) {
    final isIn = item.isIn;
    final color = Helpers.getTransactionColor(item.transactionType);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            isIn ? Icons.add_circle_outline : Icons.remove_circle_outline,
            color: color,
            size: 28,
          ),
        ),
        title: Text(
          item.partWss,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              '${item.referenceType} • ${Helpers.formatDateTime(item.createdAt)}',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${isIn ? '+' : '-'}${Helpers.formatNumber(item.qtyChange)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: color,
              ),
            ),
            Text(
              '→ ${Helpers.formatNumber(item.qtyAfter)}',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
}

extension ColorExtension2 on Color {
  Color get shade700 => HSLColor.fromColor(this).withLightness(0.3).toColor();
}
