import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/screens/experience_list_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:myportofolio_mobile/utils/experience_validators.dart';
import 'package:myportofolio_mobile/widgets/auth_guard.dart';
import 'package:myportofolio_mobile/widgets/left_drawer.dart';
import 'package:provider/provider.dart';

/// Halaman formulir untuk menambahkan atau mengubah data pengalaman (*Experience*)
/// yang terintegrasi dengan endpoint terautentikasi Django REST Framework.
class ExperienceFormPage extends StatefulWidget {
  const ExperienceFormPage({
    super.key,
    this.initialExperience,
    this.openedFromList = false,
  });

  /// Jika diisi, formulir berjalan dalam mode edit (`PATCH`).
  final Experience? initialExperience;

  /// Menandai apakah halaman dibuka dari `ExperienceListScreen` agar tombol
  /// "Lihat Daftar" cukup melakukan `Navigator.pop(context, true)`.
  final bool openedFromList;

  @override
  State<ExperienceFormPage> createState() => _ExperienceFormPageState();
}

class _ExperienceFormPageState extends State<ExperienceFormPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey<FormFieldState<DateTime>> _startDateFieldKey =
      GlobalKey<FormFieldState<DateTime>>();
  final GlobalKey<FormFieldState<DateTime>> _endDateFieldKey =
      GlobalKey<FormFieldState<DateTime>>();

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  late String _category;
  DateTime? _startedAt;
  DateTime? _endedAt;
  bool _isOngoing = false;
  bool _isSubmitting = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  bool get _isEditMode => widget.initialExperience != null;

  @override
  void initState() {
    super.initState();
    final Experience? initial = widget.initialExperience;
    if (initial != null) {
      _titleController.text = initial.title;
      _descriptionController.text = initial.description;
      _category = ExperienceValidators.normalizeCategoryKey(initial.category);
      _startedAt = initial.startedAtDate;
      _endedAt = initial.endedAtDate;
      _isOngoing = initial.effectiveIsOngoing;
    } else {
      _category = ExperienceValidators.categoryOptions.keys.first;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  /// Membuka pemilih tanggal (`showDatePicker`) untuk menentukan tanggal mulai.
  Future<void> _pickStartDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _startedAt ?? now,
      firstDate: DateTime(1990),
      lastDate: DateTime(2100),
      helpText: 'Pilih Tanggal Mulai',
    );
    if (picked != null) {
      setState(() {
        _startedAt = picked;
      });
      _startDateFieldKey.currentState?.didChange(picked);
      if (_endedAt != null) {
        _endDateFieldKey.currentState?.validate();
      }
    }
  }

  /// Membuka pemilih tanggal (`showDatePicker`) untuk menentukan tanggal selesai.
  Future<void> _pickEndDate() async {
    if (_isOngoing) return;
    final DateTime initialDate = _endedAt ?? _startedAt ?? DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1990),
      lastDate: DateTime(2100),
      helpText: 'Pilih Tanggal Selesai',
    );
    if (picked != null) {
      setState(() {
        _endedAt = picked;
      });
      _endDateFieldKey.currentState?.didChange(picked);
    }
  }

  /// Mengosongkan seluruh isian formulir ke nilai awal.
  void _resetForm() {
    _formKey.currentState?.reset();
    _titleController.clear();
    _descriptionController.clear();
    setState(() {
      _category = ExperienceValidators.categoryOptions.keys.first;
      _startedAt = null;
      _endedAt = null;
      _isOngoing = false;
      _autovalidateMode = AutovalidateMode.disabled;
    });
    _startDateFieldKey.currentState?.didChange(null);
    _endDateFieldKey.currentState?.didChange(null);
  }

  /// Memvalidasi input, memeriksa autentikasi, dan mengirim `POST`/`PATCH` ke DRF.
  Future<void> _submitForm() async {
    final bool isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    final authState = context.read<AuthState>();
    final apiClient = context.read<ApiClient>();

    final loggedIn = await ensureLoggedIn(context);
    if (!mounted || !loggedIn) return;

    final token = authState.token;
    if (token == null) return;

    final DateTime startDate = _startedAt!;
    final Experience payload = Experience(
      title: _titleController.text.trim(),
      category: _category,
      description: _descriptionController.text.trim(),
      startedAt: ExperienceValidators.toIsoDate(startDate),
      endedAt: _isOngoing || _endedAt == null
          ? null
          : ExperienceValidators.toIsoDate(_endedAt!),
    );

    setState(() {
      _isSubmitting = true;
    });

    try {
      if (_isEditMode) {
        final Experience updated = await apiClient.updateExperience(
          widget.initialExperience!.id!,
          payload,
          token: token,
        );
        if (!mounted) return;

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Experience berhasil diperbarui!')),
          );
        Navigator.pop(context, updated);
        return;
      }

      final Experience created = await apiClient.createExperience(
        payload,
        token: token,
      );
      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
      });

      final DateTime createdStart = created.startedAtDate ?? startDate;
      final DateTime? createdEnd = created.endedAtDate;
      final bool createdOngoing = created.effectiveIsOngoing;
      final String startDateText = ExperienceValidators.formatDate(
        createdStart,
      );
      final String endDateText = createdOngoing
          ? 'Masih berlangsung (Present)'
          : (createdEnd != null
                ? ExperienceValidators.formatDate(createdEnd)
                : '-');
      final String durationText = ExperienceValidators.formatDuration(
        createdStart,
        createdEnd,
        isOngoing: createdOngoing,
      );

      final String? action = await showDialog<String>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title: const Text('Experience berhasil ditambahkan!'),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Judul: ${created.title}'),
                  const SizedBox(height: 4.0),
                  Text('Kategori: ${created.displayCategory}'),
                  const SizedBox(height: 4.0),
                  Text('Deskripsi: ${created.description}'),
                  const SizedBox(height: 4.0),
                  Text('Tanggal Mulai: $startDateText'),
                  const SizedBox(height: 4.0),
                  Text('Tanggal Selesai: $endDateText'),
                  const SizedBox(height: 4.0),
                  Text('Durasi: $durationText'),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'add_more'),
                child: const Text('Tambah Lagi'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, 'view_list'),
                child: const Text('Lihat Daftar'),
              ),
            ],
          );
        },
      );

      if (!mounted) return;
      if (action == 'view_list') {
        if (widget.openedFromList) {
          Navigator.pop(context, true);
        } else {
          await Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const ExperienceListScreen()),
          );
        }
      } else {
        _resetForm();
      }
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
                'Anda tidak memiliki izin untuk menyimpan experience (HTTP 403).',
              ),
            ),
          );
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Gagal menyimpan experience (HTTP ${e.statusCode}).',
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
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color primaryColor = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditMode ? 'Edit Experience' : 'Tambah Experience',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      drawer: (_isEditMode || widget.openedFromList)
          ? null
          : const LeftDrawer(),
      body: SafeArea(
        child: Form(
          key: _formKey,
          autovalidateMode: _autovalidateMode,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // === Judul Pengalaman ===
                TextFormField(
                  controller: _titleController,
                  maxLength: ExperienceValidators.maxTitleLength,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    hintText: 'Contoh: Software Engineer Intern',
                    labelText: 'Judul Pengalaman',
                    prefixIcon: const Icon(Icons.work_outline),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                  ),
                  validator: ExperienceValidators.validateTitle,
                ),
                const SizedBox(height: 12.0),

                // === Kategori Pengalaman ===
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: InputDecoration(
                    labelText: 'Kategori Pengalaman',
                    prefixIcon: const Icon(Icons.category_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                  ),
                  items: ExperienceValidators.categoryOptions.entries
                      .map(
                        (entry) => DropdownMenuItem<String>(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                      )
                      .toList(),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() {
                        _category = newValue;
                      });
                    }
                  },
                ),
                const SizedBox(height: 16.0),

                // === Deskripsi Pengalaman ===
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 4,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: 'Jelaskan peran, tanggung jawab, dan pencapaian',
                    labelText: 'Deskripsi Pengalaman',
                    alignLabelWithHint: true,
                    prefixIcon: const Icon(Icons.description_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                  ),
                  validator: ExperienceValidators.validateDescription,
                ),
                const SizedBox(height: 16.0),

                // === Tanggal Mulai ===
                FormField<DateTime>(
                  key: _startDateFieldKey,
                  initialValue: _startedAt,
                  validator: ExperienceValidators.validateStartDate,
                  builder: (FormFieldState<DateTime> field) {
                    return InkWell(
                      onTap: _pickStartDate,
                      borderRadius: BorderRadius.circular(8.0),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Tanggal Mulai',
                          prefixIcon: const Icon(Icons.calendar_today),
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                          errorText: field.errorText,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8.0),
                          ),
                        ),
                        child: Text(
                          _startedAt != null
                              ? ExperienceValidators.formatDate(_startedAt!)
                              : 'Pilih tanggal mulai',
                          style: TextStyle(
                            color: _startedAt != null
                                ? null
                                : Theme.of(context).hintColor,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8.0),

                // === Toggle Masih Berlangsung (is_ongoing) ===
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Masih berlangsung (Present)'),
                  subtitle: const Text(
                    'Aktifkan jika pengalaman ini sedang dijalani saat ini',
                  ),
                  value: _isOngoing,
                  onChanged: (bool value) {
                    setState(() {
                      _isOngoing = value;
                      if (value) {
                        _endedAt = null;
                      }
                    });
                    if (value) {
                      _endDateFieldKey.currentState?.didChange(null);
                      _endDateFieldKey.currentState?.validate();
                    }
                  },
                ),
                const SizedBox(height: 8.0),

                // === Tanggal Selesai ===
                FormField<DateTime>(
                  key: _endDateFieldKey,
                  initialValue: _endedAt,
                  validator: (DateTime? value) =>
                      ExperienceValidators.validateEndDate(
                        value,
                        startDate: _startedAt,
                        isOngoing: _isOngoing,
                      ),
                  builder: (FormFieldState<DateTime> field) {
                    return InkWell(
                      onTap: _isOngoing ? null : _pickEndDate,
                      borderRadius: BorderRadius.circular(8.0),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Tanggal Selesai (Opsional)',
                          enabled: !_isOngoing,
                          prefixIcon: const Icon(Icons.event_available),
                          suffixIcon: (!_isOngoing && _endedAt != null)
                              ? IconButton(
                                  tooltip: 'Hapus tanggal selesai',
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    setState(() {
                                      _endedAt = null;
                                    });
                                    field.didChange(null);
                                  },
                                )
                              : const Icon(Icons.arrow_drop_down),
                          errorText: field.errorText,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8.0),
                          ),
                        ),
                        child: Text(
                          _isOngoing
                              ? 'Masih berlangsung (Present)'
                              : (_endedAt != null
                                    ? ExperienceValidators.formatDate(_endedAt!)
                                    : 'Pilih tanggal selesai'),
                          style: TextStyle(
                            color: (!_isOngoing && _endedAt != null)
                                ? null
                                : Theme.of(context).hintColor,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24.0),

                // === Baris Tombol Reset dan Simpan ===
                Row(
                  children: [
                    if (!_isEditMode) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSubmitting ? null : _resetForm,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 12.0),
                    ],
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14.0),
                        ),
                        onPressed: _isSubmitting ? null : _submitForm,
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save),
                        label: Text(_isEditMode ? 'Perbarui' : 'Simpan'),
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
}
