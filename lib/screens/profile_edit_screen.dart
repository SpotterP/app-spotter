import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/usage_tracker.dart';
import '../utils/calorie_goal.dart';
import '../utils/weekly_goal.dart';
import '../utils/weight_input.dart';
import '../widgets/chrome_scaffold.dart';

// Pantalla para editar el nombre y el email del usuario (PUT /users/me).
// Los campos salen con los datos de ahora. Si no se cambia nada, se vuelve atrás sin llamar a la API.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: context.read<AuthProvider>().user?.name ?? '');
  late final _emailController = TextEditingController(text: context.read<AuthProvider>().user?.email ?? '');
  late final _usernameController = TextEditingController(text: context.read<AuthProvider>().user?.username ?? '');
  late final _weightController = TextEditingController(text: _weightText(context.read<AuthProvider>().user?.weightKg));

  late final _goalController = TextEditingController(text: context.read<AuthProvider>().user?.calorieGoal?.toString() ?? '');

  late final _weeklyController = TextEditingController(text: context.read<AuthProvider>().user?.weeklyGoal?.toString() ?? '');

  // El peso se enseña sin decimales de más: 62 en vez de 62.0
  static String _weightText(double? weight) {
    if (weight == null) return '';
    return weight == weight.roundToDouble() ? weight.toInt().toString() : weight.toString();
  }

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Editar perfil');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _weightController.dispose();
    _goalController.dispose();
    _weeklyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    // Si algún campo no es válido, no llamamos a la API
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    // Vacío significa que no se toca el nombre de usuario
    final typed = _usernameController.text.trim().replaceFirst('@', '').toLowerCase();
    final username = typed.isEmpty || typed == auth.user?.username ? null : typed;
    // Vacío significa que no se toca el peso
    final weight = parseWeightKg(_weightController.text);
    // Con el objetivo pasa igual
    final goal = parseCalorieGoal(_goalController.text);
    final weekly = parseWeeklyGoal(_weeklyController.text);

    // Sin cambios no hay nada que guardar
    if (name == auth.user?.name && email == auth.user?.email && username == null && (weight == null || weight == auth.user?.weightKg) &&
        (goal == null || goal == auth.user?.calorieGoal) && (weekly == null || weekly == auth.user?.weeklyGoal)) {
      navigator.pop();
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final error = await auth.updateProfile(name: name, email: email, username: username, weightKg: weight, calorieGoal: goal, weeklyGoal: weekly);

    if (!mounted) return;

    if (error == null) {
      messenger.showSnackBar(const SnackBar(content: Text('Perfil guardado')));
      navigator.pop();
    } else {
      // Por ejemplo, "email ya existe": se queda en la pantalla para corregirlo
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChromeScaffold(
      appBar: AppBar(title: const Text('Editar perfil')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nombre', border: OutlineInputBorder()),
                  // Antes de mirarlo se quitan los espacios de los lados: un nombre de solo espacios no vale
                  validator: FormBuilderValidators.transform(
                    (value) => (value ?? '').trim(),
                    FormBuilderValidators.required(errorText: 'Escribe tu nombre'),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _usernameController,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de usuario',
                    prefixText: '@',
                    helperText: 'Con él te añaden tus amigos',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final text = (value ?? '').trim().replaceFirst('@', '').toLowerCase();
                    if (text.isEmpty || RegExp(r'^[a-z0-9._]{3,20}$').hasMatch(text)) return null;
                    return 'De 3 a 20 letras, números, puntos o guiones bajos';
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
                  validator: FormBuilderValidators.transform(
                    (value) => (value ?? '').trim(),
                    FormBuilderValidators.email(errorText: 'Escribe un email válido'),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _weightController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Peso (kg)',
                    helperText: 'Sirve para calcular las calorías de tus entrenos',
                    border: OutlineInputBorder(),
                  ),
                  validator: weightError,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _goalController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Objetivo de calorías al día',
                    helperText: 'Sirve para ver cuántas calorías te quedan en Comidas',
                    border: OutlineInputBorder(),
                  ),
                  validator: calorieGoalError,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _weeklyController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Entrenos por semana',
                    helperText: 'Tu racha cuenta las semanas en las que lo cumples',
                    border: OutlineInputBorder(),
                  ),
                  validator: weeklyGoalError,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Guardar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
