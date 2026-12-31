import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/app_palette.dart';
import '../../utils/calorie_goal.dart';
import '../kit/kit.dart';
import '../meals/calorie_balance.dart';
import 'goal_sheet.dart';

// «Tus objetivos»: entrenos por semana, calorías al día y el recordatorio
class GoalsSection extends StatelessWidget {
  const GoalsSection({super.key, required this.weeklyGoal, required this.reminder, required this.onSaved});

  final int? weeklyGoal;
  // La fila del recordatorio
  final Widget reminder;
  final VoidCallback onSaved;

  static String _days(int value) => value == 1 ? '1 día' : '$value días';

  // El perfil se guarda entero con su nombre y su email, más el objetivo que cambia
  Future<String?> _save(AuthProvider auth, {int? weekly, int? calories}) async {
    final user = auth.user!;
    final error = await auth.updateProfile(name: user.name, email: user.email, weeklyGoal: weekly, calorieGoal: calories);
    if (error == null) onSaved();
    return error;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final calories = auth.user?.calorieGoal;
    final muted = TextStyle(fontSize: 15, color: context.palette.inkMuted);

    Widget value(String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Con la letra grande la cifra se encoge en vez de dejar sin sitio al título
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 104),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: muted)),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right),
          ],
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Tus objetivos'),
        KitRow(
          leading: const Icon(Icons.calendar_today_outlined),
          title: 'Entrenos por semana',
          trailing: value(weeklyGoal == null ? 'Sin objetivo' : _days(weeklyGoal!)),
          onTap: () => showGoalSheet(
            context,
            title: 'Entrenos por semana',
            explanation: 'Tu racha cuenta las semanas en las que lo cumples.',
            initial: weeklyGoal ?? 3,
            min: 1,
            max: 7,
            step: 1,
            label: _days,
            onSave: (days) => _save(auth, weekly: days),
          ),
        ),
        KitRow(
          leading: const Icon(Icons.restaurant_outlined),
          title: 'Calorías al día',
          trailing: value(calories == null ? 'Sin objetivo' : '${formatKcal(calories)} kcal'),
          onTap: () => showGoalSheet(
            context,
            title: 'Calorías al día',
            explanation: 'Sirve para ver cuántas te quedan en Comidas.',
            initial: calories ?? 2000,
            min: minCalorieGoal,
            max: maxCalorieGoal,
            step: 50,
            label: (kcal) => '${formatKcal(kcal)} kcal',
            onSave: (kcal) => _save(auth, calories: kcal),
          ),
        ),
        reminder,
      ],
    );
  }
}
