import 'package:flutter/material.dart';
import '../services/database_service.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class AppStrings {
  static const addChildTitle = 'Добавить ребенка';
  static const childData = 'Данные ребенка';
  static const parentData = 'Данные родителя';
  static const save = 'Сохранить';
  static const saveError = 'Ошибка сохранения:';
}

class AddChildScreen extends StatefulWidget {
  const AddChildScreen({super.key});

  @override
  State<AddChildScreen> createState() => _AddChildScreenState();
}

class _AddChildScreenState extends State<AddChildScreen> {
  final _formKey = GlobalKey<FormState>();

  // Данные ребенка
  String name = '';
  int age = 0;
  String? diagnosis = '';

  // Данные родителя
  String parentFirstName = '';
  String parentLastName = '';
  String parentPhone = '';
  String telegramId = '';

  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.addChildTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.child_care, color: Colors.blue),
                      SizedBox(width: 8),
                      Text(
                        AppStrings.childData,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Имя ребенка*',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator:
                        (val) => val!.isEmpty ? 'Обязательное поле' : null,
                    onChanged: (val) => setState(() => name = val),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Возраст*',
                      prefixIcon: Icon(Icons.cake_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    validator:
                        (val) => val!.isEmpty ? 'Обязательное поле' : null,
                    onChanged:
                        (val) => setState(() => age = int.tryParse(val) ?? 0),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Диагноз (необязательно)',
                      prefixIcon: Icon(Icons.healing_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (val) => setState(() => diagnosis = val),
                  ),
                  const SizedBox(height: 24),
                  Divider(thickness: 1.2, color: Colors.grey[300]),
                  const SizedBox(height: 10),
                  Row(
                    children: const [
                      Icon(Icons.family_restroom, color: Colors.deepPurple),
                      SizedBox(width: 8),
                      Text(
                        AppStrings.parentData,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Имя родителя*',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator:
                        (val) => val!.isEmpty ? 'Обязательное поле' : null,
                    onChanged: (val) => setState(() => parentFirstName = val),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Фамилия родителя*',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator:
                        (val) => val!.isEmpty ? 'Обязательное поле' : null,
                    onChanged: (val) => setState(() => parentLastName = val),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Телефон родителя*',
                      prefixIcon: Icon(Icons.phone),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    validator:
                        (val) => val!.isEmpty ? 'Обязательное поле' : null,
                    onChanged: (val) => setState(() => parentPhone = val),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Telegram ID (для уведомлений)',
                      prefixIcon: Icon(Icons.alternate_email),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      helperText: 'Введите @username или числовой ID',
                      helperMaxLines: 2,
                    ),
                    onChanged: (val) => setState(() => telegramId = val.trim()),
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      icon:
                          _isLoading
                              ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                              : const Icon(Icons.save_alt),
                      label: const Text(
                        AppStrings.save,
                        style: TextStyle(fontSize: 18),
                      ),
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        backgroundColor: Colors.blueAccent,
                        foregroundColor: Colors.white,
                        textStyle: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: _isLoading ? null : _saveChild,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveChild() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final db = Provider.of<DatabaseService>(context, listen: false);
      await db.addChild(
        name,
        age,
        diagnosis,
        parentFirstName,
        parentLastName,
        parentPhone,
        telegramId.isEmpty ? null : telegramId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${AppStrings.saveError} ${e.toString()}')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}
