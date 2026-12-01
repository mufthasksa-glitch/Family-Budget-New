import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'login_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0; // 0: Dashboard, 1: Charts, 2: Statements, 3: Profile
  int _selectedProfileTab =
      0; // 0: Family Overview, 1: My Budget, 2: Wife's Budget
  String _selectedFilterCategory = 'All';

  int _selectedMonthIndex = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  // Editable SAR -> LKR conversion rate & default currency preference
  double _sarToLkrRate = 88.45;
  final double _usdToSarRate = 3.75;
  String _defaultCurrency = 'SAR';

  // Professional Expense Categories & Sub-items
  final Map<String, List<String>> _expenseCategories = {
    'Food & Groceries': [
      'Supermarket (Tamimi / Lulu / Nesto)',
      'Local Grocery (Bakala)',
      'Fresh Produce & Vegetables',
      'Meat, Poultry & Fish',
      'Drinking Water (20L / Bottles)',
    ],
    'Dining & Outings': [
      'Breakfast / Lunch / Dinner',
      'Café & Coffee',
      'Snacks & Fast Food',
      'Family Restaurant Outing',
    ],
    'Bills & Utilities': [
      'Internet & Wi-Fi',
      'Mobile Data & Plans',
      'Electricity & Water',
      'Subscriptions (Netflix, Amazon Prime)',
    ],
    'Transportation': [
      'Fuel & Petrol',
      'Metro / Taxi / Transit',
      'Vehicle Maintenance & Service',
      'Cargo & Shipping',
    ],
    'Shopping & Personal': [
      'Clothing & Apparel',
      'Personal Care & Saloon',
      'Electronics & Gadgets',
      'Home Items & Decor',
    ],
    'Health & Medical': [
      'Pharmacy & Medicines',
      'Doctor Consultation',
      'Clinic & Lab Tests',
    ],
    'Other Expenses': [
      'Online Transfer Fee',
      'Gifts & Donations',
      'Adjustments & Miscellaneous',
      'Emergency Expense',
    ],
  };

  final Map<String, List<String>> _incomeCategories = {
    'Salary Income': ['Monthly Salary', 'Basic Pay', 'Allowance'],
    'Additional Income': ['Side Business', 'Freelance', 'Part-Time'],
    'Bonus & Incentives': ['Performance Bonus', 'Overtime', 'Annual Incentive'],
    'Rewards & Cashback': ['Card Cashback', 'Bank Reward', 'Loyalty Points'],
    'Loan from Others': [
      'Friend / Family Loan',
      'Salary Advance',
      'Short-Term Borrow',
    ],
    'Gift / Allowance': ['Family Gift', 'Personal Transfer'],
    'Investment / Profit': ['Dividends', 'Profit Share', 'Return'],
  };

  final Map<String, Color> _categoryColors = {
    'Food & Groceries': const Color(0xFF0D9488),
    'Dining & Outings': const Color(0xFF9333EA),
    'Bills & Utilities': const Color(0xFF2563EB),
    'Transportation': const Color(0xFFF97316),
    'Shopping & Personal': const Color(0xFF06B6D4),
    'Health & Medical': const Color(0xFFEF4444),
    'Other Expenses': const Color(0xFF64748B),
    'Salary Income': const Color(0xFF059669),
    'Additional Income': const Color(0xFF0284C7),
    'Bonus & Incentives': const Color(0xFFD97706),
    'Rewards & Cashback': const Color(0xFF7C3AED),
    'Loan from Others': const Color(0xFFDC2626),
    'Gift / Allowance': const Color(0xFFDB2777),
    'Investment / Profit': const Color(0xFF0D9488),
  };

  CollectionReference? _userTransactionsRef() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('transactions');
  }

  String _formatNumber(double value, {int decimals = 2}) {
    final parts = value.toStringAsFixed(decimals).split('.');
    final intPart = parts[0];
    final decPart = parts.length > 1 ? '.${parts[1]}' : '';

    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    final formattedInt = intPart.replaceAllMapped(reg, (Match m) => '${m[1]},');
    return '$formattedInt$decPart';
  }

  double _convertToSar(double amount, String currency) {
    if (currency == 'SAR') return amount;
    if (currency == 'LKR') {
      return _sarToLkrRate > 0 ? amount / _sarToLkrRate : 0.0;
    }
    if (currency == 'USD') return amount * _usdToSarRate;
    return amount;
  }

  double _convertToLkr(double amount, String currency) {
    if (currency == 'LKR') return amount;
    if (currency == 'SAR') return amount * _sarToLkrRate;
    if (currency == 'USD') return amount * _usdToSarRate * _sarToLkrRate;
    return amount;
  }

  String _formatAmount(double value, String currency, {int decimals = 2}) {
    return '$currency ${_formatNumber(value, decimals: decimals)}';
  }

  IconData _getIconForCategory(String mainCategory) {
    switch (mainCategory) {
      case 'Food & Groceries':
        return Icons.shopping_bag_outlined;
      case 'Dining & Outings':
        return Icons.restaurant_menu;
      case 'Bills & Utilities':
        return Icons.devices_outlined;
      case 'Transportation':
        return Icons.directions_car_outlined;
      case 'Shopping & Personal':
        return Icons.checkroom_outlined;
      case 'Health & Medical':
        return Icons.medical_services_outlined;
      case 'Salary Income':
        return Icons.account_balance_outlined;
      case 'Additional Income':
        return Icons.work_outline;
      case 'Bonus & Incentives':
        return Icons.emoji_events_outlined;
      case 'Rewards & Cashback':
        return Icons.card_giftcard_outlined;
      case 'Loan from Others':
        return Icons.handshake_outlined;
      case 'Gift / Allowance':
        return Icons.redeem_outlined;
      case 'Investment / Profit':
        return Icons.trending_up_rounded;
      case 'Other Expenses':
      default:
        return Icons.receipt_long_outlined;
    }
  }

  String _formatDateHeader(Timestamp? timestamp) {
    if (timestamp == null) return 'TODAY';
    final date = timestamp.toDate();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final txDay = DateTime(date.year, date.month, date.day);

    if (txDay == today) return 'TODAY';
    if (txDay == yesterday) return 'YESTERDAY';

    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _formatShortDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  void _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  Widget _buildTopUserBadge() {
    final user = FirebaseAuth.instance.currentUser;
    final rawName = (user?.displayName ?? '').trim();
    final emailPrefix = (user?.email ?? 'Member').split('@').first;
    final displayName = rawName.isNotEmpty ? rawName : emailPrefix;
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';
    final photoUrl = user?.photoURL;

    return GestureDetector(
      onTap: () => setState(() => _currentIndex = 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: Colors.white24,
            backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                ? NetworkImage(photoUrl)
                : null,
            child: (photoUrl == null || photoUrl.isEmpty)
                ? Text(
                    initial,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _exportPdfStatement(
      List<QueryDocumentSnapshot> transactions) async {
    final pdf = pw.Document();

    double totalIncomeSar = 0;
    double totalExpenseSar = 0;
    double totalIncomeLkr = 0;
    double totalExpenseLkr = 0;

    for (var doc in transactions) {
      final data = doc.data() as Map<String, dynamic>;
      final amt = (data['amount'] as num?)?.toDouble() ?? 0.0;
      final owner = data['owner'] ?? 'Husband';

      if (owner == 'Husband') {
        if (amt > 0) {
          totalIncomeSar += amt;
        } else {
          totalExpenseSar += amt.abs();
        }
      } else {
        if (amt > 0) {
          totalIncomeLkr += amt;
        } else {
          totalExpenseLkr += amt.abs();
        }
      }
    }

    const monthsList = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final monthName = monthsList[_selectedMonthIndex - 1];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'FAMILY VAULT',
                      style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.indigo900,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Monthly Statement — $monthName $_selectedYear',
                      style: const pw.TextStyle(
                        fontSize: 14,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey200,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Text(
                    'Exchange Rate: 1 SAR = $_sarToLkrRate LKR',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Divider(thickness: 1.5, color: PdfColors.indigo900),
            pw.SizedBox(height: 15),
            pw.Text(
              'Summary Overview',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.indigo900,
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.blue50,
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          "Husband's Budget",
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.indigo800,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text('Income: SAR ${_formatNumber(totalIncomeSar)}'),
                        pw.Text(
                            'Expenses: SAR ${_formatNumber(totalExpenseSar)}'),
                        pw.Text(
                          'Balance: SAR ${_formatNumber(totalIncomeSar - totalExpenseSar)}',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.purple50,
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          "Wife's Budget",
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromInt(0xFF6A1B9A),
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text('Income: LKR ${_formatNumber(totalIncomeLkr)}'),
                        pw.Text(
                            'Expenses: LKR ${_formatNumber(totalExpenseLkr)}'),
                        pw.Text(
                          'Balance: LKR ${_formatNumber(totalIncomeLkr - totalExpenseLkr)}',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 25),
            pw.Text(
              'Transaction Ledger',
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.indigo900,
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Table.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 10,
              ),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.indigo900),
              cellStyle: const pw.TextStyle(fontSize: 10),
              cellAlignment: pw.Alignment.centerLeft,
              headers: ['Date', 'Owner', 'Category', 'Item / Note', 'Amount'],
              data: transactions.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final timestamp = data['timestamp'] as Timestamp?;
                final dateStr = timestamp != null
                    ? '${timestamp.toDate().day}/${timestamp.toDate().month}/${timestamp.toDate().year}'
                    : '-';
                final owner = data['owner'] ?? 'Husband';
                final category = data['category'] ?? '';
                final title = data['title'] ?? '';
                final note = data['note'] ?? '';
                final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;
                final currency =
                    data['currency'] ?? (owner == 'Wife' ? 'LKR' : 'SAR');

                return [
                  dateStr,
                  owner,
                  category,
                  note.isNotEmpty ? '$title ($note)' : title,
                  '${amount < 0 ? '-' : '+'}$currency ${_formatNumber(amount.abs())}',
                ];
              }).toList(),
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Family_Vault_Statement_${monthName}_$_selectedYear.pdf',
    );
  }

  void _showExchangeRateDialog() {
    final rateController =
        TextEditingController(text: _sarToLkrRate.toStringAsFixed(2));
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'SAR to LKR Rate',
          style:
              TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        content: TextField(
          controller: rateController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '1 SAR equals (LKR)',
            prefixText: 'LKR ',
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final parsed = double.tryParse(rateController.text.trim());
              if (parsed != null && parsed > 0) {
                setState(() => _sarToLkrRate = parsed);
              }
              Navigator.pop(context);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  void _showEditProfileDialog() {
    final user = FirebaseAuth.instance.currentUser;
    final nameController = TextEditingController(text: user?.displayName ?? '');
    final photoController = TextEditingController(text: user?.photoURL ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Edit Profile',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF0F172A),
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Display Name',
                  prefixIcon: const Icon(Icons.person_outline),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: photoController,
                decoration: InputDecoration(
                  labelText: 'Profile Photo URL',
                  hintText: 'https://...',
                  prefixIcon: const Icon(Icons.image_outlined),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (photoController.text.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => photoController.clear(),
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Remove Photo'),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final currentUser = FirebaseAuth.instance.currentUser;
              if (currentUser != null) {
                final newName = nameController.text.trim();
                final newPhoto = photoController.text.trim();
                await currentUser.updateDisplayName(
                  newName.isNotEmpty ? newName : null,
                );
                await currentUser.updatePhotoURL(
                  newPhoto.isNotEmpty ? newPhoto : null,
                );
                await currentUser.reload();
              }
              if (!context.mounted) return;
              setState(() {});
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Profile updated')),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog() {
    final newPassController = TextEditingController();
    final confirmPassController = TextEditingController();
    bool obscure = true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: const Text(
            'Change Password',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: newPassController,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: 'New Password (min 6 chars)',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscure ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () => setDialogState(() => obscure = !obscure),
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmPassController,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: 'Confirm Password',
                  prefixIcon: const Icon(Icons.lock_reset),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final pass = newPassController.text;
                final confirm = confirmPassController.text;
                if (pass.length < 6 || pass != confirm) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Passwords must match and be at least 6 characters.',
                      ),
                    ),
                  );
                  return;
                }
                try {
                  await FirebaseAuth.instance.currentUser?.updatePassword(pass);
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Password updated!')),
                  );
                } on FirebaseAuthException catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        e.message ?? 'Please log out and sign in again first.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddTransactionDialog({bool initialIsExpense = true}) {
    final txRef = _userTransactionsRef();
    if (txRef == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to add transactions.')),
      );
      return;
    }

    final amountController = TextEditingController();
    final noteController = TextEditingController();
    bool isExpense = initialIsExpense;
    String selectedOwner = _selectedProfileTab == 2 ? 'Wife' : 'Husband';
    String selectedCurrency =
        selectedOwner == 'Wife' ? 'LKR' : _defaultCurrency;
    DateTime selectedDate = DateTime.now();

    Map<String, List<String>> activeMap =
        isExpense ? _expenseCategories : _incomeCategories;
    String dialogMainCategory = activeMap.keys.first;
    String dialogSubItem = activeMap[dialogMainCategory]![0];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          activeMap = isExpense ? _expenseCategories : _incomeCategories;
          if (!activeMap.containsKey(dialogMainCategory)) {
            dialogMainCategory = activeMap.keys.first;
            dialogSubItem = activeMap[dialogMainCategory]![0];
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Text(
              isExpense ? 'Record Expense' : 'Record Income',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: Color(0xFF0F172A),
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setDialogState(() {
                              selectedOwner = 'Husband';
                              selectedCurrency = _defaultCurrency;
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: selectedOwner == 'Husband'
                                    ? const Color(0xFF0F172A)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'Husband ($_defaultCurrency)',
                                style: TextStyle(
                                  color: selectedOwner == 'Husband'
                                      ? Colors.white
                                      : const Color(0xFF475569),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setDialogState(() {
                              selectedOwner = 'Wife';
                              selectedCurrency = 'LKR';
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: selectedOwner == 'Wife'
                                    ? const Color(0xFF0F172A)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'Wife (LKR)',
                                style: TextStyle(
                                  color: selectedOwner == 'Wife'
                                      ? Colors.white
                                      : const Color(0xFF475569),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setDialogState(() {
                              isExpense = true;
                              dialogMainCategory =
                                  _expenseCategories.keys.first;
                              dialogSubItem =
                                  _expenseCategories[dialogMainCategory]![0];
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: isExpense
                                    ? const Color(0xFFEF4444)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'Expense',
                                style: TextStyle(
                                  color: isExpense
                                      ? Colors.white
                                      : const Color(0xFF475569),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setDialogState(() {
                              isExpense = false;
                              dialogMainCategory = _incomeCategories.keys.first;
                              dialogSubItem =
                                  _incomeCategories[dialogMainCategory]![0];
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: !isExpense
                                    ? const Color(0xFF0D9488)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'Income',
                                style: TextStyle(
                                  color: !isExpense
                                      ? Colors.white
                                      : const Color(0xFF475569),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: dialogMainCategory,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText:
                          isExpense ? 'Expense Category' : 'Income Source',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: activeMap.keys.map((cat) {
                      return DropdownMenuItem<String>(
                        value: cat,
                        child: Text(cat, overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          dialogMainCategory = val;
                          dialogSubItem = activeMap[val]![0];
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: dialogSubItem,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText:
                          isExpense ? 'Item / Merchant' : 'Income Detail',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: activeMap[dialogMainCategory]!.map((sub) {
                      return DropdownMenuItem<String>(
                        value: sub,
                        child: Text(sub, overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => dialogSubItem = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          value: selectedCurrency,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Currency',
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: ['SAR', 'LKR', 'USD'].map((curr) {
                            return DropdownMenuItem<String>(
                              value: curr,
                              child: Text(
                                curr,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => selectedCurrency = val);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Amount',
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2036),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          selectedDate = DateTime(
                            picked.year,
                            picked.month,
                            picked.day,
                            DateTime.now().hour,
                            DateTime.now().minute,
                          );
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: Color(0xFF0F172A),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Date: ${_formatShortDate(selectedDate)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const Spacer(),
                          const Text(
                            'Change',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    decoration: InputDecoration(
                      labelText: 'Note (Optional)',
                      hintText: isExpense
                          ? 'e.g., Weekly groceries'
                          : 'e.g., Repay by Dec',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  final rawAmount =
                      double.tryParse(amountController.text.trim()) ?? 0.0;
                  if (rawAmount > 0) {
                    await txRef.add({
                      'title': dialogSubItem,
                      'category': dialogMainCategory,
                      'amount': isExpense ? -rawAmount : rawAmount,
                      'currency': selectedCurrency,
                      'note': noteController.text.trim(),
                      'owner': selectedOwner,
                      'timestamp': Timestamp.fromDate(selectedDate),
                    });
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  }
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditTransactionDialog(QueryDocumentSnapshot doc) {
    final txRef = _userTransactionsRef();
    if (txRef == null) return;

    final data = doc.data() as Map<String, dynamic>;
    final amountController =
        TextEditingController(text: data['amount']?.abs().toString() ?? '');
    final noteController = TextEditingController(text: data['note'] ?? '');
    bool isExpense = (data['amount'] ?? 0) < 0;
    String selectedOwner = data['owner'] ?? 'Husband';
    String selectedCurrency =
        data['currency'] ?? (selectedOwner == 'Wife' ? 'LKR' : 'SAR');
    DateTime selectedDate =
        (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();

    Map<String, List<String>> activeMap =
        isExpense ? _expenseCategories : _incomeCategories;
    String dialogMainCategory = activeMap.containsKey(data['category'])
        ? data['category']
        : activeMap.keys.first;
    String dialogSubItem =
        (activeMap[dialogMainCategory]?.contains(data['title']) ?? false)
            ? data['title']
            : activeMap[dialogMainCategory]![0];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          activeMap = isExpense ? _expenseCategories : _incomeCategories;
          if (!activeMap.containsKey(dialogMainCategory)) {
            dialogMainCategory = activeMap.keys.first;
            dialogSubItem = activeMap[dialogMainCategory]![0];
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: const Text(
              'Edit Transaction',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: Color(0xFF0F172A),
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('Husband'),
                        selected: selectedOwner == 'Husband',
                        selectedColor: const Color(0xFFE2E8F0),
                        onSelected: (_) =>
                            setDialogState(() => selectedOwner = 'Husband'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Wife'),
                        selected: selectedOwner == 'Wife',
                        selectedColor: const Color(0xFFE2E8F0),
                        onSelected: (_) =>
                            setDialogState(() => selectedOwner = 'Wife'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('Expense'),
                        selected: isExpense,
                        selectedColor: Colors.red.shade100,
                        onSelected: (_) => setDialogState(() {
                          isExpense = true;
                          dialogMainCategory = _expenseCategories.keys.first;
                          dialogSubItem =
                              _expenseCategories[dialogMainCategory]![0];
                        }),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Income'),
                        selected: !isExpense,
                        selectedColor: Colors.teal.shade100,
                        onSelected: (_) => setDialogState(() {
                          isExpense = false;
                          dialogMainCategory = _incomeCategories.keys.first;
                          dialogSubItem =
                              _incomeCategories[dialogMainCategory]![0];
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: dialogMainCategory,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText:
                          isExpense ? 'Expense Category' : 'Income Source',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: activeMap.keys.map((cat) {
                      return DropdownMenuItem<String>(
                        value: cat,
                        child: Text(cat, overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          dialogMainCategory = val;
                          dialogSubItem = activeMap[val]![0];
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: (activeMap[dialogMainCategory]
                                ?.contains(dialogSubItem) ??
                            false)
                        ? dialogSubItem
                        : activeMap[dialogMainCategory]![0],
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText:
                          isExpense ? 'Item / Merchant' : 'Income Detail',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: activeMap[dialogMainCategory]!.map((sub) {
                      return DropdownMenuItem<String>(
                        value: sub,
                        child: Text(sub, overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => dialogSubItem = val);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          value:
                              ['SAR', 'LKR', 'USD'].contains(selectedCurrency)
                                  ? selectedCurrency
                                  : 'SAR',
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Currency',
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: ['SAR', 'LKR', 'USD'].map((curr) {
                            return DropdownMenuItem<String>(
                              value: curr,
                              child: Text(
                                curr,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => selectedCurrency = val);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Amount',
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2036),
                      );
                      if (picked != null) {
                        setDialogState(() {
                          selectedDate = DateTime(
                            picked.year,
                            picked.month,
                            picked.day,
                            selectedDate.hour,
                            selectedDate.minute,
                          );
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 16,
                            color: Color(0xFF0F172A),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Date: ${_formatShortDate(selectedDate)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteController,
                    decoration: InputDecoration(
                      labelText: 'Note (Optional)',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Color(0xFF64748B)),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  final rawAmount =
                      double.tryParse(amountController.text.trim()) ?? 0.0;
                  if (rawAmount > 0) {
                    await txRef.doc(doc.id).update({
                      'title': dialogSubItem,
                      'category': dialogMainCategory,
                      'amount': isExpense ? -rawAmount : rawAmount,
                      'currency': selectedCurrency,
                      'note': noteController.text.trim(),
                      'owner': selectedOwner,
                      'timestamp': Timestamp.fromDate(selectedDate),
                    });
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  }
                },
                child: const Text('Update'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildQuickActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionTile(QueryDocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final title = data['title'] ?? '';
    final category = data['category'] ?? 'Other Expenses';
    final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;
    final isNegative = amount < 0;
    final note = data['note'] ?? '';
    final owner = data['owner'] ?? 'Husband';
    final currency = data['currency'] ?? (owner == 'Wife' ? 'LKR' : 'SAR');
    final categoryIcon = _getIconForCategory(category);
    final accentColor = _categoryColors[category] ?? const Color(0xFF0F172A);

    return Dismissible(
      key: Key(doc.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.red.shade600,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 24),
      ),
      confirmDismiss: (_) async {
        return await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete Transaction'),
            content: const Text('Are you sure you want to delete this record?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Delete',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        );
      },
      onDismissed: (_) async {
        final txRef = _userTransactionsRef();
        if (txRef == null) return;
        final docData = Map<String, dynamic>.from(data);
        final docId = doc.id;
        await txRef.doc(docId).delete();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Transaction deleted'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                final undoRef = _userTransactionsRef();
                if (undoRef != null) {
                  await undoRef.doc(docId).set(docData);
                }
              },
            ),
          ),
        );
      },
      child: GestureDetector(
        onTap: () => _showEditTransactionDialog(doc),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: isNegative
                      ? accentColor.withValues(alpha: 0.1)
                      : const Color(0xFF0D9488).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  categoryIcon,
                  color: isNegative ? accentColor : const Color(0xFF0D9488),
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Color(0xFF0F172A),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(0xFFCBD5E1),
                            ),
                          ),
                          child: Text(
                            owner,
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      note.isNotEmpty ? '$category • $note' : category,
                      style:
                          TextStyle(color: Colors.grey.shade500, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${isNegative ? '-' : '+'}$currency ${_formatNumber(amount.abs())}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: isNegative
                      ? const Color(0xFF0F172A)
                      : const Color(0xFF0D9488),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildDateGroupedList(List<QueryDocumentSnapshot> docs) {
    List<Widget> widgets = [];
    String? lastHeader;

    for (var doc in docs) {
      final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
      final header = _formatDateHeader(data['timestamp'] as Timestamp?);

      if (header != lastHeader) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8, left: 4),
            child: Text(
              header,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: Colors.grey.shade500,
              ),
            ),
          ),
        );
        lastHeader = header;
      }
      widgets.add(_buildTransactionTile(doc));
    }
    return widgets;
  }

  Widget _buildDualDropdownSelector() {
    final Map<int, String> monthsMap = {
      1: 'January',
      2: 'February',
      3: 'March',
      4: 'April',
      5: 'May',
      6: 'June',
      7: 'July',
      8: 'August',
      9: 'September',
      10: 'October',
      11: 'November',
      12: 'December',
    };
    final List<int> years = List.generate(10, (index) => 2026 + index);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _selectedMonthIndex,
                isExpanded: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF0F172A),
                ),
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
                items: monthsMap.entries.map((entry) {
                  return DropdownMenuItem<int>(
                    value: entry.key,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_month_outlined,
                          size: 16,
                          color: Color(0xFF0F172A),
                        ),
                        const SizedBox(width: 8),
                        Text(entry.value, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedMonthIndex = val);
                },
              ),
            ),
          ),
          Container(
            height: 24,
            width: 1,
            color: Colors.grey.shade300,
            margin: const EdgeInsets.symmetric(horizontal: 12),
          ),
          Expanded(
            flex: 2,
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _selectedYear,
                isExpanded: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF0F172A),
                ),
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
                items: years.map((yr) {
                  return DropdownMenuItem<int>(
                    value: yr,
                    child: Text(
                      '$yr',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedYear = val);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopSegmentedSwitcher() {
    final tabs = ['Family Overview', 'My Budget', "Wife's Budget"];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final isSelected = _selectedProfileTab == index;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedProfileTab = index),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color:
                      isSelected ? const Color(0xFF0F172A) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  tabs[index],
                  style: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF475569),
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildOverviewTab(
    double hIncomeSar,
    double hExpenseSar,
    double hBalSar,
    double wIncomeLkr,
    double wExpenseLkr,
    double wBalLkr,
    double famIncomeLkr,
    double famExpenseLkr,
    double famBalLkr,
    Map<String, double> categoryTotals,
    List<QueryDocumentSnapshot> activeDocs,
  ) {
    List<QueryDocumentSnapshot> filteredDocs = activeDocs;
    if (_selectedProfileTab == 1) {
      filteredDocs = activeDocs
          .where(
              (d) => (d.data() as Map<String, dynamic>)['owner'] == 'Husband')
          .toList();
    } else if (_selectedProfileTab == 2) {
      filteredDocs = activeDocs
          .where((d) => (d.data() as Map<String, dynamic>)['owner'] == 'Wife')
          .toList();
    }

    String activeCurrency = _selectedProfileTab == 1 ? 'SAR' : 'LKR';
    double activeBalance = _selectedProfileTab == 1
        ? hBalSar
        : (_selectedProfileTab == 2 ? wBalLkr : famBalLkr);
    double activeIncome = _selectedProfileTab == 1
        ? hIncomeSar
        : (_selectedProfileTab == 2 ? wIncomeLkr : famIncomeLkr);
    double activeExpense = _selectedProfileTab == 1
        ? hExpenseSar
        : (_selectedProfileTab == 2 ? wExpenseLkr : famExpenseLkr);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopSegmentedSwitcher(),
          _buildDualDropdownSelector(),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF0F172A),
                  Color(0xFF1E293B),
                  Color(0xFF334155),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(22.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          _selectedProfileTab == 0
                              ? 'COMBINED FAMILY SAVINGS (LKR)'
                              : 'REMAINING BALANCE ($activeCurrency)',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_selectedProfileTab != 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _selectedProfileTab == 1
                                ? 'MY BUDGET'
                                : "WIFE'S BUDGET",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _formatAmount(activeBalance, activeCurrency),
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 12,
                                backgroundColor: Color(0xFF0D9488),
                                child: Icon(
                                  Icons.arrow_downward,
                                  color: Colors.white,
                                  size: 13,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Income',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10,
                                      ),
                                    ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '+${_formatAmount(activeIncome, activeCurrency, decimals: 0)}',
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
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 12,
                                backgroundColor: Color(0xFFEF4444),
                                child: Icon(
                                  Icons.arrow_upward,
                                  color: Colors.white,
                                  size: 13,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Expenses',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10,
                                      ),
                                    ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '-${_formatAmount(activeExpense, activeCurrency, decimals: 0)}',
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
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_selectedProfileTab == 0) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Husband',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'SAR',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          children: [
                            const Icon(
                              Icons.arrow_upward,
                              color: Color(0xFF0D9488),
                              size: 13,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'Income:',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                            const Spacer(),
                            Flexible(
                              child: FittedBox(
                                child: Text(
                                  '+${_formatNumber(hIncomeSar, decimals: 0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.arrow_downward,
                              color: Color(0xFFEF4444),
                              size: 13,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'Expenses:',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                            const Spacer(),
                            Flexible(
                              child: FittedBox(
                                child: Text(
                                  '-${_formatNumber(hExpenseSar, decimals: 0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          children: [
                            const Text(
                              'Balance:',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                            const Spacer(),
                            Flexible(
                              child: FittedBox(
                                child: Text(
                                  'SAR ${_formatNumber(hBalSar, decimals: 0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Wife',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'LKR',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          children: [
                            const Icon(
                              Icons.arrow_upward,
                              color: Color(0xFF0D9488),
                              size: 13,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'Income:',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                            const Spacer(),
                            Flexible(
                              child: FittedBox(
                                child: Text(
                                  '+${_formatNumber(wIncomeLkr, decimals: 0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.arrow_downward,
                              color: Color(0xFFEF4444),
                              size: 13,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'Expenses:',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                            const Spacer(),
                            Flexible(
                              child: FittedBox(
                                child: Text(
                                  '-${_formatNumber(wExpenseLkr, decimals: 0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        Row(
                          children: [
                            const Text(
                              'Balance:',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                            const Spacer(),
                            Flexible(
                              child: FittedBox(
                                child: Text(
                                  'LKR ${_formatNumber(wBalLkr, decimals: 0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildQuickActionButton(
                icon: Icons.remove_circle_outline,
                label: 'Add Expense',
                color: const Color(0xFFEF4444),
                onTap: () => _showAddTransactionDialog(initialIsExpense: true),
              ),
              _buildQuickActionButton(
                icon: Icons.add_circle_outline,
                label: 'Add Income',
                color: const Color(0xFF0D9488),
                onTap: () => _showAddTransactionDialog(initialIsExpense: false),
              ),
              _buildQuickActionButton(
                icon: Icons.donut_large_rounded,
                label: 'Charts',
                color: const Color(0xFF2563EB),
                onTap: () => setState(() => _currentIndex = 1),
              ),
              _buildQuickActionButton(
                icon: Icons.receipt_long_rounded,
                label: 'Statements',
                color: const Color(0xFF9333EA),
                onTap: () => setState(() => _currentIndex = 2),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Recent Activity',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          if (filteredDocs.isEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 48,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No transactions found.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          else
            ..._buildDateGroupedList(filteredDocs.take(6).toList()),
        ],
      ),
    );
  }

  Widget _buildAnalyticsTab(
    double totalIncome,
    double totalExpenses,
    Map<String, double> categoryTotals,
    String currency,
    List<QueryDocumentSnapshot> activeDocs,
  ) {
    final sortedEntries = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final netSavings = totalIncome - totalExpenses;
    final savingsRate =
        totalIncome > 0 ? ((netSavings / totalIncome) * 100) : 0.0;

    final Map<String, double> itemTotals = {};
    double husbandExpenseConverted = 0.0;
    double wifeExpenseConverted = 0.0;

    for (final doc in activeDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final amt = (data['amount'] as num?)?.toDouble() ?? 0.0;
      if (amt >= 0) continue;

      final owner = data['owner'] ?? 'Husband';
      if (_selectedProfileTab == 1 && owner != 'Husband') continue;
      if (_selectedProfileTab == 2 && owner != 'Wife') continue;

      final txCurrency = data['currency'] ?? (owner == 'Wife' ? 'LKR' : 'SAR');
      final amtInSar = _convertToSar(amt.abs(), txCurrency);
      final amtInLkr = _convertToLkr(amt.abs(), txCurrency);

      final displayVal = (_selectedProfileTab == 1) ? amtInSar : amtInLkr;
      if (owner == 'Husband') {
        husbandExpenseConverted += displayVal;
      } else {
        wifeExpenseConverted += displayVal;
      }

      final itemTitle = (data['title'] ?? 'Other').toString();
      itemTotals[itemTitle] = (itemTotals[itemTitle] ?? 0.0) + displayVal;
    }

    final topItems = itemTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTopSegmentedSwitcher(),
          _buildDualDropdownSelector(),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        const Text(
                          'Total Income',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '+${_formatAmount(totalIncome, currency, decimals: 0)}',
                          style: const TextStyle(
                            color: Color(0xFF34D399),
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Container(height: 32, width: 1, color: Colors.white24),
                    Column(
                      children: [
                        const Text(
                          'Total Expenses',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '-${_formatAmount(totalExpenses, currency, decimals: 0)}',
                          style: const TextStyle(
                            color: Color(0xFFF87171),
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 22, color: Colors.white12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Net Cashflow',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    Text(
                      '${netSavings >= 0 ? '+' : '-'}${_formatAmount(netSavings.abs(), currency, decimals: 0)} (${savingsRate.toStringAsFixed(1)}%)',
                      style: TextStyle(
                        color: netSavings >= 0
                            ? const Color(0xFF6EE7B7)
                            : const Color(0xFFFCA5A5),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_selectedProfileTab == 0 && totalExpenses > 0) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Spending Share by Member',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Husband: ${_formatAmount(husbandExpenseConverted, currency, decimals: 0)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ),
                      Text(
                        'Wife: ${_formatAmount(wifeExpenseConverted, currency, decimals: 0)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF9333EA),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      height: 10,
                      child: Row(
                        children: [
                          Expanded(
                            flex: ((husbandExpenseConverted / totalExpenses) *
                                    1000)
                                .round()
                                .clamp(1, 1000),
                            child: Container(color: const Color(0xFF2563EB)),
                          ),
                          Expanded(
                            flex:
                                ((wifeExpenseConverted / totalExpenses) * 1000)
                                    .round()
                                    .clamp(1, 1000),
                            child: Container(color: const Color(0xFF9333EA)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (categoryTotals.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(36),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Center(child: Text('No expenses recorded.')),
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Text(
                    'Expense Breakdown ($currency)',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 210,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieChart(
                          PieChartData(
                            sectionsSpace: sortedEntries.length > 1 ? 3 : 0,
                            centerSpaceRadius: 54,
                            sections: sortedEntries.map((entry) {
                              final pct = totalExpenses > 0
                                  ? (entry.value / totalExpenses) * 100
                                  : 0.0;
                              final color =
                                  _categoryColors[entry.key] ?? Colors.grey;
                              return PieChartSectionData(
                                color: color,
                                value: entry.value,
                                title: pct >= 6
                                    ? '${pct.toStringAsFixed(0)}%'
                                    : '',
                                radius: 44,
                                titleStyle: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'TOTAL SPENT',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatAmount(totalExpenses, currency,
                                  decimals: 0),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ...sortedEntries.map((entry) {
                    final pct =
                        totalExpenses > 0 ? (entry.value / totalExpenses) : 0.0;
                    final color = _categoryColors[entry.key] ?? Colors.grey;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  entry.key,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: Color(0xFF0F172A),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${(pct * 100).toStringAsFixed(1)}%  •  ',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              Text(
                                _formatAmount(
                                  entry.value,
                                  currency,
                                  decimals: 0,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: pct.clamp(0.0, 1.0),
                              minHeight: 6,
                              backgroundColor: const Color(0xFFF1F5F9),
                              valueColor: AlwaysStoppedAnimation<Color>(color),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Income vs. Expense Comparison',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 170,
                    child: BarChart(
                      BarChartData(
                        borderData: FlBorderData(show: false),
                        gridData: const FlGridData(drawVerticalLine: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) {
                                final label =
                                    value.toInt() == 0 ? 'Income' : 'Expenses';
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: [
                          BarChartGroupData(
                            x: 0,
                            barRods: [
                              BarChartRodData(
                                toY: totalIncome,
                                width: 36,
                                color: const Color(0xFF0D9488),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ],
                          ),
                          BarChartGroupData(
                            x: 1,
                            barRods: [
                              BarChartRodData(
                                toY: totalExpenses,
                                width: 36,
                                color: const Color(0xFFEF4444),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (topItems.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Top Spending Items',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...topItems.take(5).map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    item.key,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF334155),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  _formatAmount(
                                    item.value,
                                    currency,
                                    decimals: 0,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildHistoryTab(List<QueryDocumentSnapshot> docs) {
    List<QueryDocumentSnapshot> filteredDocs = docs;
    if (_selectedProfileTab == 1) {
      filteredDocs = docs
          .where(
              (d) => (d.data() as Map<String, dynamic>)['owner'] == 'Husband')
          .toList();
    } else if (_selectedProfileTab == 2) {
      filteredDocs = docs
          .where((d) => (d.data() as Map<String, dynamic>)['owner'] == 'Wife')
          .toList();
    }

    if (_selectedFilterCategory != 'All') {
      filteredDocs = filteredDocs
          .where((d) =>
              (d.data() as Map<String, dynamic>)['category'] ==
              _selectedFilterCategory)
          .toList();
    }

    final filterOptions = [
      'All',
      ..._expenseCategories.keys,
      ..._incomeCategories.keys,
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          child: Column(
            children: [
              _buildTopSegmentedSwitcher(),
              _buildDualDropdownSelector(),
            ],
          ),
        ),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: filterOptions.length,
            itemBuilder: (context, index) {
              final cat = filterOptions[index];
              final isSelected = _selectedFilterCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: ChoiceChip(
                  label: Text(cat),
                  selected: isSelected,
                  selectedColor: const Color(0xFF0F172A),
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : const Color(0xFF334155),
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    fontSize: 12,
                  ),
                  onSelected: (_) =>
                      setState(() => _selectedFilterCategory = cat),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: filteredDocs.isEmpty
              ? Center(
                  child: Text(
                    'No entries found.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 30),
                  children: _buildDateGroupedList(filteredDocs),
                ),
        ),
      ],
    );
  }

  Widget _buildProfileTab() {
    final user = FirebaseAuth.instance.currentUser;
    final rawName = (user?.displayName ?? '').trim();
    final email = user?.email ?? 'Not signed in';
    final displayName = rawName.isNotEmpty ? rawName : email.split('@').first;
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';
    final photoUrl = user?.photoURL;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.2),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.white24,
                      backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                          ? NetworkImage(photoUrl)
                          : null,
                      child: (photoUrl == null || photoUrl.isEmpty)
                          ? Text(
                              initial,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : null,
                    ),
                    GestureDetector(
                      onTap: _showEditProfileDialog,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: Color(0xFF0D9488),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  displayName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white30),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _showEditProfileDialog,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit Name & Photo'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'CURRENCY & LEDGER PREFERENCES',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF1F5F9),
                    child: Icon(
                      Icons.payments_outlined,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  title: const Text(
                    'Default Transaction Currency',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: const Text(
                    'Applied when adding new transactions',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _defaultCurrency,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                      items: ['SAR', 'LKR', 'USD']
                          .map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _defaultCurrency = val);
                        }
                      },
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF1F5F9),
                    child: Icon(
                      Icons.currency_exchange_rounded,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  title: const Text(
                    'SAR to LKR Conversion Rate',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(
                    '1 SAR = ${_sarToLkrRate.toStringAsFixed(2)} LKR',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showExchangeRateDialog,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'ACCOUNT & SECURITY',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF1F5F9),
                    child: Icon(
                      Icons.lock_outline_rounded,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  title: const Text(
                    'Change Password',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: const Text(
                    'Update your login password',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showChangePasswordDialog,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.red.shade50,
                    child: Icon(
                      Icons.logout_rounded,
                      color: Colors.red.shade700,
                    ),
                  ),
                  title: Text(
                    'Sign Out',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Colors.red.shade700,
                    ),
                  ),
                  subtitle: const Text(
                    'Log out of Family Vault on this device',
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: _logout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final txRef = _userTransactionsRef();

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        leadingWidth: 132,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: _buildTopUserBadge(),
        ),
        title: const Text(
          'Family Vault',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Colors.white,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        actions: [
          // In appBar actions:
          if (txRef != null)
            StreamBuilder<QuerySnapshot>(
              stream: txRef.snapshots(),
              builder: (context, snapshot) {
                final allDocs = snapshot.data?.docs ?? [];
                final currentMonthDocs = allDocs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final timestamp = data['timestamp'] as Timestamp?;
                  if (timestamp == null) return false;
                  final date = timestamp.toDate();
                  return date.year == _selectedYear &&
                      date.month == _selectedMonthIndex;
                }).toList();

                return IconButton(
                  icon: const Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Colors.white70,
                  ),
                  tooltip: 'Export PDF Statement',
                  onPressed: () => _exportPdfStatement(currentMonthDocs),
                );
              },
            ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.white70),
            tooltip: 'Logout',
            onPressed: _logout,
          ),
        ],
      ),
      body: _currentIndex == 3
          ? _buildProfileTab()
          : txRef == null
              ? const Center(
                  child: Text('Please sign in to view your ledger.'),
                )
              // In body:
// In body:
              : StreamBuilder<QuerySnapshot>(
                  stream:
                      txRef.orderBy('timestamp', descending: true).snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final allDocs = snapshot.data?.docs ?? [];
                    final docs = allDocs.where((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      final timestamp = data['timestamp'] as Timestamp?;
                      if (timestamp == null) return false;
                      final date = timestamp.toDate();
                      return date.year == _selectedYear &&
                          date.month == _selectedMonthIndex;
                    }).toList();
                    double hIncomeSar = 0.0, hExpenseSar = 0.0;
                    double wIncomeLkr = 0.0, wExpenseLkr = 0.0;
                    Map<String, double> categoryTotals = {};

                    for (var doc in docs) {
                      final rawData = doc.data();
                      final data = rawData is Map<String, dynamic>
                          ? rawData
                          : <String, dynamic>{};

                      final amt = (data['amount'] as num?)?.toDouble() ?? 0.0;
                      final cat =
                          (data['category'] as String?) ?? 'Other Expenses';
                      final owner = (data['owner'] as String?) ?? 'Husband';
                      final currency = (data['currency'] as String?) ??
                          (owner == 'Wife' ? 'LKR' : 'SAR');

                      final amtInSar = _convertToSar(amt, currency);
                      final amtInLkr = _convertToLkr(amt, currency);

                      if (owner == 'Husband') {
                        if (amtInSar > 0) {
                          hIncomeSar += amtInSar;
                        } else {
                          hExpenseSar += amtInSar.abs();
                        }
                      } else {
                        if (amtInLkr > 0) {
                          wIncomeLkr += amtInLkr;
                        } else {
                          wExpenseLkr += amtInLkr.abs();
                        }
                      }

                      bool includeInAnalytics = true;
                      if (_selectedProfileTab == 1 && owner != 'Husband') {
                        includeInAnalytics = false;
                      }
                      if (_selectedProfileTab == 2 && owner != 'Wife') {
                        includeInAnalytics = false;
                      }

                      if (includeInAnalytics && amt < 0) {
                        final chartVal = (_selectedProfileTab == 0)
                            ? amtInLkr.abs()
                            : (_selectedProfileTab == 2
                                ? amtInLkr.abs()
                                : amtInSar.abs());
                        categoryTotals[cat] =
                            (categoryTotals[cat] ?? 0.0) + chartVal;
                      }
                    }

                    double hBalSar = hIncomeSar - hExpenseSar;
                    double wBalLkr = wIncomeLkr - wExpenseLkr;

                    double famIncomeLkr =
                        (hIncomeSar * _sarToLkrRate) + wIncomeLkr;
                    double famExpenseLkr =
                        (hExpenseSar * _sarToLkrRate) + wExpenseLkr;
                    double famBalLkr = famIncomeLkr - famExpenseLkr;

                    String activeCurrency =
                        _selectedProfileTab == 1 ? 'SAR' : 'LKR';
                    double activeTabIncome = _selectedProfileTab == 1
                        ? hIncomeSar
                        : (_selectedProfileTab == 2
                            ? wIncomeLkr
                            : famIncomeLkr);
                    double activeTabExpense = _selectedProfileTab == 1
                        ? hExpenseSar
                        : (_selectedProfileTab == 2
                            ? wExpenseLkr
                            : famExpenseLkr);

                    switch (_currentIndex) {
                      case 1:
                        return _buildAnalyticsTab(
                          activeTabIncome,
                          activeTabExpense,
                          categoryTotals,
                          activeCurrency,
                          docs,
                        );
                      case 2:
                        return _buildHistoryTab(docs);
                      case 0:
                      default:
                        return _buildOverviewTab(
                          hIncomeSar,
                          hExpenseSar,
                          hBalSar,
                          wIncomeLkr,
                          wExpenseLkr,
                          wBalLkr,
                          famIncomeLkr,
                          famExpenseLkr,
                          famBalLkr,
                          categoryTotals,
                          docs,
                        );
                    }
                  },
                ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: const Color(0xFF0F172A),
        unselectedItemColor: Colors.grey.shade500,
        backgroundColor: Colors.white,
        elevation: 12,
        type: BottomNavigationBarType.fixed,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet_outlined),
            activeIcon: Icon(Icons.account_balance_wallet),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.pie_chart_outline_rounded),
            activeIcon: Icon(Icons.pie_chart_rounded),
            label: 'Charts',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long),
            label: 'Statements',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
