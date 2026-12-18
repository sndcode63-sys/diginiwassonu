import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/utils/app_layout.dart';
import '../../../core/widgets/app_pill_search_bar.dart';
import '../controllers/partner_home_controller.dart';
import 'partner_bottom_sheets.dart';
import 'widgets/partner_ui.dart';

enum _TxFilter { all, credit, debit }

class PartnerTransactionHistoryScreen extends StatefulWidget {
  const PartnerTransactionHistoryScreen({super.key});

  @override
  State<PartnerTransactionHistoryScreen> createState() =>
      _PartnerTransactionHistoryScreenState();
}

class _PartnerTransactionHistoryScreenState
    extends State<PartnerTransactionHistoryScreen> {
  _TxFilter _selectedFilter = _TxFilter.all;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = ensurePartnerHomeController();
      c.loadCredits();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PartnerTheme(child: Builder(builder: _buildContent));
  }

  Widget _buildContent(BuildContext context) {
    final c = ensurePartnerHomeController();

    return Scaffold(
      backgroundColor: PartnerColors.canvas,
      appBar: PartnerRectangleAppBar(
        title: 'Transaction History',
        subtitle: 'All credit deductions, top-ups & refunds',
        actions: [
          IconButton(
            icon: const Icon(Icons.add_card_rounded, color: Colors.white),
            tooltip: 'Top Up Credits',
            onPressed: () => showTopUpCreditsSheet(context),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            tooltip: 'Refresh',
            onPressed: () => c.loadCredits(),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: const Color(0xFF0A5C4A),
          onRefresh: () => c.loadCredits(),
          child: Column(
            children: [
              // 1. Balance & Summary Header
              _buildSummaryHeader(c),

              // 2. Filter Bar & Search
              _buildFilterAndSearch(),

              // 3. Transactions List
              Expanded(
                child: Obx(() {
                  if (c.creditsLoading.value && c.creditHistory.isEmpty) {
                    return const Center(
                      child: CircularProgressIndicator(color: Color(0xFF0A5C4A)),
                    );
                  }

                  final list = _getFilteredTransactions(c.creditHistory);

                  if (list.isEmpty) {
                    return _buildEmptyState(context);
                  }

                  return ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, AppLayout.pageBottom),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => SizedBox(height: 10.h),
                    itemBuilder: (ctx, index) {
                      final item = list[index];
                      return _buildTransactionCard(ctx, item);
                    },
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SUMMARY HEADER CARD
  // ---------------------------------------------------------------------------
  Widget _buildSummaryHeader(PartnerHomeController c) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.all(16.w),
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        gradient: PartnerGradients.brand,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: PartnerShadows.brand,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Wallet Balance',
                style: GoogleFonts.poppins(
                  fontSize: 12.5.sp,
                  color: Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.5.h),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Obx(() => Text(
                      '${c.creditHistory.length} Total Records',
                      style: GoogleFonts.poppins(
                        fontSize: 10.5.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    )),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Obx(() => Text(
                    '${c.creditBalance.value}',
                    style: GoogleFonts.poppins(
                      fontSize: 32.sp,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  )),
              SizedBox(width: 6.w),
              Text(
                'Available Credits',
                style: GoogleFonts.poppins(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Row(
            children: [
              Icon(Icons.shield_outlined,
                  size: 13.sp, color: const Color(0xFFE9C46A)),
              SizedBox(width: 4.w),
              Obx(() => Text(
                    '${c.creditValidityText} • 100% Refundable Guarantee',
                    style: GoogleFonts.poppins(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w500,
                      color: Colors.white70,
                    ),
                  )),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // FILTER BAR & SEARCH
  // ---------------------------------------------------------------------------
  Widget _buildFilterAndSearch() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: Column(
        children: [
          // Filter Tabs
          Row(
            children: [
              _buildFilterChip('All', _TxFilter.all),
              SizedBox(width: 8.w),
              _buildFilterChip('Credits Added (+)', _TxFilter.credit),
              SizedBox(width: 8.w),
              _buildFilterChip('Credits Used (-)', _TxFilter.debit),
            ],
          ),
          SizedBox(height: 10.h),
          // Search Box
          AppPillSearchBar(
            controller: _searchController,
            hintText: 'Search by description or ID...',
            height: 44.h,
            showBorder: true,
            onChanged: (val) {
              setState(() {
                _searchQuery = val.trim().toLowerCase();
              });
            },
            onClear: () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            },
          ),
          SizedBox(height: 8.h),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, _TxFilter filter) {
    final isSelected = _selectedFilter == filter;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilter = filter),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 8.h),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF0A5C4A) : Colors.white,
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF0A5C4A)
                  : const Color(0xFFE3E8ED),
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11.sp,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // FILTERING LOGIC
  // ---------------------------------------------------------------------------
  List<Map<String, dynamic>> _getFilteredTransactions(
      List<Map<String, dynamic>> source) {
    return source.where((item) {
      final isCredit = _isCreditTx(item);

      if (_selectedFilter == _TxFilter.credit && !isCredit) return false;
      if (_selectedFilter == _TxFilter.debit && isCredit) return false;

      if (_searchQuery.isNotEmpty) {
        final title = _getTitle(item).toLowerCase();
        final desc = (item['description'] ?? item['note'] ?? '').toString().toLowerCase();
        final id = (item['_id'] ?? item['id'] ?? item['transactionId'] ?? '').toString().toLowerCase();
        if (!title.contains(_searchQuery) &&
            !desc.contains(_searchQuery) &&
            !id.contains(_searchQuery)) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  bool _isCreditTx(Map<String, dynamic> item) {
    final type = (item['type'] ?? item['direction'] ?? item['category'] ?? '').toString().toUpperCase();
    final amt = item['credits'] ?? item['amount'] ?? 0;

    if (type.contains('DEBIT') ||
        type.contains('SPENT') ||
        type.contains('UNLOCK') ||
        type.contains('BOOST') ||
        type.contains('DEDUCT')) {
      return false;
    }
    if (type.contains('CREDIT') ||
        type.contains('PURCHASE') ||
        type.contains('ADD') ||
        type.contains('REFUND') ||
        type.contains('TOPUP')) {
      return true;
    }
    if (amt is num) {
      return amt > 0;
    }
    return amt.toString().startsWith('+');
  }

  int _getAmount(Map<String, dynamic> item) {
    final raw = item['credits'] ?? item['amount'] ?? 0;
    if (raw is num) return raw.abs().toInt();
    final clean = raw.toString().replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(clean) ?? 0;
  }

  String _getTitle(Map<String, dynamic> item) {
    final title = item['description'] ??
        item['title'] ??
        item['reason'] ??
        item['productCode'] ??
        item['type'];
    if (title != null && title.toString().trim().isNotEmpty) {
      return title.toString().trim();
    }
    return _isCreditTx(item) ? 'Credit Top-Up' : 'Credit Usage';
  }

  String _formatDate(dynamic dateRaw) {
    if (dateRaw == null) return 'Recent';
    final str = dateRaw.toString();
    try {
      final dt = DateTime.tryParse(str);
      if (dt != null) {
        const months = [
          'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
        ];
        final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
        final minute = dt.minute.toString().padLeft(2, '0');
        final ampm = dt.hour >= 12 ? 'PM' : 'AM';
        return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hour:$minute $ampm';
      }
    } catch (_) {}
    return str;
  }

  // ---------------------------------------------------------------------------
  // TRANSACTION CARD
  // ---------------------------------------------------------------------------
  Widget _buildTransactionCard(BuildContext context, Map<String, dynamic> item) {
    final isCredit = _isCreditTx(item);
    final amount = _getAmount(item);
    final title = _getTitle(item);
    final date = _formatDate(item['createdAt'] ?? item['date'] ?? item['timestamp']);
    final status = (item['status'] ?? 'COMPLETED').toString().toUpperCase();

    final Color badgeBg = isCredit ? const Color(0xFFE8F5E9) : const Color(0xFFFEE2E2);
    final Color badgeColor = isCredit ? const Color(0xFF1B5E20) : const Color(0xFFB91C1C);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE3E8ED)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060B1B2E),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16.r),
        onTap: () => _showTransactionDetails(context, item),
        child: Padding(
          padding: EdgeInsets.all(14.w),
          child: Row(
            children: [
              // Icon Circle
              CircleAvatar(
                radius: 20.r,
                backgroundColor: badgeBg,
                child: Icon(
                  isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                  size: 18.sp,
                  color: badgeColor,
                ),
              ),
              SizedBox(width: 12.w),

              // Title and Date
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      softWrap: true,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF0B1B2E),
                      ),
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      date,
                      style: GoogleFonts.poppins(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),

              // Amount & Status
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isCredit ? '+' : '-'}$amount Credits',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                    decoration: BoxDecoration(
                      color: status.contains('FAIL')
                          ? const Color(0xFFFEE2E2)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Text(
                      status,
                      style: GoogleFonts.poppins(
                        fontSize: 8.5.sp,
                        fontWeight: FontWeight.w600,
                        color: status.contains('FAIL')
                            ? const Color(0xFFB91C1C)
                            : const Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // DETAIL BOTTOM SHEET
  // ---------------------------------------------------------------------------
  void _showTransactionDetails(BuildContext context, Map<String, dynamic> item) {
    final isCredit = _isCreditTx(item);
    final amount = _getAmount(item);
    final title = _getTitle(item);
    final date = _formatDate(item['createdAt'] ?? item['date'] ?? item['timestamp']);
    final txnId = (item['_id'] ?? item['id'] ?? item['transactionId'] ?? item['orderId'] ?? 'N/A').toString();
    final status = (item['status'] ?? 'COMPLETED').toString().toUpperCase();
    final type = (item['type'] ?? (isCredit ? 'CREDIT' : 'DEBIT')).toString().toUpperCase();
    final balanceAfter = item['balanceAfter'] ?? item['closingBalance'];

    Get.bottomSheet(
      Container(
        padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),
              SizedBox(height: 18.h),
              Row(
                children: [
                  CircleAvatar(
                    radius: 22.r,
                    backgroundColor: isCredit
                        ? const Color(0xFFE8F5E9)
                        : const Color(0xFFFEE2E2),
                    child: Icon(
                      isCredit
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                      size: 22.sp,
                      color: isCredit
                          ? const Color(0xFF1B5E20)
                          : const Color(0xFFB91C1C),
                    ),
                  ),
                  SizedBox(width: 14.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.poppins(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF0B1B2E),
                          ),
                        ),
                        Text(
                          date,
                          style: GoogleFonts.poppins(
                            fontSize: 12.sp,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 20.h),
              Container(
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _detailRow('Credits Impact',
                        '${isCredit ? '+' : '-'}$amount Credits',
                        valueColor: isCredit
                            ? const Color(0xFF1B5E20)
                            : const Color(0xFFB91C1C),
                        isBold: true),
                    const Divider(height: 18, color: Color(0xFFE2E8F0)),
                    _detailRow('Transaction Type', type),
                    const Divider(height: 18, color: Color(0xFFE2E8F0)),
                    _detailRow('Status', status),
                    if (balanceAfter != null) ...[
                      const Divider(height: 18, color: Color(0xFFE2E8F0)),
                      _detailRow('Closing Balance', '$balanceAfter Credits'),
                    ],
                    const Divider(height: 18, color: Color(0xFFE2E8F0)),
                    _detailRow('Transaction ID', txnId, isCopyable: true),
                  ],
                ),
              ),
              SizedBox(height: 20.h),
              SizedBox(
                width: double.infinity,
                height: 46.h,
                child: ElevatedButton(
                  onPressed: () => Get.back(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A5C4A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: Text(
                    'Close',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      isScrollControlled: true,
    );
  }

  Widget _detailRow(String label, String value,
      {Color? valueColor, bool isBold = false, bool isCopyable = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12.sp,
            color: const Color(0xFF64748B),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 180.w),
          child: Text(
            value,
            textAlign: TextAlign.right,
            softWrap: true,
            style: GoogleFonts.poppins(
              fontSize: 12.5.sp,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              color: valueColor ?? const Color(0xFF0B1B2E),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // EMPTY STATE
  // ---------------------------------------------------------------------------
  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(20.r),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.receipt_long_outlined,
                size: 48.sp,
                color: const Color(0xFF94A3B8),
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              'No Transactions Found',
              style: GoogleFonts.poppins(
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0B1B2E),
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              _searchQuery.isNotEmpty
                  ? 'No records matching "$_searchQuery".'
                  : 'Your credit purchases, lead unlock costs, and refunds will appear here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12.sp,
                color: const Color(0xFF64748B),
              ),
            ),
            SizedBox(height: 20.h),
            ElevatedButton.icon(
              onPressed: () => showTopUpCreditsSheet(context),
              icon: Icon(Icons.add_rounded, size: 16.sp, color: Colors.white),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A5C4A),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
                padding:
                    EdgeInsets.symmetric(horizontal: 18.w, vertical: 10.h),
              ),
              label: Text(
                'Top Up Credits',
                style: GoogleFonts.poppins(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
