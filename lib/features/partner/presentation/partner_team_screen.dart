import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../features/partner/controllers/partner_home_controller.dart';
import '../../../features/partner/models/partner_models.dart';
import 'partner_bottom_sheets.dart';
import 'widgets/partner_ui.dart';

class PartnerTeamScreen extends StatefulWidget {
  const PartnerTeamScreen({super.key});

  @override
  State<PartnerTeamScreen> createState() => _PartnerTeamScreenState();
}

class _PartnerTeamScreenState extends State<PartnerTeamScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pincode = TextEditingController();
  final _docNumber = TextEditingController();

  String _selectedRole = 'AGENT';
  String _selectedDocType = 'AADHAAR';
  String? _idFrontPath;
  String? _idBackPath;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = ensurePartnerHomeController();
      c.loadTeam();
      final p = c.partnerProfile.value;
      if (p != null) {
        if (_city.text.isEmpty && p.city.isNotEmpty) _city.text = p.city;
        if (_state.text.isEmpty && p.state.isNotEmpty) _state.text = p.state;
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _city.dispose();
    _state.dispose();
    _pincode.dispose();
    _docNumber.dispose();
    super.dispose();
  }

  Future<void> _pickIdImage(bool isFront) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null || !mounted) return;
    setState(() {
      if (isFront) {
        _idFrontPath = file.path;
      } else {
        _idBackPath = file.path;
      }
    });
  }

  String _formatDocUrl(String path) {
    final name = path.split(RegExp(r'[/\\]')).last.trim();
    if (name.startsWith('http://') || name.startsWith('https://')) return name;
    return 'https://api.diginiwas.com/uploads/documents/$name';
  }

  Future<void> _submitSubAgent(PartnerHomeController c) async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final phone = _phone.text.trim();
    final city = _city.text.trim();
    final state = _state.text.trim();
    final pincode = _pincode.text.trim();

    if (name.isEmpty || email.isEmpty || phone.length < 10) {
      AppToast.error(context, 'Please enter valid Name, Email and Phone.');
      return;
    }

    final frontUrl = _idFrontPath != null
        ? _formatDocUrl(_idFrontPath!)
        : 'https://api.diginiwas.com/uploads/documents/default_id_front.png';
    final backUrl = _idBackPath != null
        ? _formatDocUrl(_idBackPath!)
        : 'https://api.diginiwas.com/uploads/documents/default_id_back.png';

    setState(() => _submitting = true);
    try {
      final profile = c.partnerProfile.value;
      final agencyName = profile?.agencyName.isNotEmpty == true
          ? profile!.agencyName
          : c.partnerName.value;
      final docNum = _docNumber.text.trim();

      final payload = <String, dynamic>{
        'name': name,
        'email': email,
        'phone': phone,
        'teamRole': _selectedRole,
        'privacyConsent': {
          'accepted': true,
          'privacyNoticeVersion': 'v1',
        },
        'consentVerified': true,
        'privacy_consent': true,
        'business': {
          'businessName': agencyName.isNotEmpty ? agencyName : name,
          'businessType': 'Individual',
          'gstin': '',
          'officeAddress': city.isNotEmpty ? '$city${state.isNotEmpty ? ', $state' : ''}' : '',
        },
        if (city.isNotEmpty || state.isNotEmpty || pincode.isNotEmpty)
          'location': {
            'address': '$city${state.isNotEmpty ? ', $state' : ''}',
            'city': city,
            'state': state,
            'country': 'India',
            'pincode': pincode,
          },
        'rera': {
          'applicable': false,
          'registrationNumber': '',
        },
        'identityDocuments': [
          {
            'documentType': _selectedDocType,
            if (docNum.isNotEmpty) 'numberMasked': docNum,
            'frontUrl': frontUrl,
            'backUrl': backUrl,
            'remarks': 'Submitted by Agency Owner',
          }
        ],
      };

      final created = await c.addSubAgent(payload);
      if (created == null) return;

      _name.clear();
      _email.clear();
      _phone.clear();
      _docNumber.clear();
      setState(() {
        _idFrontPath = null;
        _idBackPath = null;
      });

      final subAgentId = (created['applicationId'] ??
              created['applicationMongoId'] ??
              created['_id'] ??
              created['id'] ??
              '')
          .toString();
      if (mounted && subAgentId.isNotEmpty) {
        await Get.toNamed(
          AppRoutes.subAgentVerification,
          arguments: {
            'applicationId': subAgentId,
            'email': email,
            'phone': phone,
          },
        );
        if (mounted) c.loadTeam();
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showAllocateCreditsDialog(
    BuildContext context,
    PartnerHomeController c, {
    required String memberId,
    required String memberName,
  }) {
    final ctrl = TextEditingController(text: '250');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        title: Text('Allocate Credits to $memberName', style: PartnerText.title(15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Available Wallet Balance: ${c.creditBalance.value} Credits',
              style: PartnerText.body(12, color: PartnerColors.textSecondary),
            ),
            SizedBox(height: 12.h),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Credits to Allocate',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10.r)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final amt = int.tryParse(ctrl.text.trim()) ?? 0;
              if (amt <= 0) return;
              Navigator.pop(ctx);
              await c.allocateCreditsToMember(memberId: memberId, credits: amt);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A5C4A),
              foregroundColor: Colors.white,
            ),
            child: const Text('Allocate'),
          ),
        ],
      ),
    );
  }

  void _showCreditHistorySheet(
    BuildContext context,
    PartnerHomeController c, {
    required String memberId,
    required String memberName,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) => FutureBuilder<Map<String, dynamic>>(
        future: c.getTeamMemberCreditHistory(memberId),
        builder: (context, snap) {
          return Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$memberName • Credit History', style: PartnerText.title(16)),
                SizedBox(height: 12.h),
                if (snap.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (snap.hasError)
                  Text('Failed to load history: ${snap.error}')
                else ...[
                  Builder(builder: (_) {
                    final data = snap.data ?? const {};
                    final list = asMapList(
                      data['transactions'] ?? data['history'] ?? data['items'] ?? data['data'],
                    );
                    if (list.isEmpty) {
                      return Padding(
                        padding: EdgeInsets.symmetric(vertical: 20.h),
                        child: Text(
                          'No credit transactions yet.',
                          style: PartnerText.body(13, color: PartnerColors.textSecondary),
                        ),
                      );
                    }
                    return Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final tx = list[i];
                          final amt = asInt(tx['credits']) ?? asInt(tx['amount']) ?? 0;
                          final desc = asString(tx['description']) ?? asString(tx['type']) ?? 'Allocation';
                          return ListTile(
                            dense: true,
                            title: Text(desc),
                            trailing: Text(
                              '${amt >= 0 ? '+' : ''}$amt Credits',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: amt >= 0 ? const Color(0xFF0A5C4A) : Colors.red,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  }),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      PartnerTheme(child: Builder(builder: _partnerBody));

  Widget _partnerBody(BuildContext context) {
    final c = ensurePartnerHomeController();

    return Scaffold(
      backgroundColor: PartnerColors.canvas,
      appBar: const PartnerRectangleAppBar(
        title: 'Team & Sub-Agents',
        subtitle: 'Invite agents, allocate credits & properties',
      ),
      body: Obx(() {
        if (!c.isTeamOwner.value) {
          return const Center(
            child: Text('Team management is available for agency owners.'),
          );
        }

        // Merge verified + allTeamPartners so pending applications also show
        final verifiedIds = c.teamMembers
            .map((m) => asString(m['_id']) ?? asString(m['id']) ?? '')
            .where((e) => e.isNotEmpty)
            .toSet();
        final pendingMembers = c.allTeamPartners.where((m) {
          final id = asString(m['_id']) ?? asString(m['id']) ?? '';
          return id.isNotEmpty && !verifiedIds.contains(id);
        }).toList();

        return RefreshIndicator(
          onRefresh: c.loadTeam,
          child: ListView(
            padding: EdgeInsets.all(16.w),
            children: [
              // 1. Verified Members
              Text('Verified Sub-Agents (${c.teamMembers.length})',
                  style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold)),
              SizedBox(height: 8.h),
              if (c.teamLoading.value)
                const Center(child: CircularProgressIndicator())
              else if (c.teamMembers.isEmpty)
                const Text('No verified members yet',
                    style: TextStyle(color: PartnerColors.textSecondary))
              else
                ...c.teamMembers.map((m) {
                  final id = asString(m['_id']) ?? asString(m['id']) ?? '';
                  final name = asString(m['name']) ?? 'Member';
                  final role = (asString(m['teamRole']) ?? 'AGENT').toUpperCase();
                  final sub = asString(m['phone']) ?? asString(m['email']) ?? '';
                  return Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    elevation: 0.5,
                    surfaceTintColor: Colors.white,
                    margin: EdgeInsets.only(bottom: 8.h),
                    child: ListTile(
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          PartnerStatusChip(label: role, tone: PartnerTone.brand, dense: true),
                        ],
                      ),
                      subtitle: Text(sub),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Credit History',
                            icon: const Icon(Icons.history_rounded, color: PartnerColors.textSecondary),
                            onPressed: () => _showCreditHistorySheet(
                              context,
                              c,
                              memberId: id,
                              memberName: name,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Allocate Credits',
                            icon: const Icon(Icons.account_balance_wallet_outlined, color: Color(0xFF0A5C4A)),
                            onPressed: () => _showAllocateCreditsDialog(
                              context,
                              c,
                              memberId: id,
                              memberName: name,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),

              // 2. Pending / Other Team Applications
              if (pendingMembers.isNotEmpty) ...[
                SizedBox(height: 14.h),
                Text('Pending / Other Applications (${pendingMembers.length})',
                    style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold)),
                SizedBox(height: 8.h),
                ...pendingMembers.map((m) {
                  final appId = asString(m['applicationId']) ??
                      asString(m['applicationMongoId']) ??
                      asString(m['_id']) ??
                      asString(m['id']) ??
                      '';
                  final name = asString(m['name']) ?? 'Sub-Agent';
                  final status = asString(m['applicationStatus']) ?? asString(m['status']) ?? 'Pending';
                  final email = asString(m['email']) ?? '';
                  final phone = asString(m['phone']) ?? '';
                  final sub = phone.isNotEmpty ? phone : email;
                  final emailVerified = m['emailVerification'] is Map &&
                      (m['emailVerification'] as Map)['isVerified'] == true;
                  final phoneVerified = m['phoneVerification'] is Map &&
                      (m['phoneVerification'] as Map)['isVerified'] == true;
                  final bothVerified = emailVerified && phoneVerified;

                  return Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    elevation: 0.5,
                    surfaceTintColor: Colors.white,
                    margin: EdgeInsets.only(bottom: 8.h),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    if (sub.isNotEmpty)
                                      Text(sub, style: TextStyle(fontSize: 12.sp, color: PartnerColors.textSecondary)),
                                  ],
                                ),
                              ),
                              PartnerStatusChip(label: status, tone: PartnerTone.warning, dense: true),
                            ],
                          ),
                          if (appId.isNotEmpty && !bothVerified) ...[
                            SizedBox(height: 8.h),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  await Get.toNamed(
                                    AppRoutes.subAgentVerification,
                                    arguments: {
                                      'applicationId': appId,
                                      'email': email,
                                      'phone': phone,
                                      'emailVerified': emailVerified,
                                      'phoneVerified': phoneVerified,
                                    },
                                  );
                                  if (mounted) c.loadTeam();
                                },
                                icon: Icon(Icons.verified_user_outlined, size: 16.sp),
                                label: const Text('Verify Email & Phone'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF0A5C4A),
                                  side: const BorderSide(color: Color(0xFF0A5C4A)),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
              ],

              // 3. Invite / Add Sub-Agent Form (100% Dynamic)
              SizedBox(height: 20.h),
              Text('Add Sub-Agent', style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold)),
              SizedBox(height: 10.h),
              _field(_name, 'Full Name *'),
              SizedBox(height: 8.h),
              _field(_email, 'Email Address *', keyboardType: TextInputType.emailAddress),
              SizedBox(height: 8.h),
              _field(_phone, 'Phone Number *', keyboardType: TextInputType.phone),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Expanded(child: _field(_city, 'City')),
                  SizedBox(width: 8.w),
                  Expanded(child: _field(_state, 'State')),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Expanded(child: _field(_pincode, 'Pincode', keyboardType: TextInputType.number)),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedRole,
                      decoration: _inputDeco('Team Role'),
                      items: const [
                        DropdownMenuItem(value: 'AGENT', child: Text('Sub-Agent')),
                        DropdownMenuItem(value: 'MANAGER', child: Text('Manager')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedRole = v);
                      },
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedDocType,
                      decoration: _inputDeco('ID Type'),
                      items: const [
                        DropdownMenuItem(value: 'AADHAAR', child: Text('Aadhaar')),
                        DropdownMenuItem(value: 'PAN', child: Text('PAN')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedDocType = v);
                      },
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    flex: 3,
                    child: _field(_docNumber, 'ID Number (Optional)'),
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              Row(
                children: [
                  Expanded(
                    child: _idUploadBox(
                      label: 'ID Front Photo *',
                      path: _idFrontPath,
                      onTap: () => _pickIdImage(true),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: _idUploadBox(
                      label: 'ID Back Photo *',
                      path: _idBackPath,
                      onTap: () => _pickIdImage(false),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 14.h),
              ElevatedButton(
                onPressed: _submitting ? null : () => _submitSubAgent(c),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A5C4A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                  padding: EdgeInsets.symmetric(vertical: 13.h),
                ),
                child: _submitting
                    ? SizedBox(
                        width: 18.w,
                        height: 18.w,
                        child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('Create & Invite Sub-Agent'),
              ),

              // 4. Team Properties
              SizedBox(height: 22.h),
              Text('Team Properties (${c.teamProperties.length})',
                  style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold)),
              SizedBox(height: 8.h),
              if (c.teamProperties.isEmpty)
                const Text('No team properties',
                    style: TextStyle(color: PartnerColors.textSecondary))
              else
                ...c.teamProperties.map((p) {
                  final isDelegated = p.raw['delegatedTo'] != null ||
                      p.raw['subAgentId'] != null ||
                      (p.raw['delegatedMemberId']?.toString().isNotEmpty == true);
                  return Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    elevation: 0.5,
                    surfaceTintColor: Colors.white,
                    margin: EdgeInsets.only(bottom: 8.h),
                    child: ListTile(
                      title: Text(p.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(p.status),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: () => showDelegatePropertySheet(context, property: p),
                            child: Text(
                              isDelegated ? 'Reassign' : 'Delegate',
                              style: const TextStyle(color: Color(0xFF0A5C4A)),
                            ),
                          ),
                          if (isDelegated)
                            TextButton(
                              onPressed: () => c.removePropertyDelegation(propertyId: p.id),
                              child: Text('Remove', style: TextStyle(color: Colors.red.shade700)),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      }),
    );
  }

  Widget _idUploadBox({
    required String label,
    required String? path,
    required VoidCallback onTap,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          height: 68.h,
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(
              color: path != null ? const Color(0xFF0A5C4A) : Colors.grey.shade400,
            ),
          ),
          child: Row(
            children: [
              if (path != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6.r),
                  child: Image.file(
                    File(path),
                    width: 40.w,
                    height: 40.w,
                    fit: BoxFit.cover,
                  ),
                )
              else
                Icon(Icons.cloud_upload_outlined, color: const Color(0xFF0A5C4A), size: 22.sp),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  path != null ? 'Uploaded ✓' : label,
                  style: TextStyle(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: path != null ? const Color(0xFF0A5C4A) : PartnerColors.textSecondary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );

  InputDecoration _inputDeco(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10.r)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10.r),
          borderSide: const BorderSide(color: Color(0xFF0A5C4A)),
        ),
      );

  Widget _field(
    TextEditingController ctrl,
    String label, {
    TextInputType keyboardType = TextInputType.text,
  }) =>
      TextField(
        controller: ctrl,
        keyboardType: keyboardType,
        decoration: _inputDeco(label),
      );
}
