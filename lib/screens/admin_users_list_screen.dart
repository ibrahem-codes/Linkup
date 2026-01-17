import 'package:flutter/material.dart';
import '../services/admin_service.dart';
import '../models/user_model.dart';
import '../utils/app_theme.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';
import 'edit_user_screen.dart';

class AdminUsersListScreen extends StatefulWidget {
  const AdminUsersListScreen({super.key});

  @override
  State<AdminUsersListScreen> createState() => _AdminUsersListScreenState();
}

class _AdminUsersListScreenState extends State<AdminUsersListScreen> {
  List<UserModel> _users = [];
  bool _isLoading = true;
  String _language = 'ar';

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() {
        _language = language;
      });
    }
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    final users = await AdminService.getAllUsersAdmin();
    setState(() {
      _users = users;
      _isLoading = false;
    });
  }

  Future<void> _deleteUser(String username, BuildContext dialogContext) async {
    final confirm = await showDialog<bool>(
      context: dialogContext,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.translate('confirm_delete', _language)),
        content: Text(
            AppLocalizations.translate('delete_user_confirmation', _language).replaceAll('{username}', username)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel', _language)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(AppLocalizations.translate('delete', _language)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final success = await AdminService.deleteUser(username);
      if (mounted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success 
                ? AppLocalizations.translate('user_deleted_success', _language)
                : AppLocalizations.translate('user_delete_failed', _language)),
            backgroundColor: success ? Colors.green : Colors.red,
          ),
        );
        if (success) {
          _loadUsers();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(AppLocalizations.translate('view_users', _language)),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.logout, color: Colors.white),
              ),
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              tooltip: AppLocalizations.translate('exit', _language),
            ),
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white),
              onPressed: _loadUsers,
              tooltip: AppLocalizations.translate('refresh', _language),
            ),
          ],
        ),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white))
            : _users.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.people_outline,
                            size: 64, color: Colors.white70),
                        const SizedBox(height: 16),
                        Text(
                          AppLocalizations.translate('no_users', _language),
                          style: const TextStyle(fontSize: 18, color: Colors.white),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadUsers,
                    color: AppTheme.primaryPurple,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _users.length,
                      itemBuilder: (context, index) {
                        final user = _users[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          elevation: 4,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Container(
                            decoration: AppTheme.cardDecoration,
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: user.userType == 'employee'
                                    ? AppTheme.primaryGreen
                                    : AppTheme.primaryPurple,
                                radius: 28,
                                child: Text(
                                  (user.username?.isNotEmpty == true 
                                      ? user.username![0] 
                                      : '?').toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              title: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      user.username ?? AppLocalizations.translate('no_name', _language),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.darkGrey,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (user.isAdminCreated) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: Colors.orange, width: 1),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.admin_panel_settings,
                                            size: 12,
                                            color: Colors.orange,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            AppLocalizations.translate('admin', _language),
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.orange[800],
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(
                                    '${user.userType == 'employee' ? AppLocalizations.translate('employee_type', _language) : AppLocalizations.translate('company_type', _language)} - ${user.email ?? AppLocalizations.translate('no_email', _language)}',
                                    style: const TextStyle(fontSize: 13),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (user.isAdminCreated)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Icon(Icons.info_outline,
                                              size: 14,
                                              color: Colors.orange),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              AppLocalizations.translate('admin_file_note', _language),
                                              style: const TextStyle(
                                                color: Colors.orange,
                                                fontSize: 11,
                                                fontStyle: FontStyle.italic,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (user.cvData != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.check_circle,
                                              size: 14,
                                              color: AppTheme.primaryGreen),
                                          const SizedBox(width: 4),
                                          Text(
                                            AppLocalizations.translate('has_cv', _language),
                                            style: const TextStyle(
                                              color: AppTheme.primaryGreen,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.visibility,
                                            size: 14, color: AppTheme.grey),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${AppLocalizations.translate('views_label', _language)}: ${user.viewsCount}',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 100),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit,
                                          color: AppTheme.primaryPurple),
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                EditUserScreen(user: user),
                                          ),
                                        ).then((_) => _loadUsers());
                                      },
                                      tooltip: AppLocalizations.translate('edit', _language),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete,
                                          color: Colors.red),
                                      onPressed: user.username != null
                                          ? () => _deleteUser(user.username!, context)
                                          : null,
                                      tooltip: AppLocalizations.translate('delete', _language),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    ),
                                  ],
                                ),
                              ),
                              onTap: () {
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: Text(
                                      user.username ?? AppLocalizations.translate('no_name', _language),
                                      style: const TextStyle(
                                          color: AppTheme.primaryPurple),
                                    ),
                                    content: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _buildInfoRow(
                                              AppLocalizations.translate('type', _language),
                                              user.userType == 'employee'
                                                  ? AppLocalizations.translate('employee_type', _language)
                                                  : AppLocalizations.translate('company_type', _language)),
                                          _buildInfoRow(AppLocalizations.translate('email_label', _language), user.email ?? AppLocalizations.translate('no_email', _language)),
                                          _buildInfoRow(AppLocalizations.translate('views_label', _language),
                                              user.viewsCount.toString()),
                                          if (user.cvData != null) ...[
                                            const SizedBox(height: 8),
                                            Text(
                                              AppLocalizations.translate('cv_data_title', _language),
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            if (user.cvData!['fullName'] !=
                                                null)
                                              _buildInfoRow(AppLocalizations.translate('name_label', _language),
                                                  user.cvData!['fullName']),
                                            if (user.cvData!['university'] !=
                                                null)
                                              _buildInfoRow(AppLocalizations.translate('university', _language),
                                                  user.cvData!['university']),
                                            if (user.cvData!['major'] != null)
                                              _buildInfoRow(AppLocalizations.translate('major', _language),
                                                  user.cvData!['major']),
                                          ],
                                        ],
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: Text(AppLocalizations.translate('close', _language)),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
