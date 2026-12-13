import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';

class AppPermissionHelper {
  const AppPermissionHelper._();

  static Future<bool> areRequiredPermissionsGranted() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return false;

      final locStatus = await Permission.locationWhenInUse.status;
      if (!locStatus.isGranted && !locStatus.isLimited) return false;

      final camStatus = await Permission.camera.status;
      if (!camStatus.isGranted && !camStatus.isLimited) return false;

      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> navigateWithPermissionGate(String targetRoute) async {
    final ok = await areRequiredPermissionsGranted();
    if (ok) {
      Get.offAllNamed(targetRoute);
    } else {
      Get.offAll(() => PermissionGateScreen(targetRoute: targetRoute));
    }
  }
}

class PermissionGateScreen extends StatefulWidget {
  const PermissionGateScreen({
    super.key,
    required this.targetRoute,
  });

  final String targetRoute;

  @override
  State<PermissionGateScreen> createState() => _PermissionGateScreenState();
}

class _PermissionGateScreenState extends State<PermissionGateScreen>
    with WidgetsBindingObserver {
  static const Color _green = Color(0xFF0A5C4A);
  static const Color _navy = Color(0xFF10222B);

  bool _gpsEnabled = false;
  PermissionStatus _locationStatus = PermissionStatus.denied;
  PermissionStatus _cameraStatus = PermissionStatus.denied;
  PermissionStatus _photosStatus = PermissionStatus.denied;
  PermissionStatus _notificationStatus = PermissionStatus.denied;

  bool _isChecking = true;
  bool _isRequesting = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatuses(autoProceed: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatuses(autoProceed: true);
    }
  }

  bool get _isLocationGranted =>
      _locationStatus.isGranted || _locationStatus.isLimited;
  bool get _isCameraGranted =>
      _cameraStatus.isGranted || _cameraStatus.isLimited;
  bool get _isPhotosGranted =>
      _photosStatus.isGranted || _photosStatus.isLimited;
  bool get _isNotificationGranted =>
      _notificationStatus.isGranted || _notificationStatus.isProvisional;

  bool get _allRequiredReady =>
      _gpsEnabled && _isLocationGranted && _isCameraGranted;

  Future<void> _refreshStatuses({bool autoProceed = false}) async {
    try {
      final gps = await Geolocator.isLocationServiceEnabled();
      final loc = await Permission.locationWhenInUse.status;
      final cam = await Permission.camera.status;
      final photos = await Permission.photos.status;
      final notif = await Permission.notification.status;

      if (!mounted) return;
      setState(() {
        _gpsEnabled = gps;
        _locationStatus = loc;
        _cameraStatus = cam;
        _photosStatus = photos;
        _notificationStatus = notif;
        _isChecking = false;
      });

      if (autoProceed && _allRequiredReady && !_navigated) {
        _navigated = true;
        Get.offAllNamed(widget.targetRoute);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isChecking = false);
    }
  }

  Future<void> _handleEnableAll() async {
    if (_isRequesting) return;
    setState(() => _isRequesting = true);

    try {
      // 1. Check & request Location permission
      var loc = await Permission.locationWhenInUse.status;
      if (!loc.isGranted && !loc.isLimited) {
        loc = await Permission.locationWhenInUse.request();
      }

      // 2. Check & request Camera permission
      var cam = await Permission.camera.status;
      if (!cam.isGranted && !cam.isLimited) {
        cam = await Permission.camera.request();
      }

      // 3. Request Photos & Notification permissions (best-effort)
      final photos = await Permission.photos.status;
      if (!photos.isGranted && !photos.isLimited && !photos.isPermanentlyDenied) {
        await Permission.photos.request();
      }
      final notif = await Permission.notification.status;
      if (!notif.isGranted && !notif.isPermanentlyDenied) {
        await Permission.notification.request();
      }

      // 4. Check GPS service
      final gps = await Geolocator.isLocationServiceEnabled();

      await _refreshStatuses(autoProceed: true);
      if (_navigated) return;

      if (!gps) {
        await Geolocator.openLocationSettings();
        return;
      }

      final needsSettings = loc.isPermanentlyDenied ||
          loc.isRestricted ||
          cam.isPermanentlyDenied ||
          cam.isRestricted;
      if (needsSettings) {
        await openAppSettings();
      }
    } finally {
      if (mounted) setState(() => _isRequesting = false);
    }
  }

  Future<void> _requestSinglePermission(Permission permission) async {
    final status = await permission.request();
    await _refreshStatuses(autoProceed: true);
    if (!_navigated &&
        (status.isPermanentlyDenied || status.isRestricted)) {
      await openAppSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F7F6),
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 20.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1FAE5),
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                  child: Icon(
                    Icons.verified_user_rounded,
                    size: 28.sp,
                    color: _green,
                  ),
                ),
                SizedBox(height: 16.h),
                Text(
                  'Enable Required Permissions',
                  style: GoogleFonts.poppins(
                    fontSize: 21.sp,
                    fontWeight: FontWeight.w700,
                    color: _navy,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  'To continue into DigiNiwas, please enable Location (GPS) and Camera permissions. If any permission is disabled, enable it from device Settings.',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5.sp,
                    color: const Color(0xFF5B6B7C),
                    height: 1.45,
                  ),
                ),
                SizedBox(height: 20.h),
                Expanded(
                  child: _isChecking
                      ? const Center(
                          child: CircularProgressIndicator(color: _green),
                        )
                      : ListView(
                          children: [
                            _buildPermissionTile(
                              icon: Icons.gps_fixed_rounded,
                              title: 'Location Service (GPS)',
                              subtitle:
                                  'Required for nearby properties & site visit accuracy.',
                              isGranted: _gpsEnabled,
                              isRequired: true,
                              actionLabel: 'Turn On GPS',
                              onTap: () => Geolocator.openLocationSettings(),
                            ),
                            SizedBox(height: 12.h),
                            _buildPermissionTile(
                              icon: Icons.location_on_rounded,
                              title: 'Location Permission',
                              subtitle:
                                  'Required to fetch verified listings around you.',
                              isGranted: _isLocationGranted,
                              isRequired: true,
                              actionLabel: (_locationStatus.isPermanentlyDenied ||
                                      _locationStatus.isRestricted)
                                  ? 'Open Settings'
                                  : 'Enable',
                              onTap: () => _requestSinglePermission(
                                Permission.locationWhenInUse,
                              ),
                            ),
                            SizedBox(height: 12.h),
                            _buildPermissionTile(
                              icon: Icons.camera_alt_rounded,
                              title: 'Camera Access',
                              subtitle:
                                  'Required to capture property photos & documents.',
                              isGranted: _isCameraGranted,
                              isRequired: true,
                              actionLabel: (_cameraStatus.isPermanentlyDenied ||
                                      _cameraStatus.isRestricted)
                                  ? 'Open Settings'
                                  : 'Enable',
                              onTap: () =>
                                  _requestSinglePermission(Permission.camera),
                            ),
                            SizedBox(height: 12.h),
                            _buildPermissionTile(
                              icon: Icons.photo_library_rounded,
                              title: 'Photos & Media',
                              subtitle:
                                  'Used to upload property images from gallery.',
                              isGranted: _isPhotosGranted,
                              isRequired: false,
                              actionLabel: _photosStatus.isPermanentlyDenied
                                  ? 'Settings'
                                  : 'Allow',
                              onTap: () =>
                                  _requestSinglePermission(Permission.photos),
                            ),
                            SizedBox(height: 12.h),
                            _buildPermissionTile(
                              icon: Icons.notifications_active_rounded,
                              title: 'Notifications',
                              subtitle:
                                  'Receive instant alerts for visits, leads & boosts.',
                              isGranted: _isNotificationGranted,
                              isRequired: false,
                              actionLabel:
                                  _notificationStatus.isPermanentlyDenied
                                      ? 'Settings'
                                      : 'Allow',
                              onTap: () => _requestSinglePermission(
                                Permission.notification,
                              ),
                            ),
                          ],
                        ),
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => openAppSettings(),
                        icon: Icon(Icons.settings_outlined,
                            size: 17.sp, color: _navy),
                        label: Text(
                          'App Settings',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                            color: _navy,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14.r),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: _isRequesting ? null : _handleEnableAll,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _green,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14.r),
                          ),
                        ),
                        child: _isRequesting
                            ? SizedBox(
                                width: 18.w,
                                height: 18.w,
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _allRequiredReady
                                    ? 'Continue to App'
                                    : 'Enable & Continue',
                                style: GoogleFonts.poppins(
                                  fontSize: 13.5.sp,
                                  fontWeight: FontWeight.w700,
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
      ),
    );
  }

  Widget _buildPermissionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isGranted,
    required bool isRequired,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: isGranted
              ? const Color(0xFF86EFAC)
              : (isRequired
                  ? const Color(0xFFFCA5A5)
                  : const Color(0xFFE2E8F0)),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: isGranted
                  ? const Color(0xFFDCFCE7)
                  : const Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 20.sp,
              color: isGranted ? _green : _navy,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                          color: _navy,
                        ),
                      ),
                    ),
                    if (isRequired && !isGranted) ...[
                      SizedBox(width: 6.w),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 6.w, vertical: 1.5.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          'Required',
                          style: GoogleFonts.poppins(
                            fontSize: 9.sp,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 2.h),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 11.sp,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          if (isGranted)
            Icon(Icons.check_circle_rounded, color: _green, size: 24.sp)
          else
            TextButton(
              onPressed: onTap,
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFE8F3EF),
                foregroundColor: _green,
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
              child: Text(
                actionLabel,
                style: GoogleFonts.poppins(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
