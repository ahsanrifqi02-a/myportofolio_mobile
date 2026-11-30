import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/screens/experience_form.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/utils/experience_validators.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:provider/provider.dart';

/// Displays full details of a selected [Experience], with authenticated
/// edit (PATCH) and delete (DELETE) actions.
class ExperienceDetailScreen extends StatefulWidget {
  const ExperienceDetailScreen({required this.experience, super.key});

  final Experience experience;

  @override
  State<ExperienceDetailScreen> createState() => _ExperienceDetailScreenState();
}

class _ExperienceDetailScreenState extends State<ExperienceDetailScreen> {
  late Experience _experience;
  bool _hasChanged = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _experience = widget.experience;
  }

  Future<void> _handleEdit() async {
    if (_experience.id == null) return;

    final ok = await ensureLoggedIn(context);
    if (!mounted || !ok) return;

    final updated = await Navigator.push<Experience>(
      context,
      MaterialPageRoute(
        builder: (_) => ExperienceFormPage(initialExperience: _experience),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        _experience = updated;
        _hasChanged = true;
      });
    }
  }

  Future<void> _handleDelete() async {
    final String? id = _experience.id;
    if (id == null) return;

    final authState = context.read<AuthState>();
    final apiClient = context.read<ApiClient>();

    final ok = await ensureLoggedIn(context);
    if (!mounted || !ok) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Experience?'),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${_experience.title}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final token = authState.token;
    if (token == null) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      await apiClient.deleteExperience(id, token: token);
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Experience berhasil dihapus.')),
        );
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        await authState.logout();
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Sesi berakhir. Silakan login kembali.'),
            ),
          );
        await ensureLoggedIn(context);
      } else if (e.statusCode == 403) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Anda tidak memiliki izin untuk menghapus experience (HTTP 403).',
              ),
            ),
          );
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Gagal menghapus experience (HTTP ${e.statusCode}).',
              ),
            ),
          );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Tidak dapat terhubung ke server. Silakan coba lagi.',
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryColor = Theme.of(context).colorScheme.primary;
    final DateTime? startDate = _experience.startedAtDate;
    final DateTime? endDate = _experience.endedAtDate;
    final bool isOngoing = _experience.effectiveIsOngoing;

    final String startDateText = startDate != null
        ? ExperienceValidators.formatDate(startDate)
        : '-';
    final String endDateText = isOngoing
        ? 'Masih berlangsung (Present)'
        : (endDate != null ? ExperienceValidators.formatDate(endDate) : '-');
    final String durationText = startDate != null
        ? ExperienceValidators.formatDuration(
            startDate,
            endDate,
            isOngoing: isOngoing,
          )
        : '-';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.pop(context, _hasChanged);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_experience.title),
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          actions: [
            if (_experience.id != null) ...[
              IconButton(
                tooltip: 'Edit Experience',
                onPressed: _isDeleting ? null : _handleEdit,
                icon: const Icon(Icons.edit),
              ),
              IconButton(
                tooltip: 'Hapus Experience',
                onPressed: _isDeleting ? null : _handleDelete,
                icon: _isDeleting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.delete_outline),
              ),
            ],
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _experience.title,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(
                    avatar: Icon(
                      Icons.category_outlined,
                      size: 18,
                      color: primaryColor,
                    ),
                    label: Text(_experience.displayCategory),
                  ),
                  Chip(
                    avatar: Icon(
                      isOngoing ? Icons.timelapse : Icons.check_circle_outline,
                      size: 18,
                      color: isOngoing ? Colors.green.shade700 : primaryColor,
                    ),
                    label: Text(isOngoing ? 'Masih Berlangsung' : 'Selesai'),
                  ),
                  Chip(
                    avatar: const Icon(
                      Icons.star_outline,
                      size: 18,
                      color: Colors.amber,
                    ),
                    label: Text('${_experience.starCount} Stars'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _DetailSection(
                label: 'Tanggal Mulai',
                value: startDateText,
                primaryColor: primaryColor,
              ),
              const SizedBox(height: 12),
              _DetailSection(
                label: 'Tanggal Selesai',
                value: endDateText,
                primaryColor: primaryColor,
              ),
              const SizedBox(height: 12),
              _DetailSection(
                label: 'Durasi',
                value: durationText,
                primaryColor: primaryColor,
              ),
              const SizedBox(height: 16),
              _DetailSection(
                label: 'Deskripsi',
                value: _experience.description,
                primaryColor: primaryColor,
              ),
              if (_experience.starredByNames.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                _DetailSection(
                  label: 'Starred By',
                  value: _experience.starredByNames,
                  primaryColor: primaryColor,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({
    required this.label,
    required this.value,
    required this.primaryColor,
  });

  final String label;
  final String value;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: primaryColor, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(value),
      ],
    );
  }
}
