import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';

class ProfileScreen extends StatefulWidget {
  final UserProfileModel userProfile;
  final VoidCallback onLogout;
  final ValueChanged<bool>? onPunchStatusChanged;
  final bool isPunchedIn;

  const ProfileScreen({
    super.key,
    required this.userProfile,
    required this.onLogout,
    required this.isPunchedIn,
    this.onPunchStatusChanged,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ApiService _apiService = ApiService();
  List<Map<String, dynamic>> _attendanceLogs = [];
  bool _isLoadingLogs = true;
  bool _isSubmittingPunch = false;

  @override
  void initState() {
    super.initState();
    _loadAttendanceLogs();
  }

  Future<void> _loadAttendanceLogs() async {
    setState(() => _isLoadingLogs = true);
    try {
      final logs = await _apiService.getMyAttendanceLogs();
      setState(() {
        _attendanceLogs = logs;
      });
      if (widget.onPunchStatusChanged != null) {
        final state = _getCurrentState();
        final isPunchedIn = (state == 'PunchedIn' || state == 'OnBreak');
        widget.onPunchStatusChanged!(isPunchedIn);
      }
    } catch (e) {
      debugPrint("Error loading attendance logs: $e");
      // Keep existing status if load fails (do not trigger onPunchStatusChanged to avoid locking out on network issues)
    } finally {
      setState(() => _isLoadingLogs = false);
    }
  }

  String _getCurrentState() {
    if (_attendanceLogs.isEmpty) {
      return widget.isPunchedIn ? 'PunchedIn' : 'PunchedOut';
    }
    final latest = _attendanceLogs.first;
    final actionType = latest['actionType']?.toString();
    if (actionType == 'PunchIn' || actionType == 'BreakEnd') {
      return 'PunchedIn';
    }
    if (actionType == 'BreakStart') {
      return 'OnBreak';
    }
    return 'PunchedOut';
  }

  Future<Position?> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location services are disabled. Please enable location services to punch.')),
      );
      return null;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (!mounted) return null;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permissions are denied.')),
        );
        return null;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location permissions are permanently denied. Please grant location permissions in settings.')),
      );
      return null;
    } 

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
  }

  Future<void> _handlePunch(String actionType) async {
    setState(() => _isSubmittingPunch = true);
    try {
      Position? position;
      try {
        position = await _getCurrentLocation();
      } catch (e) {
        debugPrint("Error getting location: $e");
      }

      await _apiService.logAttendance(
        actionType: actionType,
        latitude: position?.latitude.toString(),
        longitude: position?.longitude.toString(),
      );

      String displayAction = '';
      bool isPunchedInResult = widget.isPunchedIn;
      if (actionType == 'PunchIn') {
        displayAction = 'Punch In';
        isPunchedInResult = true;
      } else if (actionType == 'PunchOut') {
        displayAction = 'Punch Out';
        isPunchedInResult = false;
      } else if (actionType == 'BreakStart') {
        displayAction = 'Lunch Break Start';
        isPunchedInResult = true;
      } else if (actionType == 'BreakEnd') {
        displayAction = 'Lunch Break End';
        isPunchedInResult = true;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Successfully logged $displayAction!'),
          backgroundColor: const Color(0xFF00626A),
        ),
      );

      if (widget.onPunchStatusChanged != null) {
        widget.onPunchStatusChanged!(isPunchedInResult);
      }

      await _loadAttendanceLogs();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to log attendance: $e'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmittingPunch = false);
      }
    }
  }

  void _showLogoutConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.0),
          ),
          backgroundColor: Colors.white,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Logout',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.darkText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Are you sure you want to logout?',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, thickness: 1),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.only(
                            bottomLeft: Radius.circular(12),
                          ),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 16,
                          color: AppTheme.mutedText,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 48,
                    color: AppTheme.borderGrey.withValues(alpha: 0.5),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onLogout();
                      },
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.only(
                            bottomRight: Radius.circular(12),
                          ),
                        ),
                      ),
                      child: const Text(
                        'Logout',
                        style: TextStyle(
                          fontSize: 16,
                          color: AppTheme.errorRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatusBadge(String state) {
    Color bgColor;
    Color textColor;
    String text;
    IconData icon;

    switch (state) {
      case 'PunchedIn':
        bgColor = const Color(0xFFE6F4EA);
        textColor = const Color(0xFF137333);
        text = 'PUNCHED IN (WORKING)';
        icon = Icons.check_circle_outline;
        break;
      case 'OnBreak':
        bgColor = const Color(0xFFFEF7E0);
        textColor = const Color(0xFFB06000);
        text = 'ON LUNCH BREAK';
        icon = Icons.coffee_outlined;
        break;
      case 'PunchedOut':
      default:
        bgColor = const Color(0xFFFCE8E6);
        textColor = const Color(0xFFC5221F);
        text = 'OFFLINE';
        icon = Icons.cancel_outlined;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: textColor),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(String state) {
    if (state == 'PunchedOut') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => _handlePunch('PunchIn'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00626A),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: const Icon(Icons.login),
          label: const Text('PUNCH IN', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      );
    } else if (state == 'PunchedIn') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => _handlePunch('PunchOut'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.errorRed,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: const Icon(Icons.logout),
          label: const Text('PUNCH OUT', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      );
    } else {
      // OnBreak
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => _handlePunch('BreakEnd'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00626A),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          icon: const Icon(Icons.login),
          label: const Text('PUNCH IN (RESUME WORK)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      );
    }
  }

  Widget _buildLogTile(Map<String, dynamic> log) {
    final String actionType = log['actionType'] ?? '';
    final String timestampStr = log['timestamp'] ?? '';
    final String? lat = log['latitude'];
    final String? lng = log['longitude'];

    String actionDisplay = '';
    Color iconColor;
    IconData icon;

    if (actionType == 'PunchIn') {
      actionDisplay = 'Punched In';
      iconColor = const Color(0xFF137333);
      icon = Icons.login;
    } else if (actionType == 'PunchOut') {
      actionDisplay = 'Punched Out';
      iconColor = const Color(0xFFC5221F);
      icon = Icons.logout;
    } else if (actionType == 'BreakStart') {
      actionDisplay = 'Lunch Break Started';
      iconColor = const Color(0xFFB06000);
      icon = Icons.coffee;
    } else if (actionType == 'BreakEnd') {
      actionDisplay = 'Lunch Break Ended (Resumed)';
      iconColor = const Color(0xFF137333);
      icon = Icons.login;
    } else {
      actionDisplay = actionType;
      iconColor = Colors.grey;
      icon = Icons.info_outline;
    }

    String timeDisplay = '';
    try {
      final parsed = DateTime.parse(timestampStr).toLocal();
      timeDisplay = DateFormat('hh:mm a (dd-MM-yyyy)').format(parsed);
    } catch (_) {
      timeDisplay = timestampStr;
    }

    String locationDisplay = 'No Location';
    if (lat != null && lng != null) {
      locationDisplay = 'Geo: ${double.parse(lat).toStringAsFixed(4)}, ${double.parse(lng).toStringAsFixed(4)}';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  actionDisplay,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.darkText),
                ),
                const SizedBox(height: 2),
                Text(
                  locationDisplay,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          Text(
            timeDisplay,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentState = _getCurrentState();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Staff Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: AppTheme.errorRed),
            onPressed: () => _showLogoutConfirmation(context),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAttendanceLogs,
        color: const Color(0xFF00626A),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: const Color(0xFFEAEAEA),
                        child: Center(
                          child: Text(
                            widget.userProfile.name.trim().isEmpty ? 'S' : widget.userProfile.name.trim()[0].toUpperCase(),
                            style: const TextStyle(
                              color: Color(0xFF00626A),
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.userProfile.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF00626A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.userProfile.role,
                              style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF3E494A),
                                ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.userProfile.phone,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // ATTENDANCE & TIME CLOCK SECTION
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'ATTENDANCE & TIME CLOCK',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Current Status:',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppTheme.darkText),
                          ),
                          _isLoadingLogs
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00626A)),
                                )
                              : _buildStatusBadge(currentState),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_isSubmittingPunch)
                        const Center(child: CircularProgressIndicator(color: Color(0xFF00626A)))
                      else
                        _buildActionButtons(currentState),
                      
                      if (!_isLoadingLogs && _attendanceLogs.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Divider(),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Punch History',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                            ),
                            Text(
                              'Showing last ${_attendanceLogs.length > 5 ? 5 : _attendanceLogs.length}',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _attendanceLogs.length > 5 ? 5 : _attendanceLogs.length,
                          itemBuilder: (context, index) {
                            final log = _attendanceLogs[index];
                            return _buildLogTile(log);
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'ASSIGNED HUBS / LOCATIONS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 8,
                    children: widget.userProfile.assignedLocations.map((loc) {
                      return Chip(
                        avatar: const Icon(Icons.location_on, size: 16, color: Color(0xFF00626A)),
                        label: Text(loc),
                        backgroundColor: const Color(0xFFDDFBFF),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'STAFF PERMISSIONS MATRIX',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: widget.userProfile.permissions.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final perm = widget.userProfile.permissions[index];
                    return ListTile(
                      title: Text(perm.name, style: const TextStyle(fontSize: 14)),
                      trailing: perm.granted
                          ? const Icon(Icons.check_circle, color: Color(0xFF00626A))
                          : const Icon(Icons.cancel, color: Colors.grey),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
